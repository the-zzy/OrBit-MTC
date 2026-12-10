# 炉后自动检查 B 面完成数量按批号去重（最小修复）

- 库：jiban-mes-prod（深圳基板正式）
- 对象：插件 `DSSS` → 事务对象 `DC StoveStation AutoScan`（MTO10000013I，炉后自动检查），面别 B
- 过程：`dbo.Txn_AOIAutoScanBSide`（变更前现网版本修改时间 2026-11-06）
- 状态：**2026-12-10 已发布基板正式 `jiban-mes-prod`**，编号 `e76cb75630c5437380d5d3a95fc01148`，released。现网定义与交付件一致（过程修改时间 2026-12-10 17:54:55）。待现场继续扫描观察。
- 排查背景：`tasks/jiban-mes-prod/ops/moct-finish-qty/README.md`

## 改了什么

只改过程末尾给页面回「完成数量」的那条计数，其余逐字不动（`CREATE PROCEDURE` 改写为 `ALTER PROCEDURE`，换行统一为 CRLF）。

变更前：

```sql
SELECT  @FinishQty = COUNT(FrameQnty)
FROM    dbo.DCBotMinScan
WHERE   MOId = @MOId AND Side = @Side;
```

变更后：

```sql
SELECT  @FinishQty = ISNULL(SUM(x.Qty), 0)
FROM    ( SELECT LotSN, MAX(FrameQnty) AS Qty
          FROM   dbo.DCBotMinScan WITH (NOLOCK)
          WHERE  MOId = @MOId AND Side = @Side
          GROUP BY LotSN ) x;
```

- 同一批号扫多少次只算一次。
- 用 `SUM(MAX(FrameQnty))` 而不是 `COUNT(DISTINCT LotSN)`：`FrameQnty` 是该行代表的板数，本工单板码是 1，别的产品有 40 的，直接 COUNT 会少数。
- 口径与 A 面过程 2026-11-10 的修正一致（先按批去重再求和）。

## 交付件

| 文件 | 内容 | sha256 |
|---|---|---|
| `Txn_AOIAutoScanBSide.sql` | 修复版，整支 `ALTER PROCEDURE` | `c97988924a334d3ede3aa6f77ddba91af4c94a3b4a648c5aad8f53c57a2ced83` |
| `Txn_AOIAutoScanBSide.rollback.sql` | 回滚，变更前现网定义整支 `ALTER PROCEDURE` | `bf176ff47a910771b20eb4a2235a0b7f3ea40b2c05ff0f8e5687e667890b1fba` |

两份都过了 `scripts/validate_sql_parse.ps1`（只解析不执行）。

## 按现数据的效果

工单 `001011282709`（`MOD10000KHYA`）B 面，2026-12-10：

| 口径 | 值 |
|---|---|
| 变更前 `COUNT(FrameQnty)` | 5564 |
| 变更后 | **1208**（428 个批号） |
| 其中本工单板码 | 408 块 × 1 |
| 其中误记到本工单的别的工单批号 | 20 个 × 40 = 800 |

1208 里含 800 块是别的工单（`001011265956` / `001011265957`）的批号被记到本工单下，那部分是「写入时工单取页面选中工单」的问题，本次没改。

## 异常数据清理（2026-12-10）

范围：工单 `001011282709`（`MOD10000KHYA`）B 面在 `DCBotMinScan` 的重复扫描行。每个批号保留最早一行，删除其余 5136 行。

| 文件 | 内容 | sha256 |
|---|---|---|
| `cleanup-duplicates.sql` | 11 条 `DELETE`，按主键 `DCBotMinScanId` 分批（前 10 条各 500 行，第 11 条 136 行），每条带 `MOId` + `Side` 条件 | `947ecc73196ac649b0a54c00658519f81acafa4382a45410c2100835334eceb3` |
| `cleanup-duplicates.rollback-01.sql` ~ `-05.sql` | 回滚，逐行 `INSERT`（1200 / 1200 / 1200 / 1200 / 336 行），主键已存在则跳过 | `3d0f8841…bc1a` / `5f883d51…05d83` / `3c0e7749…6d7e` / `d07a0609…3f645` / `7cd82217…9eced` |
| `gen_cleanup.py` | 生成上述文件的只读脚本（连库只 `SELECT`） | — |

