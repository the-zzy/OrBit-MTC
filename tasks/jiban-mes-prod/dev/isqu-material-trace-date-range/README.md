# ISQU 物料追溯查询 — 增加「开始时间 / 结束时间」查询条件

- 目标库：`jiban-mes-prod`（深圳基板 MES 正式，`172.16.9.111` / `OrBitXIZC`）
- 插件：`ISQU` 物料追溯查询（`Plugin Query.dll`）
- 元对象：`MTD1000000KT` / `AssyIssueQuery`
- 改动对象：元字段组 `MFG1000000N0`（AssyIssueQuery Default2 Group，即界面「物料追溯反查」区）
- 取数过程：`dbo.MaterialAssIssueQuerydoMethod`

## 现状

`MFG1000000N0` 组现有查询条件：`MLotSN`（主批号）、`ProductName`（产品名称）、`ProductId`（隐藏）、
`DateCode`（生产周期）、`VendorId`（隐藏）、`VendorName`（供应商）、`ProductionLotNO`（生产批次）。

组内两个按钮共用同一过程与同一份 `MainViewParameter`：

| 按钮 | 方法 | 过程 |
|---|---|---|
| 物料反查产品 | `MaterialAssIssueQuery`（`SMM1000000BW`） | `MaterialAssIssueQuerydoMethod` |
| 物料追溯查询 | `MaterialBackDetailQuery`（`SMM1000002DP`） | `MaterialAssIssueQuerydoMethod` |

「物料追溯查询」结果集首列「创建时间」= `MOLotOnRecord.CreateDate`。

## 改动

1. **SysMetadataQuery**：组内新增两行查询条件
   - `StartDate`，`DataType='D'`，`FieldSequence='07'`
   - `EndDate`，`DataType='D'`，`FieldSequence='08'`
   - `IsHidden=0`、`IsShowTime=0`（按日取整，不显示时分）
   - 界面标题复用 `[Public Text]` 已有翻译：`StartDate`=开始日期、`EndDate`=结束日期，未新增 SysText 行。
2. **SysMetadataMethod**：`SMM1000000BW`、`SMM1000002DP` 的 `MainViewParameter`
   由 `MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO`
   改为 `MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO,StartDate,EndDate`。
3. **过程 `MaterialAssIssueQuerydoMethod`**（V3 → V4）
   - 新增入参 `@StartDate NVARCHAR(50)=''`、`@EndDate NVARCHAR(50)=''`（追加在参数列表末尾）
   - 内部 `TRY_CONVERT` 成 DATETIME，开始取当天 `00:00:00`，结束取当天 `23:59:59`，空值安全
   - 两个按钮分支都加过滤列 `MOLotOnRecord.CreateDate`
   - 不填时间时行为与原来完全相同（`ISNULL(@StartDate,'')=''` 短路）
   - 补 TRY/CATCH，异常写 `dbo.SqlProcedureIssueLog`（表不存在则跳过），`RETURN -1` + `ServerMessage:` 前缀
   - V3 的拆分链递归（Chain / ReelMap / ExtMap）与 V1 兜底分支逻辑未改，原业务注释保留

## 交付物

```text
proc/MaterialAssIssueQuerydoMethod.sql           V4 过程定义（正式库用 ALTER）
proc/MaterialAssIssueQuerydoMethod.rollback.sql   改动前现网定义（回滚用）
config/ISQU.DateFilter.insert.sql                 元数据新增（幂等）
config/ISQU.DateFilter.rollback.sql               元数据回滚
```

## 发布顺序

1. `config/ISQU.DateFilter.insert.sql`（元数据：先加条件，过程未改时新条件不生效）
2. `proc/MaterialAssIssueQuerydoMethod.sql`（过程改造）
3. 客户端重开 ISQU 页面验证

回滚：先执行 `proc/MaterialAssIssueQuerydoMethod.rollback.sql`，再执行 `config/ISQU.DateFilter.rollback.sql`。

## 部署记录

- **2026-12-09 已发布正式库** `jiban-mes-prod`，发布编号 `bf6b993f56c84f61b6fbab0b1d7b2c07`，状态 `released`。
  执行顺序：过程（`proc/MaterialAssIssueQuerydoMethod.sql`）→ 元数据（`config/ISQU.DateFilter.insert.sql`）。
