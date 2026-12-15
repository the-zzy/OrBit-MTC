# 捷豹 5JB 五拼板：一个条码按 5 PCS 计产出

## 背景

捷豹机型（品号 `5JB0302083002M01` / `5JB0302083002S01`，`ProductId` M2BV / M2BS）
一大片 5 拼板共用一个条码，`Lot.Qty = 5`。炉后扫描一个条码只写一行
`DCStoveStationScan`，看板和日报原来按「一行 = 1 PCS」计产出，产出被少算 4/5，
效率不达标，并连带影响稼动率口径。工程维护的 `SMTCapacity.StandardCapacity`
是按 PCS/小时计的，因此应在取数时把 5JB 条码按 5 PCS 计。

## 改动

只改产出计数表达式，不改扫描写入、不改标产、不写死表结构：

```sql
CASE WHEN a.LotSN LIKE N'5JB%' THEN 5 ELSE 1 END AS OutputQty
```

| 过程 | 位置 | 作用 |
|---|---|---|
| `Kanban_SMT` | 第 372 行 | 电子看板各线体页签实际调用的过程（`KanBanItem.SQLDoMethod`） |
| `Kanban_SMT_Test20240710` | 第 439 行 | `KanbanEfficiencyDoMethod` 定时整点执行的过程 |
| `DailyReport_SMT` | 第 447 行 | 写 `DailyReport`，日报/稼动率来源 |

`DailyReport_SMT` 的 `LotSN` 不在 `GROUP BY` 中，用 `MAX(a.LotSN)`（该查询按唯一
`DCStoveStationScanId` 分组，结果等价）。

B 面走 `DCBotMinScan.FrameQnty`，本身就是数量，未改。

## 验证（正式库，S24，2026-11-25 白班）

按看板实际分组口径统计：

| 指标 | 改前 | 改后 |
|---|---|---|
| 产出（PCS） | 1164 | 3504 |
| 其中 5JB 条码组 | 585 组 | 585 组 × 5 |

## 部署与回滚

已用 `scripts/proc_sql.ps1 -Action put` 部署到 `jiban-mes-prod`（单个事务，DryRun 通过）。

回滚：用 `rollback/` 下的原始定义重新 `put` 三个过程。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -Name Kanban_SMT -File tasks/jiban-mes-prod/dev/smt-jaguar-panel-qty/rollback/Kanban_SMT.sql
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -Name Kanban_SMT_Test20240710 -File tasks/jiban-mes-prod/dev/smt-jaguar-panel-qty/rollback/Kanban_SMT_Test20240710.sql
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -Name DailyReport_SMT -File tasks/jiban-mes-prod/dev/smt-jaguar-panel-qty/rollback/DailyReport_SMT.sql
```

## 注意

- 只对条码前缀 `5JB` 生效。以后捷豹新机型若换前缀，需要同步加条件。
- 历史数据不回补，只对部署后的取数生效。
- `DailyReport_SMT` 按扫描行累加，同一根条码重扫会重复计（改前就如此）；
  本次只乘 5，没有改去重逻辑。若要按条码去重需要单独确认。
- 三个过程均未加 TRY/CATCH，沿用原过程结构，避免热修时大改。

## 2026-12-15 修复：日报产出按条码去重

### 现象

S24 2026-12-14 白班看板 19:13 显示产出 3633、效率 70.52%，次日日报为产出 8436、效率 160.14%。

### 根因

`DailyReport_SMT` 统计炉后扫描时按 `DCStoveStationScanId` 分组，**每条扫描记录都计一次产出**
（5JB 每条 ×5）；`Kanban_SMT` 按 `LotId, LotSN, MOId, WorkcenterId, ProductId, Side` 分组去重。
S24 跑双面 `AB` 板，同一批号多次过炉后扫描，日报把重扫重复累加，且未过滤 `IsClear=1`。

### 核对数据（正式库 S24，2026-12-14 07:30~19:30，`WKC1000001J5`）

| 口径 | 条码/扫描行 | 产出 |
|---|---:|---:|
| 原日报（所有扫描行，5JB×5） | 2338 行 | 8438（日报 8436） |
| 去重后（按 LotSN+Side，IsClear=0） | 1226 组 | 4018 |
| 看板 19:13 实拍 | — | 3633 |

同一批号被扫 1 次 422 组、2 次 519 组、3 次 262 组、4 次 23 组；`IsClear=1` 行数为 0，`DCBotMinScan` 无记录。

### 改动

- 200 行 `DCStoveStationScan` 取数改为与看板同口径：
  `WHERE ... AND ISNULL(a.IsClear,0)=0`，
  `GROUP BY a.LotId, a.LotSN, a.MOId, a.WorkcenterId, t.WorkcenterName, a.ProductId, a.Side`，
  产出表达式改为 `CASE WHEN a.LotSN LIKE N'5JB%' THEN 5 ELSE 1 END`。
- 沿用原过程结构，未加 `TRY/CATCH`。

### 部署与回滚

已用 `scripts/proc_sql.ps1 -Action put` 部署，库内 `modify_date = 2026-12-15 18:03:30`。

回滚（恢复到本次修复前、仍带 5JB×5 的版本）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -Name DailyReport_SMT -File tasks/jiban-mes-prod/dev/smt-jaguar-panel-qty/rollback/DailyReport_SMT_before_dedup.sql
```

### 待确认

- 历史 `DailyReport` / `DailyReportDetail`（S24 11-25~12-14 等）仍为旧口径产出，未回补。