- 发布：`orbit-deployment.publish_sql`，`source=jiban-mes-prod`，`paths` 只有 `cleanup-duplicates.sql`，`procedures=[]`，回滚文件和本说明放 `evidence`。返回 `released`，编号 `624c970c9d054e85a227261e138078aa`。
- 发布后核对：该工单 B 面 428 行 / 428 个批号（408 个本工单板码 + 20 行误记的别的工单批号），`SUM(FrameQnty)` = 1208；抽查 `1011282709-01261`、`-01268` 保留的是 12:27:55.090 的最早一行。
- 页面「完成数量」在清理后仍是 1208（修复后已按批号去重）；其中 800 来自那 20 行误记的批号，这 20 行已改归属，见下节。
- 清理没动的：20 行误记的别的工单批号（`511LD1R0M02/01011265956-00492` 至 `-00513`）；其它工单、其它面别。
- 回滚：按 01 → 05 顺序发布 5 个回滚文件，恢复 5136 行；可重复执行。

## 误记批号改归属（2026-12-10）

范围：清理后仍记在工单 `001011282709`（`MOD10000KHYA`）B 面下的 20 行别的工单批号（`511LD1R0M02/01011265956-00492` 至 `-00513`，`FrameQnty = 40`）。只改 `MOId` 一列。

- 目标工单取自 `Lot.MOId`：20 个批号都属于 `001011265956`（`MOD10000KAKU`，产品 `511LD1R0S02`，需求 2006）；改前该工单 B 面下没有这些批号的记录。
- `Lot` 是 P0 表（约 1.49 亿行 / 60.6 GB），按 20 个 `LotSN` 等值查，走 `IX_Lot_V2024_LotSN`。

| 文件 | 内容 | sha256 |
|---|---|---|
| `reattribute-misrecorded.sql` | 20 条 `UPDATE`，按主键定位并限定原 `MOId` + `Side`，`MOId` 改为 `MOD10000KAKU` | `078d31143716ce58cdc3655134214d22459852512e35df605ef8528802a5d7a8` |
| `reattribute-misrecorded.rollback.sql` | 回滚，20 条 `UPDATE` 把 `MOId` 改回 `MOD10000KHYA` | `94d77d5132b7684828500371de9535e0ba84e181fc6ce58ec5f8fa11ef76caed` |
| `gen_reattribute.py` | 生成上述文件的只读脚本 | — |

- 发布：`orbit-deployment.publish_sql`，编号 `3c8d22ff410a43f7a8da12576dd0ee3c`，`released`。
- 发布后核对：`MOD10000KHYA` B 面 408 行 / 408 个批号 / `SUM(FrameQnty)` = 408；`MOD10000KAKU` B 面 20 行 / 20 个批号 / `SUM(FrameQnty)` = 800。
- 页面「完成数量」：工单 `001011282709` B 面现在是 408。
- 没改的：这 20 个批号 07:19 过站时生成的 `DataChain` 记录里工单仍是 `MOD10000KHYA`（过程用页面选中的工单写 DataChain），需要另行核对和处理。

## 修复后正常扫描的表现

- 过程只改了末尾一条 `SELECT` 的算法，插入、过站、提示、返回值都没动，扫描行为不变。
- 板码行（`FrameQnty = 1`，本工单这种）：每块板只扫一次时，数字和原来一样；重复扫时不再多算。
- 托批行（`FrameQnty` = 拼板数）：原来一行算 1，现在算 `FrameQnty`。例：产品 `511LD1R0S02` 拼板数 40，一托原来算 1，现在算 40。
  - 这是口径从「托数」变成「板数」。工单需求数量是板数（`001011265956` 需求 2006，不是 40 的倍数），A 面也是按板数求和，所以新口径与它们一致。
  - 但这些线体页面上的完成数量会变成原来的拼板倍数，需要现场确认后再上线。
  - 其它工单有多少是托批行，没查（`DCBotMinScan` 是 P0，范围查询需授权，语句见 `tasks/jiban-mes-prod/ops/moct-finish-qty/scope-check.sql`）。
