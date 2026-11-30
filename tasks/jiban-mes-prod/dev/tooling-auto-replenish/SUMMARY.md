# 需求5 套模、工装数量自动补充及申请 — 交接摘要

> 一页看完。详细证据见同目录 `data-readiness.md` / `plan-source.md` / `accuracy.md` / `root-cause.md`。

## 状态
方案已成型，**等两个拍板**（见末尾）。正式库全程只读，未做任何写入。

## 库与对象
- 库：基板 MES `jiban-mes-prod`（正式）/ `jiban-mes-test`（测试）
- **DIP车间 = `DivisionId = 'DIV1000000WF'`**（D01~D25）；SMT车间 = DIV1000000TZ（**不涉及工装**）
- 工艺 Excel：`DIP-2车间生产计划表2026-11-09.xlsx`（正表 1646 条「日期×工单」明细、1539 工单、330 品号、13 条 D 线、2026-11-09~12-18）

## 核心结论
1. **工装需求主数据基本是空的**：`toolmodel` 机型口径与现役机型 join 命中 0；`Tool_Product` 工具 ID 失效 96%；`ToolManageItem` 绑的是 `303*` 老机型；在产 5xx 族机型命中 0。
2. **现成配置载体**：`Workcenter_ToolNeedQty`（线体+工具类型+需求数量）已配 3 条 DIP 数据：D01/2B8=60、D01/2B9=9、D04/2B8=70。
3. **计划源 = PMC 的 Excel**。MES 侧 `SMTDailySchedule`（SAP 每天下发）与 Excel **同口径**（D02 5828=5828、D12 6300=6300、D24 9812=9812），但只到**当天**；MES 没有未来计划。
4. **数量不一致的根因**：不是算错，是两边数据时点不同（Excel=11-09 快照，MES=SAP 当日排产）+ 未来计划不在 MES。

## 数据要点
- 工具台账 `ToolManage` 60727 行：一行=一个实物，`ToolStatus` 1可用/2停用/3报废，`qty`=数量，`CanuseNumber`=已用次数
- 工具类别 `ToolGroup` 14 组（TV电源板（套模/高压工装/测试工装）、AV机型(分板/套模/WIFI测试工装)…）+ `ToolGroupItem`（多对多，按类别统计须去重；5 个工具类型无类别）
- ⚠️ `URC1000000O9`：10929 个实例、**84.6% 已报废、可用仅 6**、无类别映射
- ⚠️ 工装不按 DIP 线细分（52% 挂「基板工程部 101020404」，28% 无归属，D01 仅 557 条且全报废）→ **可用数按工具类型聚合，不按线体隔离**

## 取数铁律
1. **计划读新表 `DIPPlan`**（由 PMC Excel 定时导入），不读 MES 排产
2. **只要 DIP 车间线体**（DIV1000000WF）
3. **按机型聚合，不按天比对**（日期口径不同，按天比对准确率只有 26.9%）
4. 若必须读 MES 排产：**按工单取最新一条**（370/2345 工单跨批次重复；全局最新批次 `SMT20261120152423` 里**没有 D 线**）

## 准确率（vs Excel，正式库实测）
| 维度 | 结果 |
|---|---|
| 工单数量完全相等 | 84.7%（误差中位数 0%） |
| 机型一致 | 100% |
| 机型精确率 | 100%（召回 57%） |
| (日期+线体+机型) | 精确率 26.9% / 召回 11.3% |
| MES 前瞻 | 只有今天+3 天（11-26） |

## 落地步骤
1. 建 `DIPPlan` 表（PlanDate/WorkcenterId/MOName/ProductId/PlanQty/PlanSource）
2. Excel 导入脚本（解析器已跑通：`tools/xlsx_dump.py`）+ 定时任务
3. 工装需求配置：复用 `Workcenter_ToolNeedQty`（线体维度）或新建机型维度表
4. 缺口计算过程（需求 − 可用）+ 申请单 + 企微推送（`API_SendWXGroupImage`）
5. 交叉校验：`SMTDailySchedule`（当天逐格）、`Workcenter_Plan`（当天线体汇总）

## 待拍板
1. **PMC 的 Excel 怎么给到 MES**（共享目录/邮件/MES 界面导入）—— 唯一能让量与 PMC 一致的通路
2. **工装需求按线体配（复用现成表）还是按机型配（新建表）**
3. DIP-2 具体哪几条 D 线（MES 有 25 条，Excel 用 13 条）
4. Excel 制表日列（Z 列）口径：11-09 那列 D 线合计 252180，MES 同日 24515，差 10 倍
5. 企微 Key / 接收人工号 / 缺口口径 / 是否要审批流

## 工具脚本（只读，可复跑）
`tools/`：`xlsx_dump.py`（Excel 解析）、`accuracy.py`（准确率）、`daily_vs_excel.py`、`wc_vs_excel.py`、`plan_reconcile.py`、`plan_final.py`、`plan_link.py`、`plan_offset.py`、`plan_detail.py`
