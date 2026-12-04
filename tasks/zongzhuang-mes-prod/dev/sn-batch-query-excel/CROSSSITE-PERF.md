# 跨库查询卡死 —— 根因诊断与修复（2026-12-04）

## 现状：已修复，正式库已部署，三地实测通过

| 站点 | 实测耗时 | 结果 |
|---|---|---|
| 深圳（本地） | — | 命中 |
| 越南（跨库） | — | 命中 |
| 墨西哥（跨库） | — | 命中 |
| **三地合计（3 条 SN）** | **2.95 秒** | 全部命中，无异常日志 |

修复方式：远端站点从「四部分名下推查询」改成 **OPENQUERY 包远端存储过程**。
本地（深圳）分支原样保留。

> ⚠️ 正式库跨站总闸 `[SN Batch Query Sites]` 当前是 `深圳`（测试时关掉的）。
> 要跨站测试需先改成 `深圳,越南,墨西哥`。

---

## 现象

客户端勾选「越南TV / 墨西哥TV」后点「批量查询」，页面卡住不动。
日志停在「已暂存 50 个 SN」两次之后，即卡在最后一次 `SnBatchRunQuery`。
只勾深圳TV 时同一份 Excel 100 条秒回。

## 库状态检查（第一步，防炸库）

| 库 | 检查项 | 结果 |
|---|---|---|
| 深圳正式 `zongzhuang-mes-prod` | `sys.dm_exec_requests` 长事务/阻塞链 | **无卡死查询**，无阻塞，最长业务查询 ~10 秒 |
| 深圳正式 | `open_transaction_count` | 全部 0 或 1，无悬挂事务 |
| 越南 `vietnam-mes-prod` | 同上 | **无残留查询** |
| 墨西哥 `mexico-mes-prod` | 同上 | **无残留查询** |

结论：三个库都干净，客户端超时断了、服务端也收了。**不需要 kill 会话**。

---

## 根因：三个坑，逐个实测定位

### 坑 1：窗口函数跨库下推不了（卡死的直接原因）

`ROW_NUMBER() OVER (PARTITION BY ...)` **无法下推到远端**，SQL Server 把远端整批匹配行拉回本地排序。

**计划对比（SHOWPLAN_XML 实测）**

| 场景 | 执行计划 | 判定 |
|---|---|---|
| 深圳本地，同一段 SQL | `Index Seek` + `IX_DataChainAssembly_CollectSN` | ✅ 走索引 |
| 越南跨库（四部分名） | `Remote Query` + **`Sort` ×2** + `Segment` | ❌ 扫描 + 本地排序 |
| 墨西哥跨库（四部分名） | 同上 | ❌ 同上 |

**远端索引本身没问题** —— 直接连远端库跑同样的 WHERE 是 `Index Seek`（越南 0.15s / 墨西哥 0.26s），
`IX_DataChainAssembly_CollectSN` 越南、墨西哥都有。是**跨库时优化器放弃了远端索引**。

**量级测算**

| 指标 | 值 |
|---|---|
| 越南 1 条 SN 的窗口函数查询 | **4.15 秒** |
| 100 条 × 2 站 × 2 批 | ≈ **800 秒** → 客户端必然卡死 |
| 一条 SN 前缀命中量（`LIKE 'SN/%'`） | 墨西哥 **11933 行**、深圳 **32414 行** |
| 远端 `OrderFieldSetting` 聚合（每次都拉回本地） | **1345 行 / 2.08 秒** |

### 坑 2：`INSERT...EXEC` 触发分布式事务（7391）

把查询搬进远端过程后，直连 `EXEC` 很快，但过程里用 `INSERT INTO #t ... EXEC [远端].过程` 就报 7391。

**实测对比**

| 姿势 | 越南 | 墨西哥 |
|---|---|---|
| 直连 `EXEC [远端].过程` | ✅ 0.10s / 8 行 | ✅ 0.36s / 12 行 |
| `INSERT INTO #t ... EXEC [远端].过程` | ❌ 7391 | ❌ 7391 |
| `INSERT ... SELECT * FROM OPENQUERY(链路, 'EXEC ...')` | ✅ 0.47s | ✅ 1.93s |

**原因**：`INSERT...EXEC` 要为 INSERT 开事务，目标又是远端过程，SQL Server 提升成分布式事务；
而深圳 ↔ 越南/墨西哥的 **MSDTC 不通**。`OPENQUERY` 是单条远端查询，不开事务。

> 排查过程中的误判：一度以为「调用方有活动事务」是主因（pymssql 默认隐式事务确实会触发 7391），
> 但后来实测证明**即使 `@@TRANCOUNT = 0`，`INSERT...EXEC` 照样 7391** —— 真因是模式本身。

### 坑 3：`FOR XML PATH` 把换行编码成 XML 实体（7357）

SN 清单用 `FOR XML PATH('')` 拼换行，结果换行被编码成 `&#x0D;` `&#x0A;`，
拼进 OPENQUERY 字符串后远端按 `CHAR(10)` 切不开，SN 全被字符集过滤掉（墨西哥报 7357）。

**解法**：用 `FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)')` 取解码后的原文。

---

## 修复方案

### 远端过程 `proc/SnBatchQuery_Remote.sql`

同一份脚本部署到越南、墨西哥两个库，采集项名用 `@ItemName` 传入：