- 返修后重新扫的板：原来算两次，现在只算一次。如果现场要求返修重扫也计数，需要另定口径。
- 重复扫描本身还在发生：写入没改，AOI 侧还在对同一托反复出结果文件，`DCBotMinScan` 的行数会继续涨；只是页面数字不再跟着涨。误记工单的问题也没改。

## 没改的

- 游标内那条 `SUM(FrameQnty) FROM DCBotMinScan WHERE MOId = @MOId`：返回的是 `FrameSN` 字段，页面上没有这个参数，不显示。
- 写入时的工单归属（用页面选中的工单而不是批号自己的工单）。
- 插入防重。
- 事务对象、参数、方法、ObjectScript 都没动；A 面走的是另一支过程 `Txn_AOIAutoScan`，不受影响。

## 与存储过程规则的偏差

`stored-procedure-rules` 要求 TRY/CATCH、返回 0/-1、尽量不用游标。这支过程是历史过程，没有 TRY/CATCH、用了游标。本次只改计数，没有按规则整体重构——重构会动到全部早退分支和结果集，风险远大于这次要修的问题。改动本身符合规则：无显式事务、`SUM` 套了 `ISNULL`、别名不是保留字、查询带 `NOLOCK`。

## 性能

- 原写法 `COUNT(FrameQnty)` 只走覆盖索引 `IX_DCBotMinScan_MOId (MOId, Side) INCLUDE (FrameQnty)`。
- 新写法要回表取 `LotSN` 并按批号分组，量级 = 该工单该面别的记录行数（本工单 5564 行），每次过站都会跑一次。
- 上线后观察一次过站的耗时；如慢，再考虑给索引加 `LotSN` 或换口径。

## 发布与验收

- 发布前核对：重新拉取现网定义（修改时间 2026-11-06 19:00:56），与回滚文件正文一致；两份 SQL 过 `validate_sql_parse.ps1`。
- 发布：`orbit-deployment.publish_sql`，`source=jiban-mes-prod`，`paths` 只有 `Txn_AOIAutoScanBSide.sql`，`procedures=["dbo.Txn_AOIAutoScanBSide"]`，回滚文件和本说明放 `evidence`。返回 `released`，编号 `e76cb75630c5437380d5d3a95fc01148`。
- 发布后核对：重新拉取现网定义，与交付件正文一致（含变更注释头），过程修改时间 2026-12-10 17:54:55；`DCBotMinScan` 数据未变（工单 `MOD10000KHYA` B 面仍 5564 行 / 428 个批号，最后一条扫描 15:06:21）。
- 回滚：需要时用 `orbit-deployment.publish_sql` 发布 `Txn_AOIAutoScanBSide.rollback.sql`，恢复到 2026-11-06 定义。
- 现场观察：炉后自动检查页选 B 面，扫一托后「完成数量」显示去重后的值；同一托重复扫，数字不再涨；A 面数字不变；托批行（`FrameQnty` = 拼板数）的线体数字会变成板数，留意是否符合预期。

## 本机同步（2026-12-10 晚）

- 重新拉现网定义确认修复已在正式库：过程修改时间 2026-12-10 17:54:55，末尾计数已是按 `LotSN` 去重的 `ISNULL(SUM(x.Qty), 0)`。
- `library/jiban/_procedures/Txn_AOIAutoScanBSide.sql` 原先是 12-09 的旧快照（还是 `COUNT(FrameQnty)`），已按现网版本重写，并刷新 `library/jiban/_procedures/index.json` 里的 sha256 / 体积 / 库内修改时间 / 版本号（版本 3）。
  - 同步脚本：`sync_one_procedure.py`（只同步一个过程，口径与 `scripts/sync_library_procedures.py` 一致：以库为准）。
  - 现网 sha256 `34b7cd93dfba81770de3021f488c66e5dfc1dd53b2a31e1b8802ba9af9ce4140`。
