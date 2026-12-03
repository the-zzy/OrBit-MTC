# 创建交货单(BMTC)

库：`guangyuan-wms-prod`（光元 WMS 正式）。PDA 插件 `FDCG`（创建交货单(BMTC)，`PluginMESMobile.dll`）。

一个插件挂 4 个移动事务对象，按页面顺序：

| 顺序 | 对象 | 页面 |
|---|---|---|
| 01 | `FG Delivery Create GY` | 创建交货单(BMTC) |
| 02 | `FG Delivery Scan GY` | 发货扫描(BMTC) |
| 03 | `FG Delivery Confirm GY` | 发货确认(BMTC) |
| 04 | `Delivery Repeal GY` | 发货撤销(BMTC) |

用来干什么：光元 BMTC 散件发货的一条龙 PDA 流程——建 MES 交货单 → 扫箱/条码挂到交货单 → 发货确认 →（异常时）撤销。

怎么打开：PDA 功能「创建交货单(BMTC)」，按页签 1 → 4 操作。

> 本次未走工作台标准拉取，字段和按钮来自 `query_meta.ps1 -Action mobile -Key FDCG` 与 `var/procs/guangyuan-wms-prod/` 下的过程。

## 怎么用

### 1. 创建交货单（FG Delivery Create GY）

1. 扫「操作员」工号（必填，须在 `PersonInfo` 有效）。
2. 扫/选「发货指令」（值列表 `ShowDelivery`），带出「出货识别号」「预计出货数量」。
3. 按需填「柜号」（11 位：前 4 位字母 + 后 7 位数字）、仓库、截补料标识。
4. 点「创建交货单」→ `PDA_GYDeliveryOrderCreate`。

写什么：新增 `DeliveryOrder`（状态 10）+ `DeliveryOrderItem`；必要时新增 `OrigDelivery`；成功提示「交货单创建成功，单号 …」。

失败提示：工号无效、发货指令无效、请继续输入发货指令、柜号必须 11 位/头四位字母/后七位数字、一个识别号只能对应一个柜号、排期订单号不一致、预计发货数量已超排期数量。

### 2. 发货扫描（FG Delivery Scan GY）

1. 进入页面自动查（`ShowData`、`SetRow`）。
2. 选/扫「MES交货单」（值列表 `MesDoNameList_ViewWindow`）。
3. 扫「条码」（箱码/SN），`DeliveryScan` → `PDA_GYFGDeliveryScan`。

校验：条码存在、未出货、已做预入库、物料在交货单内、散件订单与交货单不冲突、订单号一致。

写什么：`KDBoxInfo` 回写 `DeliveryName`=交货单、`Container`、`IssuerDate`=当前时间；`DeliveryOrder.PONO` 同步订单号。成功提示「发货扫描成功！」。

这就是箱记录挂到交货单上的动作（2612020019 的两箱就是 19:39:14 这一步挂上的）。

### 3. 发货确认（FG Delivery Confirm GY）

1. 进入页面自动 `DeliveryQuery`，带出 `LotInfo` 网格。
2. 点「发货确认(仅确认MES交货单)」→ `PDA_GYFGDeliveryConfirm`。

校验：交货单有效、操作员已扫、账号已绑定 SAP、未重复确认、已扫描、散件订单已扫完。

写什么：明细 `DeliveryOrderItemStatus=20`、`DeliveryQty=DonQty`；主表 `DeliveryOrderStatus=20`、`AffirmDate/AffirmUserId/AffirmResult=1`。成功提示「MES确认成功[…]」。

### 4. 发货撤销（Delivery Repeal GY）

1. 扫「交货单号」、扫「操作员」。
2. 「发货撤销」是隐藏方法（`DeliveryRepeal`），一般由扫描回车触发 → `PDA_GYDeliveryRepeal_new`：
   - 只校验单号、条码类别（成品/外箱/栈板）、工号，要求状态 = 10；
   - **方法体是空壳**，注释里的“扫描箱号回推”没实现，只返回「发货撤销成品!」，不改数据。
