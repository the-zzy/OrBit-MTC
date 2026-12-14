---
title: 炉后自动检查 B 面完成数量虚高（超出需求数量）
status: 已完成（2026-12-10 过程修复与数据清理已上基板正式：5564→428 行、20 行误记批号改归属；12-11 重复扫描防重已发布；2026-12-14 按用户口径收口）
type: 无 OA 异常问题
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/README.md
recorded: 2026-12-10
---

# 炉后自动检查 B 面完成数量虚高（超出需求数量）

| 项目 | 记录 |
|---|---|
| 来源 | 现场照片反馈，无 OA |
| 功能 | 炉后自动检查（插件 `DSSS` → 事务对象 `DC StoveStation AutoScan`，`MTO10000013I`），B 面 |
| 库 | 深圳基板 MES 正式 `jiban-mes-prod`（`172.16.9.111` / `OrBitXIZC`） |
| 涉及过程 | `dbo.Txn_AOIAutoScanBSide` |
| 涉及表 | `dbo.DCBotMinScan`（约 7129 万行 / 17.5 GB） |

## 现象

2026-12-10 12:58 现场照片：工单 1011282709（`MOD10000KHYA`）、产品 515LTY954S20、线体 S02、B 面，需求数量 3000，完成数量 5308。

## 根因

- 完成数量按记录行数计（`COUNT(FrameQnty) FROM DCBotMinScan WHERE MOId AND Side`），不去重。
- B 面写入无防重，A 面过程有 `NOT EXISTS (LotSN + Side + SpecificationId)`。
- 写入工单取页面选中的工单（`@MOId` 参数），不是批号自己的工单。
- 机台对同一托反复出结果文件：642 次提交 / 51 托，44 托被重复扫 1–87 次，间隔约 11 秒。原因未定位，需现场或机台侧确认。

## 已做（2026-12-10，均已发布基板正式）

| 编号 | 内容 | 回滚件 |
|---|---|---|
| `e76cb75630c5437380d5d3a95fc01148` | `Txn_AOIAutoScanBSide` 末尾计数改为按批号去重后 `SUM(MAX(FrameQnty))`，其余逐字不动 | `Txn_AOIAutoScanBSide.rollback.sql` |
| `624c970c9d054e85a227261e138078aa` | 清理该工单 B 面重复行 5564 → 428（删 5136 行，每批号留最早一行） | `cleanup-duplicates.rollback-01~05.sql` |
| `3c8d22ff410a43f7a8da12576dd0ee3c` | 20 行误记批号改归属 `MOD10000KHYA` → `MOD10000KAKU`（工单 001011265956） | `reattribute-misrecorded.rollback.sql` |

当前状态：工单 001011282709 B 面 408 行 / 408 批号，页面完成数量应为 408；工单 001011265956 B 面 20 行 / 800 板。

## 待办

- 现场观察：同一托重复扫时数字不再涨；托批行（`FrameQnty` = 拼板数）的线体，完成数量会从托数变成板数。
- 机台为什么对同一托反复出结果文件。
- 写入逻辑没改：工单归属（仍取页面选中的工单）、插入防重。
- 那 20 个批号过站时的 `DataChain` 工单仍是 `MOD10000KHYA`，未改；核对 `DataChain` 需授权。
- 其它工单是否有同样的重复和误记，未查；`scope-check.sql` 需授权。
- 返修后重扫的板是否计数，口径未定。

## 文件

- 交付与回滚：`tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/`
- 排查记录与根因：`tasks/jiban-mes-prod/ops/moct-finish-qty/README.md`
