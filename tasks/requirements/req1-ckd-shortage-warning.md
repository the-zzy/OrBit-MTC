---
title: 需求1：基板 CKD 物料漏发预警推送
status: 已完成（2026-12-14 按用户口径收口；程序侧与配载差异子页已上基板正式；ESB 编排导入等平台人工步骤见 tasks/jiban-mes-prod/dev/kd-order-finish/完成步骤.md）
type: 新功能开发
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/kd-order-finish/
recorded: 2026-11-23
---

# 需求1：基板 CKD 物料漏发预警推送

需求已交付，交付物见 [kd-order-finish](../jiban-mes-prod/dev/kd-order-finish/)。

- KDYV 插件包装数据与 SKD6 配载装柜出货数据比对
- KDYN 插件展示完成状态
- 预警提示：**用户确认不做**（2026-12-01），只保留完成状态判定
- 定时任务：每天 02:00。编排 `tasks/jiban-mes-prod/dev/kd-order-finish/基板_CKD订单配载同步_2612020135.bson`，`configId = ESB_FLOW_261202001`（2026-12-02 已领平台流水号，可直接导入）。
- **收尾步骤**：`tasks/jiban-mes-prod/dev/kd-order-finish/完成步骤.md`（领流水号 → 换 ID → 导入 → 改数据源 → 启用 → 验证 → 改状态）。程序侧已完，剩下的都是平台人工步骤，需求未关闭。
- 配载差异子页：已挂基板正式散件订单下，元对象 `MTD1000002F3`，`@I_ParentPKId` 为散件订单主键。

> 需求池记录，已完成。来源：开发需求申请表单截图（2026-11-23 记录）。
