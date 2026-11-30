---
title: 需求1：基板 CKD 物料漏发预警推送
status: 完成状态已上；定时任务草稿未领流水号；差异子页已挂正式
type: 新功能开发
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/kd-order-finish/
recorded: 2026-11-23
---

# 需求1：基板 CKD 物料漏发预警推送

需求已交付，交付物见 [kd-order-finish](../jiban-mes-prod/dev/kd-order-finish/)。

- KDYV 插件包装数据与 SKD6 配载装柜出货数据比对
- KDYN 插件展示完成状态
- 预警提示未单独实现，只有完成状态判定
- 定时任务：每天 02:00。编排草稿 `tasks/jiban-mes-prod/dev/kd-order-finish/基板_CKD订单配载同步_2611271722.bson`。平台流水号未领（登录 401），导入前要换 `configId`。
- 配载差异子页：已挂基板正式散件订单下，元对象 `MTD1000002F3`，`@I_ParentPKId` 为散件订单主键。

> 需求池记录，已完成。来源：开发需求申请表单截图（2026-11-23 记录）。