3. 「取消发货确认」按钮 → `PDA_DeliveryRepealGY_CancelSubmit`：
   - 要求状态 = 20（10 会提示「MES 未执行发货确认，不允许取消确认」）；
   - 把主表改回 10，清司机/车牌/确认信息；明细状态改 10、`DonQty=0`，数量从 `DeliveryReleaseItem.Qty` 重置。

注意：这一页**不处理 `KDBoxInfo`**，箱记录仍挂在交货单上。

## 流程图

```mermaid
flowchart TD
  open[打开 创建交货单BMTC]
  p1a[扫操作员]
  p1b[扫发货指令]
  p1c[点创建交货单]
  p2a[选MES交货单]
  p2b[扫条码]
  p3a[发货确认]
  p4a[扫交货单号/操作员]
  p4b[发货撤销]
  p4c[取消发货确认]
  open --> p1a --> p1b --> p1c
  p1c --> p2a --> p2b
  p2b --> p3a
  p3a --> p4a --> p4b
  p4a --> p4c
```

## 按钮

| 页面 | 界面上叫 | 方法 | 过程 | 点下去做什么 |
|---|---|---|---|---|
| 创建 | 创建交货单 | `DeliveryOrderCreate` | `PDA_GYDeliveryOrderCreate` | 建交货单+明细，状态 10 |
| 创建 | （隐藏）创建MES交货单 | `CreateDelivery` | `PDA_GYDeliveryOrderCreate` | 建单分支 |
| 创建 | （隐藏）发货指令/出货识别号/预计数量 | `ShowDelivery` / `ShowOldDelivery` / `GetExpectDeliveryQty` | `PDA_GYDeliveryOrderCreate` | 带出指令、旧单、预计数量 |
| 扫描 | 发货扫描 | `DeliveryScan` | `PDA_GYFGDeliveryScan` | 箱/条码挂交货单，写 `DeliveryName`/`IssuerDate` |
| 确认 | 发货确认(仅确认MES交货单) | `DeliveryConfirm` | `PDA_GYFGDeliveryConfirm` | 交货单状态 10 → 20 |
| 确认 | （隐藏）关闭单号 | `CloseDeliveryorder` | `PDA_GYFGDeliveryConfirm` | 关闭明细 |
| 撤销 | 发货撤销（隐藏） | `DeliveryRepeal` | `PDA_GYDeliveryRepeal_new` | 只校验，不改数据 |
| 撤销 | 取消发货确认 | `CancelConfirm` | `PDA_DeliveryRepealGY_CancelSubmit` | 状态 20 → 10，清确认信息 |

## 关键字段

| 界面上叫 | 参数名 | 类型 | 说明 |
|---|---|---|---|
| 操作员 | `Operator` | C | 工号，必填 |
| 发货指令 | `DeliveryNote` | C | 值列表带出 |
| 出货识别号 | `OrigDelivery` | C | 只读 |
| 柜号 | `LicensePlate` | C | 11 位校验 |
| 预计出货数量 | `ExpectDeliveryQty` | I | |
| MES交货单 | `MESDOName` | C | 扫描页选择 |
| 条码 | `LotSN` | C | 扫描页必填 |
| 交货单号 | `DeliveryOrderName` | C | 撤销页必填 |
| 条码类别 | `SNType` | C | 成品/外箱/栈板 |

## 说不清的

- `PDA_GYDeliveryRepeal_new` 是空壳，撤销扫描实际不会回推任何数据；真正改状态的只有「取消发货确认」，且只处理 20 → 10。
- 撤销页不动 `KDBoxInfo`，所以“撤销”后箱记录仍挂在交货单上，交货单依旧删不掉。
- 创建过程约 3 万字符，只记录了提示和主写入点，未逐行覆盖全部分支。
