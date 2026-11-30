# 数量不一致：根因与落地方案

- 结论先说：**MES 的数字本身没错，和 Excel 是同一套口径；不一致是因为"两边数据时点不同 + 未来计划不在 MES"。**
- 证据脚本：`tools/daily_vs_excel.py`、`tools/wc_vs_excel.py`、`tools/accuracy.py`（只读，可复跑）

---

## 一、根因一：口径一致，差在版本（已实证）

同一 (日期, 线体, 机型) 单元格，MES 与 Excel **大量完全相等**：

| 日期 | 线体 | 机型 | Excel | MES |
|---|---|---|---:|---:|
| 11-12 | D02 | 514C3012M07 | 5828 | **5828** |
| 11-12 | D12 | 514C3012M07 | 6300 | **6300** |
| 11-12 | D24 | 515C72696M13 | 9812 | **9812** |
| 11-12 | D18 | 514C6512M07 | 956 | **956** |
| 11-12 | D01 | 514C3012M07 | 5800 | 5816 |
| 11-12 | D21 | 514C5513M08 | 5272 | 5044 |
| 11-09 | D25 | 513C5031M16 | 3900 | **3900** |

**两边算的是同一件事**，同一时刻查到就相等。

不一致的原因：
- **Excel 是 PMC 在 2026-11-09 做的 40 天计划快照**（标题写着"制表日期：2026-11-09"）
- **MES 的 `SMTDailySchedule` 是 SAP 每天下发的当前排产**，由 `ReceiveSAP_SMTDailySchedule` 每天 MERGE 刷新（`ItemName='paichan'` 的 XML → `matnr/aufnr/line_type/todayqty/pdate`）
- 计划一调整，历史格的量跟着变 → 同一个格子在不同时点查，结果不同

## 二、根因二：MES 侧没有未来计划

| 表 | 最大日期 | 来源 |
|---|---|---|
| `SMTDailySchedule` | **2026-11-23**（今天） | SAP `paichan` XML，每天下发 |
| `Workcenter_Plan` | **2026-11-23**（今天） | `ReceiveSAP_SMTDailySchedule` 里 AutoJob 按当天汇总 SMTDailySchedule 写入 |
| `MOScheduleItem` | 2026-11-26（今天+3） | PMC 每次导入生成一个批次 `SMT{时间戳}` |

SAP 的 `pdate` 只到当天，所以 **11-24 起 MES 完全没有计划数据**，而 Excel 覆盖到 12-18（12-18 Excel 196566 / MES 0）。

→ **MES 里没有"未来 3 天的 DIP 计划"这回事，唯一的前瞻源是 PMC 的 Excel。**

## 三、根因三：Excel 制表日列口径特殊

Excel 11-09（制表当天）那一列 D 线合计 **252180**，MES 同日只有 **24515**（差 10 倍）；其余日期吻合度高。

Excel 表头有两个线索指向这一点：
- Z2 = `制表日期：2026-11-09`（Z 列既是第一列日期又是制表日）
- X4 = `12号以后需求`（X 列是需求汇总列）

→ 制表当天的列可能混入了"12 号以后需求/未投料量"，**需 PMC 确认 Z 列口径**。

## 四、其他候选表已排查

| 表 | 结论 |
|---|---|
| `IPSD 导入生产计划表`（静态事务 `ImportProductionSchedule`） | 存在，但 ObjectScript 只写 `ProductionSchedule`（整机 TV 客户口径，字段全 nvarchar，2017 年后停用，280 行历史）——**接不住 DIP 工位级计划** |
| `DayliPlan` | 2017 年停用 |
| `ProductionSchedule` | 2017 年后停用 |
| `ScheduleWeek` / `SMT_SRTA_ProductSchedule` | 空 / 2021 年停用 |
| `MOOnLine` | **空表**（0 行） |
| `MOScheduleItem` | SMT 排产口径，日期与 DIP 投料日不一致（逐日比值 0.45~2.90） |

---

## 五、落地方案：让 MES 的量 = PMC 的量

### 主方案：把 PMC 的 Excel 计划导入 MES

**数据流**

```
PMC 每天更新 DIP-2 生产计划表.xlsx
   ↓  （定时脚本，已写好解析器 tools/xlsx_dump.py）
MES 新表 DIPPlan（工单+线体+日期+机型+数量）
   ↓
工装需求匹配 → 缺口计算 → 企微推送
```

**新建表 `DIPPlan`**（按 `dev-create-table` 技能产出）：

| 字段 | 说明 |
|---|---|
| `DIPPlanId` | 主键 |
| `PlanDate` | 计划日期 |
| `WorkcenterId` / `WorkcenterName` | DIP 线体 |
| `MOName` | 工单号（Excel G 列，补齐 12 位） |
| `ProductId` / `prdname` | 机型（Excel E 列）→ 关联 `Product` |
| `PlanQty` | 当日数量 |
| `PlanSource` | 来源（Excel 批次/文件名） |
| `CreateDate` | 导入时间 |

**导入方式（二选一）**

| 方式 | 说明 | 评估 |
|---|---|---|
| **A. 定时脚本解析 Excel 直接入库**（推荐） | PMC 把 Excel 放到共享目录 / 邮件附件；Windows 计划任务每天跑，解析后 MERGE 进 `DIPPlan` | 解析器已跑通（1646 条明细稳定读出）；**量与 PMC 表 100% 一致，零争议**；不改 MES 现成代码 |
| B. 改造 `IPSD 导入生产计划表` | 让 PMC 在 MES 界面选 Excel 导入 | 要改 13398 字符的 ObjectScript 逻辑 + 改写目标表，风险和工时都高 |

### 辅助校验

导入后用 MES 现有数据双校验，错了立刻能发现：

1. `SMTDailySchedule`（SAP 当日排产，D 线有数据）—— 逐 (日期,线体,机型) 比对当天量
2. `Workcenter_Plan`（AutoJob 写的当天线体汇总）—— 线体级总量比对

### 需求侧已就绪的配置载体

- **`Workcenter_ToolNeedQty`** 已存在"工位工装需求数量"配置（现只有 3 条）：**D01 / URC1000002B8 = 60**、**D01 / URC1000002B9 = 9**、**D04 / URC1000002B8 = 70**（S 线是 Feeder 类 1~2）
  → 需求说的"按机型方案设置所需工装夹具的类型及数量"，**粒度可以按线体**，且有现成表可扩展，不必新建主数据表
- **待确认**：需求到底要按**线体**配（复用 `Workcenter_ToolNeedQty`）还是按**机型**配（新建 `ProductToolingRequirement`）。按线体配的话，现成表 + 3 条样例数据，改造成本最低

---

## 六、马上要定的三件事

1. **PMC 的 Excel 怎么给到 MES**：共享目录？邮件？还是 PMC 自己走 MES 界面导入？
2. **需求配置粒度**：按线体（复用 `Workcenter_ToolNeedQty`）还是按机型（新建表）？—— 需求原文"按机型方案分类设置"，但现成表是线体维度
3. **Excel 制表日列（Z 列）口径**：11-09 那列为什么比 MES 大 10 倍（是否含"12 号以后需求"）？
