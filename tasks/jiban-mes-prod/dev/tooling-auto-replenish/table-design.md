# 需求5 建表设计（待确认，2026-12-03）

> 按 `dev-create-table` Step 1~4 输出。正式库 `jiban-mes-prod` 只读检索，未做任何写入。
> 库内检索结论：三个表名均不存在（无命名冲突）；沿用库内已有列名 `ProductId` / `WorkcenterId` / `PlanQty` / `MOName` / `NeedQty` / `ToolGroupId` / `ToolTypeId`；`SafetyQty` / `ShortageQty` / `AvailableQty` 库内无同名，可安全使用。

## 已定口径

- 需求套数 = **口径 A**：窗口内 `COUNT(DISTINCT 品号×线体)` 组合数（每组合 1 套）
- 窗口 = `[今天, 今天+4]`（5 天）
- 现有可用 = `SUM(ToolManage.qty) WHERE ToolStatus='1'`，按 `ToolTypeId` 聚合，全厂池化（台账不按线体细分）
- 计划源 = PMC Excel 导入 → `DIPPlan`（MES 排产 `MOScheduleItem` 作交叉校验）

---

## 表1 `ProductToolingRequirement` —— 机型工装需求（主数据，界面维护）

| 列名 | 类型 | 默认 | 说明 |
|---|---|---|---|
| ProductToolingRequirementId | CHAR(12) NOT NULL PK | — | 主键（`Fn_GetObjectPKId` 生成） |
| ProductId | CHAR(12) NOT NULL | '' | 品号，关联 `Product.ProductId` |
| ModelName | NVARCHAR(50) NOT NULL | '' | 机型/品号文本（冗余，便于查询与展示） |
| ToolTypeId | CHAR(12) NOT NULL | '' | 工具类型，关联 `ToolManage.ToolTypeId` |
| ToolGroupId | VARCHAR(12) NOT NULL | '' | 工具类别（方案组），关联 `ToolGroup.ToolGroupId` |
| WorkcenterId | CHAR(12) NOT NULL | '' | 线体；**空串 = 全部 DIP 线**（按 A 口径汇总） |
| NeedQty | INT NOT NULL | 0 | 需求套数（口径 A 的计算结果） |
| SafetyQty | INT NOT NULL | 0 | 安全库存（一期默认 0，不启用） |
| IsAutoCalc | BIT NOT NULL | 1 | 套数是否由系统按计划自动算（人工改过则置 0） |
| CreateUserId | CHAR(12) NOT NULL | '' | |
| CreateDate | DATETIME NOT NULL | GETDATE() | |
| ModifyUserId | CHAR(12) NOT NULL | '' | |
| ModifyDate | DATETIME NOT NULL | GETDATE() | |
| IsCancel | BIT NOT NULL | 0 | |

索引：`IX_ProductToolingRequirement_Product` (ProductId, ToolTypeId)、`IX_ProductToolingRequirement_ToolType` (ToolTypeId)

> 粒度说明：**品号 × 工具类型**。同一品号多线体时 `WorkcenterId` 留空、套数 = 各线组合数之和（口径 A 天然如此）。以后各类工装数量不同，直接按 (品号, 工具类型) 分别填数即可，不用改结构。

---

## 表2 `DIPPlan` —— PMC Excel 导入的 DIP 生产计划

| 列名 | 类型 | 默认 | 说明 |
|---|---|---|---|
| DIPPlanId | CHAR(12) NOT NULL PK | — | 主键 |
| PlanDate | DATE NOT NULL | CONVERT(date, GETDATE()) | 计划日期（Excel Z 列起的日期序列号） |
| WorkcenterId | CHAR(12) NOT NULL | '' | 线体，关联 `Workcenter.WorkcenterId`（由 Excel F 列线别映射） |
| WorkcenterName | NVARCHAR(50) NOT NULL | '' | 线别文本（Excel F 列原值，便于核对） |
| MOName | NVARCHAR(50) NOT NULL | '' | 工单号（Excel G 列） |
| ProductId | CHAR(12) NOT NULL | '' | 品号，关联 `Product`（Excel E 列） |
| ModelName | NVARCHAR(50) NOT NULL | '' | 机型（Excel J 列） |
| PlanQty | DECIMAL(18,4) NOT NULL | 0 | 计划数量（该日期列单元格值） |
| PlanSource | VARCHAR(50) NOT NULL | '' | 来源标识，如 `PMC-Excel` |
| BatchNo | VARCHAR(50) NOT NULL | '' | 导入批次 = Excel 制表日期（如 `2026-11-09`） |
| CreateUserId | CHAR(12) NOT NULL | '' | |
| CreateDate | DATETIME NOT NULL | GETDATE() | |
| ModifyUserId | CHAR(12) NOT NULL | '' | |
| ModifyDate | DATETIME NOT NULL | GETDATE() | |
| IsCancel | BIT NOT NULL | 0 | |

