# 基板主要业务的实际交易记录

统计对象为正式 `OrBitXIZC`，2026-12-11 10:54 左右只读采集。截止点为 12 月 11 日 00:00（北京时间），近 7、30、90 个完整自然日分别自 12 月 4 日、11 月 11 日、9 月 12 日起算，含起日。每项为对应表的记录行数，保留取消记录。业务记录与界面点击是不同的统计单位。 [聚合结果](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/counts.json) · [查询模板](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/window.sql.template)

| 业务环节 | 记录及归属 | 近 7 天 | 近 30 天 | 近 90 天 |
| --- | --- | ---: | ---: | ---: |
| 来料点收 | `VendorDeliveryRes` 创建记录，可关联送货单与后续来料检验 | 1,990 | 9,409 | 25,049 |
| 领料批次出库 | `PickingListItemLot` 创建记录。另按出库时间独立复核 7/30 天，结果相同 | 30 | 13,827 | 54,454 |
| 辅料备料计划 | `ALFL` 操作的 `AccessoryIssue` 主档创建记录 | 0 | 0 | 0 |
| 锡膏出冰箱 | `AccessoryOutRefrigerator` 创建记录 | 937 | 4,229 | 10,643 |
| 锡膏搅拌 | `AGUA`、`AGUE` 所关联脚本写入的 `AccessoryStir` 记录 | 933 | 4,128 | 10,265 |
| 锡膏领用 | `AGUE` 所关联领用过程写入的 `AccessoryGetUse` 记录 | 935 | 4,130 | 10,268 |
| SMT AOI 上传 | `AOIUploadData` 上传行。多种炉前、炉后过程共用，`AOIQ` 可查询 | 765,080 | 3,124,117 | 8,032,731 |
| SMT B 面扫描 | `DCBotMinScan` 创建记录，含多种来源 | 257,135 | 1,110,280 | 3,034,950 |
| SMT B 面工单核对 | `CKPCB` 关联过程写入 `PcbSideCheck`，这里按 `CheckTime` 计 | 463 | 1,851 | 5,163 |
| 不良登记 | `WorkflowDefect` 主记录。人工、不良分流等不同入口可能写入 | 13,107 | 52,204 | 137,697 |
| 老化柜维保 | `ACLWB` 查询的 `AgingCabinetLoadMaintLog` 创建记录 | 0 | 0 | 0 |

## 包装、抽检与成品出库

12 月 14 日补查同一统计窗口。 [汇总计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/shipping_counts.json) · [DIP 业务类型](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/shipping_dip_types.json)

| 业务环节 | 表和口径 | 7 天 | 30 天 | 90 天 |
| --- | --- | ---: | ---: | ---: |
| 成品装箱 | `ShipBox.CreateDate`，箱与生产批号的关联行 | 193,844 | 887,769 | 2,069,885 |
| 装栈 | `ShipPallet.CreateDate`，箱与栈板的关联行 | 4,755 | 19,353 | 45,274 |
| CKD 海外装箱 | `CKDPackingBox.CreateDate`，箱记录 | 0 | 794 | 3,605 |
| DIP 小车质量确认 | `DIPFGLotQCConfirm.CreateDate`，窗口内均为 `OK` | 1,543 | 6,179 | 16,855 |
| DIP 小车发货 | `DIPFGLotLog.CreateDate`，窗口内方向均为“发货” | 1,567 | 6,190 | 17,000 |
| 通用 OQA 抽检明细、预入库与入库数据链 | `OQACheckItem`、`PredictInStorage`、`DataChainInStorage`，各按 `CreateDate` | 0 | 0 | 0 |
| 交货确认与成品库存出库日期 | `DeliveryOrder.AffirmDate`、`WW_FGInventory.OutDate` | 0 | 0 | 0 |

CKD 箱记录最近一条为 11 月 27 日。通用路径的零记录与 DIP 小车发货的实绩并存，发货实绩需要沿具体产品和业务入口归属。 [源码业务关系](business-flow-map.md)

记录来自同一数据库，可并列观察业务活跃程度。不同环节可能重复记录同一批号，一行也可能含多块板或对应一瓶辅料。表内数据不提供各入口的独立点击数、工单产量或全厂唯一批次数。关联逻辑与读写证据见 [业务流程与追溯键](business-flow-map.md)。

## 近期观测

12 月 14 日 08:41 复查 12 月 11–13 日三个完整自然日，领料批次表共新增 1 行，来料点收 932 行，AOI 上传 268,715 行。领料批次的低记录量持续到了第二个观察窗口。 [12 月 14 日复查](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/refresh_20261214.json)

- **领料批次记录从 12 月 3 日起明显变少。** 12 月 2 日创建 1,581 行，12 月 3 日 9 行，12 月 4 日至 10 日合计 30 行。按 `StockOutDatetime` 复算，最近 7 天仍是 30 行、最近 30 天 13,827 行。说明下降同时出现在这张表的创建记录和出库时间口径，后续需结合实际出库入口、写入路径和排产判断原因。 [逐日与出库聚合](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/followup.json)
- **锡膏出冰箱、搅拌、领用均有持续记录。** 最近 30 天各约 4,100–4,200 行，三者按各环节写入日期计数。判断同一瓶是否完整走完三步需要按辅料条码及取消状态串联。 [锡膏动作源码](logic-reviewed/accessories-equipment.md)
- **备料计划与老化柜维保日志的观测为空。** `AccessoryIssue` 全表只有 1 行，创建于 2022-04-19，上传日期为空。老化柜维保表在这三个窗口均无记录。其他备料入口、查阅配置、老化点检或线下维保应分别核对。 [备料主档复核](../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/followup.json) · [对象和按钮逻辑](logic-reviewed/accessories-equipment.md)