- 本机开发库 `orbit_jiban_local`：`dbo.Txn_AOIAutoScanBSide` 原先没装上（之前批量导入时没进这个库），先按变更前定义装了一份（`Txn_AOIAutoScanBSide.pre-fix.sql`，取自 git 里改动前的 library 快照），再用改动后的源码更新一次，差异记录在工具记录里，点「查看差异」可在窗口比对原库定义与修改后代码。
  - 差异记录 id `8ae3ffddaa5f48939e5737ff989f661e`；改动前定义备份 `tasks/workbench/dev/local-jiban-import/backups/Txn_AOIAutoScanBSide-20261210T102544764942Z.sql`。

## 待确认 / 未完成

- 写入时工单归属仍用页面选中的工单（不是批号自己的工单），别的工单批号扫错工单还会记错；这次只改了显示口径，没改写入。
- 已改归属的 20 个批号在 `DataChain` 里的工单仍是错的，没处理。
- AOI 侧同一托反复出结果文件，重复扫描本身还在发生，`DCBotMinScan` 行数还会继续涨（页面数字不再跟着涨）。
- 游标内那条 `SUM(FrameQnty) FROM DCBotMinScan WHERE MOId = @MOId`（返回 `FrameSN`，页面不显示）没改成去重口径。
- 托批行（`FrameQnty` = 拼板数）改成按板数求和后，线体页面数字会变成原来的拼板倍数，未做现场确认。
- 本工单 B 面当前完成数量 408 是清理后的值，发布后新扫的数据已于 18:35 核对（见下节）。

## 现场核对（2026-12-10 18:35，只读）

近 6 小时在扫的 8 张 B 面工单，按修复后的口径（按批号去重再求和）算完成数量，和 `MO.MOQtyRequired`（需求数量）比：

| 工单号 | MOId | 线体 | 需求数量 | 完成数量（去重后） | 最后采集 |
|---|---|---|---|---|---|
| 001011270090 | MOD10000KCHX | WKC100000144 | 10070 | 10050 | 16:47:29 |
| 001011279507 | MOD10000KGP8 | WKC100000094 | 10010 | 8282 | 18:34:03 |
| 001011257889 | MOD10000K6I4 | WKC1000001MM | 8780 | 8029 | 15:27:40 |
| 001011283220 | MOD10000KI1S | WKC100000142 | 10398 | 6190 | 18:25:43 |
| 001011270094 | MOD10000KCI1 | WKC100000141 | 3912 | 3578 | 18:12:13 |
| 001011248754 | MOD10000K3CF | WKC100000143 | 10050 | 3338 | 18:32:58 |
| 001011270116 | MOD10000KCIN | WKC100000144 | 10010 | 236 | 18:23:01 |
| 001011282709 | MOD10000KHYA | WKC100000053 | 3000 | **408** | 15:01:01 |

- 没有一张 B 面工单再出现「完成数量 > 需求数量」。
- 原问题工单 `001011282709` 完成数量 408（需求 3000），最后一条采集 15:01:01，之后没有新扫描记录。
- 过站情况：`DataChain` 里 `TxnCode='DC'` 的过站记录最新到 18:33:33（还有 MOVE 移站），产线在正常过站。
  - 托批号（如 `534VC1562M10/1011279507-08709`，工单 `001011279507`）的 `DCBotMinScan.DataChainId` 有值，是真过站。
  - 16 位板码工单（`001011282709`、`001011248754` 等）的 `DataChainId` 全为 NULL、`MO.MOQtyDone` 也是 0 —— 这批板码在 `Lot` 表里查不到（`LotId` 为空），按现行逻辑只落采集记录、不过站。**这是原有业务设定，不是本次改动造成的。**
- 查询口径：`DCBotMinScan` 按 `MOId` 等值走 `IX_DCBotMinScan_MOId (MOId, Side)`，`MO` 按主键等值；`DataChain` 按 `IX_DataChain_CreateDate` 取近 1 小时窗口。