索引：`IX_DIPPlan_PlanDate_WorkcenterId` (PlanDate, WorkcenterId)、`IX_DIPPlan_ProductId` (ProductId)、`IX_DIPPlan_BatchNo` (BatchNo)

> 同批次重复导入按 `BatchNo + PlanDate + WorkcenterId + MOName` 幂等覆盖。

---

## 表3 `ToolingReplenishApply` —— 工装补充申请单（单头）

| 列名 | 类型 | 默认 | 说明 |
|---|---|---|---|
| ToolingReplenishApplyId | CHAR(12) NOT NULL PK | — | 主键 |
| ApplyNo | NVARCHAR(50) NOT NULL | '' | 单号 |
| ApplyDate | DATETIME NOT NULL | GETDATE() | 申请日期 |
| ProductId | CHAR(12) NOT NULL | '' | 品号 |
| ModelName | NVARCHAR(50) NOT NULL | '' | 机型 |
| ApplyStatus | CHAR(2) NOT NULL | '00' | 00待确认 / 01已确认 / 02已关闭 |
| ApplyUserId | CHAR(12) NOT NULL | '' | 工程确认人 |
| ApplyRemark | NVARCHAR(400) NOT NULL | '' | 工程判定意见 |
| PushStatus | CHAR(2) NOT NULL | '00' | 00未推送 / 01已推送 / 02推送失败 |
| PushTime | DATETIME NOT NULL | GETDATE() | 最近推送时间 |
| PushGroup | NVARCHAR(100) NOT NULL | '' | 推送群 |
| CreateUserId / CreateDate / ModifyUserId / ModifyDate / IsCancel | — | — | 同表1 |

索引：`IX_ToolingReplenishApply_Product` (ProductId)、`IX_ToolingReplenishApply_Status` (ApplyStatus)

## 表4 `ToolingReplenishApplyItem` —— 工装补充申请单（明细）

| 列名 | 类型 | 默认 | 说明 |
|---|---|---|---|
| ToolingReplenishApplyItemId | CHAR(12) NOT NULL PK | — | 主键 |
| ToolingReplenishApplyId | CHAR(12) NOT NULL | '' | 关联申请单 |
| ToolTypeId | CHAR(12) NOT NULL | '' | 工具类型 |
| ToolGroupId | VARCHAR(12) NOT NULL | '' | 工具类别 |
| WorkcenterId | CHAR(12) NOT NULL | '' | 线体 |
| NeedQty | INT NOT NULL | 0 | 需求套数 |
| AvailableQty | INT NOT NULL | 0 | 现有可用套数（全厂池化） |
| ShortageQty | INT NOT NULL | 0 | 缺口 = 需求 − 可用 |
| ApplyQty | INT NOT NULL | 0 | 申请套数（工程可改） |
| PlanStartDate | DATE NOT NULL | CONVERT(date, GETDATE()) | 计划起始日（最早用到该工装的日期） |
| CreateDate / ModifyDate / IsCancel | — | — | 同表1 |

索引：`IX_ToolingReplenishApplyItem_ApplyId` (ToolingReplenishApplyId)

---

## 还没定的（不影响建表，先记着）

1. **企微机器人 Key / 接收群 / @工号** —— 阻塞推送环节。
2. **各类工装套数是否相同** —— 表结构已支持分别填数，一期先按相同处理。
3. **Excel → MES 的导入通路**：手工放共享目录由定时任务读，还是做成工具页上传文件。
4. **是否要 MES 审批流** —— 一期只通知 + 单据状态。
