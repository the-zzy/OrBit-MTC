# 光元 WMS · 交货单 2609290021-01 造数与改值

> 环境：光元 WMS 正式 `guangyuan-wms-prod`（172.16.9.244 / OrBitXIZC）
> 来源：按 Excel 导出模版第 7 行反推字段，在光元 WMS 全新造一张交货单
> 会话：`7e943199-d518-4139-b48f-7dd3798fae1c`（2026-11-24 ～ 11-25）
> 状态：**已完成**（2026-12-01 收尾）

## 背景

模版第 7 行（MES 交货单 2609290021）在三个库里都不存在；同一单号 `2609290021` 在光元 WMS 与墨西哥库各有一张完全不同的单，无法复用。经确认按新号 `2609290021-01` 在**光元 WMS**全新造。

字段映射依据 `MESDeliveryOrderMainView`（墨西哥库）导出视图的列定义。

## 现状（2026-12-01 复核）

| 表 | 主键 | 关键值 |
|---|---|---|
| DeliveryOrder | GWDO0000SNR6 | MESDO 2609290021-01，SAPDO 3080054629，MBLNR 4906775742，运单 5337571794，散件，状态 50，Createdate 2026-09-29 19:23:06，AffirmDate 19:45:06，创建人 1211385，SAPMsg「交货单3080054629创建成功」/「物料凭证4906775742/2026创建成功！」，客户 CUS100000839(VD)，工厂 FAC1000000TJ(2200)，DeliveryQty/Donqty 2160 |
| DeliveryOrderItem | GWDI0004958T | 行号 00010，DeliveryQty=DonQty=2160，UOMId UOM10000001O，状态 20；**ProductId / CustomerOrder / LGORT / BATCH 为空** |
| DeliveryOrderVehicleExt | DOVE000000ZT | 计划 CH0001202609280012，订舱 DHL，车牌 粤BPV833，ShipmentName `-`，进厂 2026-09-29 19:10:06，出厂 20:08:06，TransportOrderNo / SealNo 空 |
| DeliveryRelease | DLR100005REK | VBELN 2190019979，KUNNR/ZDATE/ZEDATE/UNAME/ZAUDIT 全空 |
| Customer | CUS100000839 | VD |
| SysUser | SUR1000005K5 | CK2014，IsActivity=0，密码空，占位不可登录 |

## 变更记录

| 时间 | 内容 | 交付件 |
|---|---|---|
| 2026-11-24 | 造数：DeliveryOrder / DeliveryOrderItem / DeliveryOrderVehicleExt / DeliveryRelease / Customer / SysUser 6 张表新增 | — |
| 2026-11-24 | 状态 NULL → 50 | — |
| 2026-11-24 | 补交货数量：新增明细 GWDI0004958T（2160），主表 DeliveryQty / Donqty 同步 2160 | — |
| 2026-11-25 | 计划 CH0001202602040025（SAP 3010480915 / MES 2602040025）进出厂时间改 2026-02-06 09:25 / 10:36 | `20261125-upd-vehicle-time.sql` |
| 2026-12-01 | 计划 CH0001202609280012 车牌 粤BB18338 → 粤BPV833 | `20261201-upd-plate.sql` |

## 写操作方式

正式库写入走一次性直连脚本（`scripts/secret_env.py` 加载凭据 + `pymssql`），执行完即删；SQL 留存为本目录下的交付文件。未使用 MCP `execute`（带参过程传参有缺陷）。

## 遗留

- `DeliveryOrderItem.GWDI0004958T.ProductId` 为空，导出会不带物料号；用户确认暂不补。
- 订舱号库里是 `DHL`、运单号 `5337571794`；导出视图口径与原始列不一致，以库内列为准。
- 墨西哥 `mexico-mes-prod` 曾与光元 WMS 共用同一实例配置，已改指 `10.250.9.38 / TV`（见 `db/catalog/mexico-mes-prod`），无需再动。
