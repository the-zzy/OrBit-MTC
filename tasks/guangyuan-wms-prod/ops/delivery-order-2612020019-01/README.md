# 光元 WMS · 交货单 2612020019 撤销/删除排查

> 环境：光元 WMS 正式 `guangyuan-wms-prod`（172.16.9.244 / OrBitXIZC）
> 单据：MESDOName `2612020019`，DeliveryOrderId `GWDO0000SNX7`
> 性质：只读排查，未改任何数据（2026-12-02）

## 现状

- `DeliveryOrder`：状态 10，AffirmResult=0，DeliveryQty=1.0000，Donqty=0，SAP 未回
- `DeliveryOrderItem`：`GWDI000495GA`，物料 `PRD20000FMEF`，数量 310，状态 10
- `KDBoxInfo` 2 条：GY/1、GY/2（`KDBI00061PHH` / `KDBI00061PHI`）
  - ScanOperator `2146610`（朱福平，CKD 仓管员），CreateUserId `SUR1000003P8`（CK3101 武世林）
  - 19:31:40 / 19:37:10 建箱，19:39:14 发箱，StorageStatus=2

## 为什么删不掉

`MESDeliveryOrderDeleteData` 两道拦截：

1. `KDBoxInfo` 存在 `DeliveryName = MESDOName` 的记录 → 「已有扫描记录不能删除」
2. `SUM(DeliveryOrderItem.DeliveryQty) > 0` → 「明细数量 310」

## 撤销插件排查

关键字「撤销」命中（与交货单相关）：

| 类型 | 代码 | 名称 | 光元状态 |
|---|---|---|---|
| PC 插件 | `DLRE` | 发货撤销 | 未挂菜单（MenuCount=0） |
| PC 插件 | `FDCG` | 创建交货单(BMTC) | 已挂 3 个菜单 |
| 移动事务 | `MBO10000019U` | Delivery Repeal GY / 发货撤销(BMTC) | 挂在 FDCG 下 |
| 移动事务 | `MBO10000002E` | Delivery Repeal / 发货撤销 | DLRE 指向，光元未用 |

`Delivery Repeal GY` 两个方法：

- `DeliveryRepeal` → `PDA_GYDeliveryRepeal_new`：要求状态 10（本单符合），校验单号/类别/工号，但**方法体是空壳**，不改任何数据
- `CancelConfirm` → `PDA_DeliveryRepealGY_CancelSubmit`：要求状态 20（本单 10），只把状态改回 10、清司机/车牌/确认信息，**不动 KDBoxInfo**

`DLRE` 对应的 `PDA_DCDeliveryRepeal_new` 会撤销 `DeliveryOrderItemlot`/`WW_FGInventory`/`PackingListItem`，但光元未挂 DLRE，且不处理 `KDBoxInfo`。

DOTV 交货单页本身没有撤销按钮（按钮：RefreshData / DeliveryConfirm / DeliveryUpdate / RejectConfirm / yizuodan / DeleteDeliveryOrder / DownloadShipData）。

## 撤箱排查

- `KDBoxInfo`（`MTD1000000LK`）是 `KDOrderInfo` 的子对象；`MainDelete` 为空，没有任何 `SysMetadataMethod` 按钮调用 `KDBoxInfoDeleteData`
- `SKD4`（SKD散件物料装箱，已挂 3 菜单）→ `ProductSpec BoxPrint` → `DelBoxinfo` → `Txn_BoxInfoUpdateData`：
  - 只把 `KDBoxInfo.NetWeight` 置 0、删 `KDBoxItem`、取消 `ShipBox`、写 `KDBoxInfoModifyHistory`
  - 真正的 `DELETE KDBoxInfo` 在过程里被注释掉，**行保留** → 仍命中交货单删除拦截
- `KDBoxInfoDeleteData` 过程存在，但无页面入口

## 结论

- 标准 UI 没有路径能删除 `2612020019`：发货撤销和删箱都不动 `KDBoxInfo` 的 `DeliveryName` 行
- 要删只能受控写库（先备份，再处理 `KDBoxInfo` / `DeliveryOrderItem` / `DeliveryOrder`），或由业务确认两箱如何冲销
- 本次未执行任何写操作

## 证据

过程缓存：`var/procs/guangyuan-wms-prod/`

- `MESDeliveryOrderDeleteData.sql`
- `PDA_GYDeliveryRepeal_new.sql`
- `PDA_DeliveryRepealGY_CancelSubmit.sql`
- `PDA_DCDeliveryRepeal_new.sql`
- `Txn_BoxInfoUpdateData.sql`
- `KDBoxInfoDeleteData.sql`