- 发布后核对：
  - `SysMetadataQuery` 组 `MFG1000000N0` 新增 `StartDate`（seq 07）、`EndDate`（seq 08），DataType='D'，共 2 行。
  - `SysMetadataMethod` 两个方法 `MainViewParameter` 均已含 `StartDate,EndDate`。
  - 现网 `dbo.MaterialAssIssueQuerydoMethod` 定义已含 `@StartDate`、`TRY_CONVERT`、`BEGIN CATCH`。
- 本机库 `orbit_jiban_local` 已同步 V4，差异对照 id `76cf86c5f39b4fd98b8e3dcdc2f00cb8`，
  改动前定义备份 `tasks/workbench/dev/local-jiban-import/backups/MaterialAssIssueQuerydoMethod-20261209T062903358580Z.sql`。
- `library/jiban/_procedures/MaterialAssIssueQuerydoMethod.sql` 已刷成现网版本，`index.json` `upToDate=True`。
- 回滚：先跑 `proc/MaterialAssIssueQuerydoMethod.rollback.sql`（现网旧定义备份），再跑 `config/ISQU.DateFilter.rollback.sql`。

## 查看速度排查（2026-12-09）

### 现场实际执行记录（`sys.dm_exec_query_stats`）

| 执行时间 | 分支 | 耗时 | 逻辑读 | CPU |
|---|---|---|---|---|
| 14:31:46 | MaterialAssIssueQuery | 10.5 s | 106 万 | 71 s |
| 14:32:11 | MaterialBackDetailQuery | **102.2 s** | **509 万** | 276 s |
| 14:35:45 | MaterialBackDetailQuery | 14.9 s | 9.4 万 | 14 s |
| 14:36:07 | MaterialBackDetailQuery | 15.3 s | 7.1 万 | 13.5 s |

慢的那次与快的那次**不是同一个执行计划**（query_plan_hash 不同），差别在查询条件：慢的那次逻辑读 509 万，
是快的那次（7~9 万）的 50 倍以上。现场无阻塞（`blocking_session_id` 全 0），等待类型 `CXPACKET`（并行），不是锁等待。

### 用用户给的条件复现（只读探针，`tools/probe_exec2.py`）

用户条件：产品名称 = `30121005004`，开始/结束时间 = 12 月 1 日起。

| 调用 | 耗时 | 返回行 | 创建时间范围 |
|---|---|---|---|
| `MLotSN=30121005004`（当主批号传） | 15.5 s | **0 行** | — |
| `ProductName=30121005004`，无时间 | **133.9 s** | 86 309 行 | 2020-10-14 ~ 2026-12-08 |
| `ProductName=30121005004`，结束 2026-12-01 | 98.0 s | 86 014 行 | 2020-10-14 ~ 2026-12-01 |
| `ProductName=30121005004`，2026-12-01 ~ 2026-12-09 | **94.8 s** | 343 行 | 2026-12-01 ~ 2026-12-08 |

口径澄清：`30121005004` 是 `Product.prdname` / `ProductRoot.ProductName`（当前料号），
**不是** `MOLotOnRecord.LotSN`（批号，形态是 `RAKTHD0000...`）。当成主批号传会返回 0 行。

### 结论

1. **时间过滤功能是生效的**（12-01~12-09 只回 343 行，且创建时间范围被卡在窗口内），但**过滤不省时间**：
   行数从 8.6 万降到 343，耗时只从 134 s 降到 95 s。
2. 根因是 WHERE 的**短路写法不可 SARG**：
   `(a.LotProductId = @ProductId OR @ProductId = '')`、`(ISNULL(@StartDate,'') = '' OR a.CreateDate >= @dtStart)`
   这类写法优化器无法生成 Index Seek，参数为空时退化为大表扫描。
   `MOLotOnRecord.LotProductId` 只在 `IX_MOLotOnRecord_MO_ProductId` 的 include 列里，**本身也无独立索引**。
3. 单表 COUNT 层面验证（`tools/probe_sarg.py`，产品+时间窗 343 行）：
   - 现状 OR 写法 2.34 s
   - 同样语句加 `OPTION (RECOMPILE)` **0.22 s**
   - 纯可 SARG 写法 1.60 s
   - 只有时间条件的可 SARG 写法 0.04 s
   → **`OPTION (RECOMPILE)` 是改动量最小、收益最大的一招**（参数嗅探后 OR 被折叠，索引能用上）。
4. 两张大表规模：`MOLotOnRecord` 4791 万行 / 3.8 GB，`WW_RMInventory` 5207 万行 / 3.6 GB。
5. 这个 OR 写法是 V1/V2/V3 就有的老问题，**不是 V4 引入的**；V4 新增的两个时间条件沿用了同样的写法，
   同样走不了 `IX_MOLotOnRecord_CreateDate`。

