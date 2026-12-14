---
title: 需求13：基板正式环境代码优化（全库）
status: 进行中（2026-12-14 建卡并完成基线对齐；优化工作本身尚未开始）
type: 功能优化
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/code-optimization/
recorded: 2026-12-14
---

# 需求13：基板正式环境代码优化（全库）

对基板正式库 `jiban-mes-prod` 的全量代码做一次系统性优化（以存储过程为主），覆盖正确性、性能、规范三类问题，分批推进、每批可独立发布与回滚。

## 一、现状（2026-12-14 实测）

| 项 | 数值 | 来源 |
|---|---|---|
| 正式库 `dbo` 存储过程总数 | **11183** | `sys.objects WHERE type='P'` |
| 其中 2025-01-01 之后改过 | 1579 | `sys.objects.modify_date` |
| `library/jiban/_procedures/` 已收录 | 510（索引里 510 条，含 1 条库中已无） | `library/jiban/_procedures/index.json` |
| 正式库插件/功能目录（`library/jiban/`） | 760 个 | 目录计数 |

⇒ 库内过程总量远大于已收录量：已收录的 510 个是**功能关联过程**（工作台按 `object.json` 挂名拉取），覆盖的是各功能主链路；其余约 10600 个是历史遗留/中间层/未被功能目录引用的过程。

## 二、基线对齐（2026-12-14 已完成）

跑 `scripts/sync_library_procedures.py jiban`，以库为准把 `library/jiban/_procedures/` 重写成正式库现网定义：

- 共 510 个，已同步 509，**内容有变化 6**，库里已没有 1（`OrbitLocalProcedureSmoke`，本地自测件）。
- 内容变化的 5 个 SQL：`API_GetSolderData`、`API_UploadSolderData`、`CheckObj_ViewList`、`ToolingPlanImportDoMethod`、`Txn_AOIAutoScanBSide`。前两个是本地停留在 Rev7/Rev5、现网已到 Rev9/Rev14；后三个是现场改动后本地未跟进。
- 这 5 个已同步进本机开发库 `orbit_jiban_local`（4 个 update + `CheckObj_ViewList` 新建），差异记录见工具记录里点「查看差异」。

**基线结论：`library/jiban/_procedures/` 现在等于正式库现网，可以直接作为优化起点。**

## 三、优化口径（待与用户确认后固化）

| 优先级 | 类别 | 判据 | 例子 |
|---|---|---|---|
| P0 | 正确性 | 重复写入、漏写、并发覆盖、计数虚高、批次/工单归属错 | `Txn_AOIAutoScanBSide` 完成数量虚高 |
| P1 | 性能 | 大表全扫、前导通配符、缺索引过滤、排序撑 tempdb、NOLOCK 口径不一致 | 追溯类查询 |
| P2 | 规范 | 显式事务、无 TRY/CATCH、返回值不统一、`SELECT *`、命名与注释缺失 | `stored-procedure-rules` 全部条目 |

三条硬约束：
1. **一次一批**（建议按插件目录/业务域切批），一批一批出交付件，不做「全库一次性重写」。
2. **先测试库验证**（`jiban-mes-test`），再发布正式库；正式库发布走 `orbit-deployment.publish_sql`，逐文件带预期结果。
3. **每个改动的过程都留快照 + 回滚件**到 `tasks/jiban-mes-prod/dev/code-optimization/`，改动前后 sha256 记录在案。

## 四、待办

1. **确认优化范围**：只做已收录的 510 个（功能主链路），还是扩到库内全部 11183 个？扩到全量需要先做「过程清单 + 风险打分」的分层抽样。
2. **确认优先级与批次边界**：按 P0/P1/P2 排，还是按业务域（插件目录）排。
3. **建立交付目录** `tasks/jiban-mes-prod/dev/code-optimization/`，落批次清单、每批交付快照、回滚件、验证记录。
4. **首批候选**（待口径确认后再定）：先扫 `library/jiban/_procedures/` 里的 P0 特征（显式 `BEGIN TRAN`、`SELECT *`、无 `TRY/CATCH`、`COUNT` 口径可疑、`LIKE '%...'`），出一张候选清单给用户挑。