| 站点 | 采集项名 | 远端库 | 过程 |
|---|---|---|---|
| 越南TV | `一体板（解码板与电源板）` | `10.254.2.39` / `OrBitXIZC` | `dbo.SnBatchQuery_Remote` |
| 墨西哥TV | `解码板` | `10.250.9.38` / `TV` | `dbo.SnBatchQuery_Remote` |

要点：
- **过程内一律用表变量，不用临时表**（`@SN` / `@HitLot`）——表变量不支持 `WITH(NOLOCK)` 表提示，
  写上会报 `'with' 附近的语法错误`。
- 窗口函数 / `GROUP BY + MIN(复合键)` 都在远端本地完成，只回传聚合后结果。
- 只读过程，只 SELECT。

远端建过程权限已确认：越南、墨西哥当前账号都是 `dbo` + `IS_ROLEMEMBER('db_owner')=1`。

### 深圳侧主过程 `SnBatchQueryDoMethod.sql`

远端站点分支改成：

```sql
SET @RemoteCall = N'EXEC ' + @RemoteDb + N'.dbo.SnBatchQuery_Remote'
               + N' @SnBatchSnList=N''' + REPLACE(@SNText, N'''', N'''''') + N''','
               + N' @ItemName=N'''     + REPLACE(@Item, N'''', N'''''') + N''','
               + N' @SiteLabel=N'''    + REPLACE(@SiteLabel, N'''', N'''''') + N''','
               + N' @BatchNo=' + CAST(@BatchNo AS NVARCHAR(10));

SET @Sql = N'INSERT INTO #Result (SN, LotId, OrderNo, MOName, OrderQty, ProductName, LotSN,
       CollectItem, CollectSN, LineName, ProdTime, SiteName, QueryStatus)
SELECT * FROM OPENQUERY(' + QUOTENAME(@LinkName) + N', '
     + N'''' + REPLACE(@RemoteCall, N'''', N'''''') + N'''' + N');';

EXEC sys.sp_executesql @Sql;
```

`OPENQUERY` 第二个参数是字符串、不能传变量，所以 SN 清单和采集项名要拼进去，值里的单引号要转义。

### 失败兜底

站点查询失败由既有 `TRY/CATCH` 兜住 → 该站点本批未命中的 SN 标「查询失败」，不影响其它批次/站点，
异常写 `SqlProcedureIssueLog`。`ParamBrief` 里带 `TranCount=`，用于判断客户端是否包了事务。

---

## 已做的止损

正式库 `[SN Batch Query Sites]` 测试后已关回 `深圳`，避免误触发跨站。

---

## 测试步骤

```sql
-- 1) 开三站总闸
UPDATE dbo.SysParameter
SET    ParameterValue = N'深圳,越南,墨西哥'
WHERE  ParameterName = N'[SN Batch Query Sites]';
```

2. 客户端打开 `SNBQ`（菜单：B.Inquiry → TV 品质查询），选 Excel，勾三个站，点「批量查询」。
3. 若有「查询失败」，查异常日志：

```sql
SELECT TOP 10 StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, CreateDate
FROM   dbo.SqlProcedureIssueLog WITH(NOLOCK)
WHERE  ProcName = N'SnBatchQueryDoMethod'
ORDER BY CreateDate DESC;
```

`ParamBrief` 形如 `越南 TranCount=0`。`TranCount > 0` 说明**客户端自己包了事务**，
此时 `OPENQUERY` 方案也压不住，需要 DBA 关掉越南/墨西哥链路的 `remote proc transaction promotion`：

```sql
EXEC sp_serveroption @server = '10.254.2.39', @optname = 'remote proc transaction promotion', @optvalue = 'false';
EXEC sp_serveroption @server = '10.250.9.38', @optname = 'remote proc transaction promotion', @optvalue = 'false';
```

（属服务器配置变更，需业务侧/DBA 批准。）

---

## 后续又踩的两个坑（2026-12-04）

### 坑 4：远端过程提前 `RETURN` → 7357

远端过程有 `IF NOT EXISTS (...) RETURN;` 时，零命中批次一条结果集都不返回，
深圳侧 `OPENQUERY` 探测不到列 → 7357「object has no columns」。
**解法**：远端过程只留文件末尾一个 SELECT，空输入 / 零命中也返回同结构的零行。详见 `FIX-7357.md`。

### 坑 5：远端过程里的动态 SQL 形状 → 11514

动态 SQL 必须写成 `INSERT INTO @HitLot … EXEC sys.sp_executesql @Sql, …`（动态 SQL 本身是 `SELECT`）。
写成裸 `EXEC sys.sp_executesql`，或拆成两条动态 SQL，深圳侧 `OPENQUERY` 就报
11514「无法确定元数据，因为过程…包含动态 SQL」，整站变「查询失败」。详见 `FIX-MX-LOTSN.md`。

## 待确认 / 未完成

1. ~~客户端实测~~ —— ✅ 2026-12-04 用户实测通过，服务端零报错。
2. **客户端是否包事务** —— 决定要不要动链路配置。看异常日志的 `TranCount=`（目前都是 0）。
3. ~~远端过程是否要长期留在越南/墨西哥库~~ —— **已确认（2026-12-04）：三个库都由 OrBit 侧维护，不分地区**，`SnBatchQuery_Remote` 长期留在越南/墨西哥库，不需要对方维护。
4. **测试库未同步** —— `zongzhuang-mes-test` 仍是旧版（下推查询写法）。