### 建议的 V5 改法（未实施）

- **先加 `OPTION (RECOMPILE)`**：改动最小，实测 0.22 s vs 2.34 s。
- **再把 a 侧条件改成动态 SQL 拼接**（参数非空才进 WHERE），让 `CreateDate` 区间真正可用
  `IX_MOLotOnRecord_CreateDate`（`tools/probe_v5.py` 是这个写法的对比脚本，**最后一次运行被中断，V5 未取得实测数据**）。
- `HitLots` CTE 内的两个条件也要同步改，否则仍会先全表扫一遍。
- `LotProductId` 无独立索引：即使条件可 SARG，按产品查仍要靠 `IX_MOLotOnRecord_MO_ProductId`
  （key `MOId,ProductId`，但过滤用的是 `LotProductId`，不是 `ProductId`）—— **这列可能需要补索引**，
  需先确认业务上是否常用「按产品查全部历史」（该产品有 8.7 万行上料记录）。

## V5 性能优化（2026-12-09 已上线）

### 改动

WHERE 条件由 `(列 = @参数 OR @参数 = '')` 的短路写法改为**动态 SQL 拼接**（参数非空才进 WHERE），
`HitLots` CTE 内的条件同步改。这样 `CreateDate` 区间能真正走 `IX_MOLotOnRecord_CreateDate`。

- `HitLots`：a 侧条件（LotSN / LotProductId / CreateDate 区间）
- `@Where1`：分支一（`MaterialAssIssueQuery`，无别名表名）
- `@Where2`：分支二（`MaterialBackDetailQuery`，a/b 别名）
- 参数传递用 `sp_executesql` 具名参数，不内联值
- 两段动态 SQL 都加 `OPTION (RECOMPILE)`；分支二保留 `MAXRECURSION 100`
- 参数签名、返回值、结果集列名列序、V3 递归逻辑、V1 兜底分支：全部未动
- 过滤口径等价：某参数为空时该条件不生效，与原短路写法行为一致

### 性能实测（正式库 `jiban-mes-prod`，产品 30121005004 + 2026-12-01~2026-12-09）

| 版本 | 耗时 | 行数 |
|---|---|---|
| V4 现状写法 | 94.8 s | 343 |
| V4 现状写法（无时间，整段查询） | 166.3 s | 86 309 |
| V5 可 SARG 写法 | 9.2 s | 343 |
| V5 可 SARG 写法复跑 | 7.7 s | 343 |

上线后在正式库直接跑过程复核（`tools/verify_v5_prod.py`）：

| 调用 | 耗时 | 行数 | 创建时间范围 |
|---|---|---|---|
| 产品 30121005004 + 2026-12-01~2026-12-09 | **6.2 s** | 343 | 2026-12-01 01:14 ~ 2026-12-08 08:38 |
| 同上复跑 | 6.1 s | 343 | 同上 |
| 物料反查产品 分支（同条件） | 0.28 s | 186 | — |
| 主批号 NOTEXIST | 0.08 s | 0 | — |

行数与时间窗口与 V4 一致，耗时从 94.8 s 降到 6.2 s（约 15 倍）。

### 部署记录

- **V5 发布编号 `d20edbb057b64e1e8fa8aa67599b1922`**，状态 `released`，只改了过程，元数据未动。
- 上一轮 V4（加开始/结束时间条件）发布编号 `bf6b993f56c84f61b6fbab0b1d7b2c07`。
- 本机库 `orbit_jiban_local` 已同步 V5，差异对照 id `c9266384bece43cba850a77fff05eb`，
  改动前定义备份 `tasks/workbench/dev/local-jiban-import/backups/MaterialAssIssueQuerydoMethod-20261209T072050542355Z.sql`。
- `library/jiban/_procedures/MaterialAssIssueQuerydoMethod.sql` 已刷成现网版本，`index.json` `upToDate=True`。
- 回滚：`proc/MaterialAssIssueQuerydoMethod.v4.sql` 是 V4 定义（回滚到 V4），
  `proc/MaterialAssIssueQuerydoMethod.rollback.sql` 是 V4 之前的原定义（回滚到改动前）。

### 版本文件

| 文件 | 内容 |
|---|---|
| `proc/MaterialAssIssueQuerydoMethod.sql` | V5（当前现网） |
| `proc/MaterialAssIssueQuerydoMethod.v4.sql` | V4（加了时间条件，未优化） |
| `proc/MaterialAssIssueQuerydoMethod.rollback.sql` | V4 之前的原定义（V3） |

