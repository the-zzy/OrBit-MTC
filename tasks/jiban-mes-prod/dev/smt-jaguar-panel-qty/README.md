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
