# 总装 CKD 柜量配置（SKD6）链路核实

- 环境：总装正式 `zongzhuang-mes-prod`（只读核实，无写库、无代码改动）
- 日期：2026-12-09
- 起因：续写《CKD 出货数据流转》文档「二、全链路（一条主键链）」的总装侧，需先确认 SKD6「订单柜量配置」的对象结构与按钮行为
- 结论来源：`SysPlugIn` / `SysMetadata` / `SysMetadataFieldGroup` / `SysMetadataMethod` / `SysText` / 表结构，全部查自现网，未使用 `library/zongzhuang/` 历史快照的结论

## 一、入口与页签树

插件：`SKD6` = 订单柜量配置（`Plugin Standard.dll`，`MetadataId = MTD10000024T`）。

| 序 | 元对象 | MetadataId | TreeView / MainView | 性质 |
|---|---|---|---|---|
| 01 | ContainerInfo（柜号主档） | MTD10000024T | ContainerInfoTreeView / ContainerInfoMainView | 可增改删，Save=`ContainerInfoSaveData`，Delete=`ContainerInfoDeleteData` |
| 02 | ContainerItem（货柜明细） | MTD10000024U | ContainerItemTreeView / ContainerItemMainView | Save=`ContainerItemSaveData`，Delete=`ContainerItemDeleteData` |
| 3 | ContainerKDOrderInfo（订单列表） | MTD10000024V | ContainerKDOrderInfoTreeView / ContainerKDOrderInfoMainView | 只读（无 Save/Delete） |
| 4 | ContainerMaterial（物料配载） | MTD10000027W | ContainerMaterialTreeView / ContainerMaterialMainView | 子页，父 = ContainerKDOrderInfo；Save=`ContainerMaterialSaveData` |
| 5 | UnContainerMaterial（未物料配载明细） | MTD1000002G7 | UnContainerMaterialTreeView | 只读 |
| 6 | ContainerMaterialKG（配载重量信息） | MTD1000002G9 | ContainerMaterialKGTreeView | 只读 |
| 5 | ContainerKDBoxInfo（扫箱入柜） | MTD10000024W | ConKDBoxInfoTreeView / ConKDBoxInfoMainView | 独立主档；Save=`IntoContainerItemSaveData` |

`ContainerInfo` 关键字段：`ContainerName` 柜名、`ContainerPreSN` 预柜号、`ContainerSN` 正式柜号、`ContainerType` 柜型、`StowageType`（整机/散件）、`SONameStr` 本柜订单串、`ShipDate` 出货日、`Status`、`IsCancel`、`CreateDate`。

`ContainerItem` 关键字段：`ContainerInfoId`、`KDOrderInfoId`、`ProductId`、`RealQty`（配载数量）、`Status`、`IsCancel`。

`KDBoxInfo`（箱表，1356 万行 / 6.7 GB，P1 级）：`Container`（箱挂柜号）、`DeliveryName`、`ScanOperator`、`BoxSeq`、`OrderName`、`BoxNumber`。

## 二、按钮清单（现网 SysMetadataMethod + SysText 文案）

| 按钮文案 | MethodName | SQLDoMethod | 所属页签 |
|---|---|---|---|
| 发送邮件 | ContainerInfoSendEMail | ContainerInfoSendEMailDoMethod | ContainerInfo |
| 取消完成状态 | CancelCompletionStatus | ContainerInfoDoMethod | ContainerInfo |
| 出货解锁 | ShipmentLockLogUnlock | ShipmentLockLogUnlockDoMethod | ContainerInfo |
| 尾柜放行 | AllowContainerCheck | PDA_AllowContainerCheckDoMethod | ContainerInfo |
| （SyncJBOrder） | SyncJBOrder | ContainerInfoSyncJBOrderDoMethod | ContainerInfo |
| 选择订单 | SelectOrderName | SelectOrderNameDoMethod | ContainerKDOrderInfo |
| 订单批次解锁/上锁 | KDOrderLockOrUnLock | ContainerKDOrderInfoDoMethod | ContainerKDOrderInfo |
| **批量配置物料** | AddContainerM | ContainerMaterialDoMethod | ContainerMaterial |
| 按栈板号配置物料 | AddContainerByPallet | ContainerMaterialDoMethod | ContainerMaterial |
| **绑定货柜** | AddBoxIntoContainer | AddBoxIntoContainerDoMethod | ContainerKDBoxInfo |

「批量配置物料」＝ `ContainerMaterial` 页的 `AddContainerM`，与「按栈板号配置物料」共用 `ContainerMaterialDoMethod`。

## 三、与基板侧的接点

基板 `KDOrderInfo.OrderName` 与总装 `KDOrderInfo.OrderName` 同号（`JB…`）；基板侧定时/手动同步过程用 `OPENQUERY([172.16.8.31])` 读总装 `ContainerItem` / `ContainerInfo` / `KDOrderInfo`，按 `OrderName` 对齐，取 `ContainerItem.RealQty` 作为已装柜数量，与包装数相等即把基板订单置「已完成」。参见 `tasks/jiban-mes-prod/dev/kd-order-finish/`。

## 四、现网数据概览（2026-12-09）

- `ContainerInfo` 18,333 个柜；`ContainerItem` 498,699 条配载明细。
- 当天新建的柜多为「总装散料柜」，`ContainerType=40HQ`、`StowageType=散件`；有正式柜号的（`ContainerSN` 非空）`Status=1`，柜号仍空着的一般 `Status=0`；存在 `IsCancel=1` 的作废柜。
- `KDBoxInfo` 属 P1 大表，查箱明细必须带 `Container` 等索引条件。

## 五、待确认（本轮未做）

1. `ContainerMaterialDoMethod` 正文未读：`AddContainerM` 是否「按选中行批量覆盖同一数量」、是否覆盖已有行、`RealQty` 的取数来源都还没定死。
2. `AddBoxIntoContainerDoMethod` 正文未读：扫箱入柜的校验规则、是否同时写 `KDBoxItem`。
3. 现场实际用哪个插件扫箱装柜：PC 端为 SKD6 的 `ContainerKDBoxInfo`「绑定货柜」；PDA 侧另有 `SKD18` SKD预入库(PDA)（OrDroid 插件）与 `SKDI` SKD 预入库（`PluginMESMobile.dll`），需走移动事务梳理确认谁写 `KDBoxInfo.Container`。
4. 原计划提到的候选「CKD 预入库」在总装正式库 `SysPlugIn` 中**不存在**（只有 CKD包装扫描 / CKD装箱 / CKD绑板），不要写进操作手册。
5. 基板侧《CKD 出货在 JIBAN 基板库的数据流转》原文不在本仓库（`tasks/` 与全库均无），合并成一篇前需另行提供。