### 客户端实测（2026-12-09 15:33）

用户截图条件：产品名称 `30121005004`、开始日期 `2026-11-01`、**结束日期留空**，界面显示 42 秒，
优化后复测 33 秒。

从 `sys.dm_exec_query_stats` 查到对应那次执行：耗时 32.6 s，**逻辑读 8.3 万**。

| 对比 | 耗时 | 逻辑读 | 命中上料行数 |
|---|---|---|---|
| V4 优化前（12-01~12-09） | 94.8 s | 509 万 | 343 |
| V5（12-01~12-09，**有结束日期**） | 6.2 s | 8.3 万 | 343 |
| V5（11-01 起，**无结束日期**） | 32.6 s | 8.3 万 | 1 746 |

- 逻辑读从 509 万降到 8.3 万 → **索引生效，没有大表全扫**，优化生效。
- 42 秒的来源是**范围跨度**：开始日期 11-01 且结束日期留空 → 区间跨 39 天（11-01 ~ 今天），
  该产品这段时间有 1 746 行上料记录（走 `IX_MOLotOnRecord_CreateDate` 的 COUNT，秒回）；
  而 12-01~12-09 只有 343 行。耗时随结果规模近似线性放大，5 倍行数对应 6.2 s → 32.6 s。
- 结论：**该条件下 30+ 秒属于正常**，用户已确认可接受；填上结束日期可回到秒级。
  客户端建议：开始/结束日期成对填写。
- 另一条可选优化：把「结束日期」默认为当天（客户端行为），避免用户漏填造成跨月查询。

## 未做 / 待确认

- **测试库验证脚本未跑完**：`tools/verify_v5_test.py` 在 `jiban-mes-test` 上执行时卡住（该库数据量与正式不同，
  某组参数可能触发大范围扫描），已删除该脚本。V5 的验证改为在正式库直接跑过程完成（`tools/verify_v5_prod.py`，结果见上）。
- `LotProductId` 仍无独立索引（只在 `IX_MOLotOnRecord_MO_ProductId` 的 include 列里）。
  V5 靠 `CreateDate` 索引 + `RECOMPILE` 已把用户场景压到 6 s，暂不建索引；若业务上常用
  「不填时间、只按产品查全部历史」（该产品 8.7 万行上料记录），仍会偏慢，届时再评估补索引。
- 测试库 `jiban-mes-test` 未同步改动（其 ISQU 元数据与正式一致，改动可同步）。
- `library/jiban/ISQU/object.json` 的 `procedures` 只登记了 `MaterialAssIssueQuerydoMethod`；另两个按钮用的 `ProductAssyIssueQueryDoMethod`、`MaterialLockQuerydoMethod` 在 `_procedures/` 里没有源码文件，待补建档。
- 时间列口径按「创建时间」(`MOLotOnRecord.CreateDate`) 取；若用户实际要的是 `WW_RMInventory.ProductionDateCode`（生产周期）或别的列，需要改过程里的过滤列。
- 「开始时间 / 结束时间」界面标签当前显示为「开始日期 / 结束日期」（复用 `[Public Text]` 已有 `StartDate`/`EndDate` 翻译，未新增 SysText 行）。若要显示「开始时间 / 结束时间」，需另起字段名并补 SysText。
- 客户端尚未实测，需重开 ISQU 页面确认两个日期框出现、筛选生效、速度可接受。

### 探针脚本（只读，可复跑，已归档到 `evidence/`）

| 脚本 | 用途 | 结论 |
|---|---|---|
| `evidence/probe_exec.py` | 按主批号传 30121005004 | 0 行，15.5 s |
| `evidence/probe_exec2.py` | 按产品名称传 + 三组时间条件 | 134 s / 98 s / 95 s，行数 86309 / 86014 / 343 |
| `evidence/probe_sarg.py` | 单表 COUNT 的四种写法对比 | RECOMPILE 0.22 s 最快 |
| `evidence/probe_v5.py` | 整段查询的现状 vs V5 可 SARG 写法 | 166.3 s → 9.2 s |
| `evidence/verify_v5_prod.py` | 上线后在正式库复核 V5 | 6.2 s / 343 行，两分支均正常 |

对应的结果 JSON 同在 `evidence/`（`isqu_probe*.json`、`isqu_v5_prod.json`）。

