# 仓储、包装、质量闸口与 SAP 故障首查

依据 `jiban-mes-prod`（`OrBitXIZC`）2026-12-11 配置和 SQL 快照。优先级按现场影响判定。采购查询异常也可能造成停线，单次被库存状态拦截则可能是正常控制。以下步骤用于只读定位，取证时保留实际命令、渠道、按钮、操作时间、完整返回提示和单据主键。先找到最后一个已写入节点，再判断下一步卡在配置、业务条件、数据交接还是外部回执。 [采集清单](../snapshot/manifest.json) · [跨功能追溯键](../business-flow-map.md)

| 优先级 | 判定依据 | 首要证据 |
| --- | --- | --- |
| 紧急 | 产线批量断料、车辆待发且多单受阻、抽检结果与放行冲突，或同单可能重复出入库和过账 | 记录影响的工厂、线体、单据数和首个失败时间，核对库存状态、检验结果、业务表写入和接口凭证 |
| 高 | 单据、托盘或批次无法走下一步，影响当天完成，已有上下游记录需要判定 | 以单据行、箱、板、车或 `LotId` 对同一动作的前置条件及目标表 |
| 一般 | 单用户、单按钮、单列表的显示、回填或权限异常，且同批业务可由其他正常入口办理 | 同用户同端记录实际参数、下拉值、权限及空结果条件，确认是否需要升级 |

## 采购、点收、检验和库存

### PO 转送货单被拒，或送货单重复

通常按高优先级处理。先用 `POName → POId`，确认 `PO` 上点击的转换按钮。`PO_ConvertToDeliveryDoMethod` 先做按钮权限，再检查 `M` 开头的采购单须走小米客供料入口、`484` 前缀须走交货单。随后用 `VendorDeliveryItem.POId` 判断该采购是否已留下送货项，再追 `POItemId → VendorDeliveryItemId → VendorDeliveryId`。若送货项已存在，先核对对应单据、数量和来源行再决定是否需要重试。合单场景同时核对 `VendorDeliveryItemPOItem` 的采购项映射。 [权限和专用入口](../snapshot/sql/dbo/PO_ConvertToDeliveryDoMethod.sql#L34) · [重复拦截](../snapshot/sql/dbo/PO_ConvertToDeliveryDoMethod.sql#L89) · [送货项写入](../snapshot/sql/dbo/PO_ConvertToDeliveryDoMethod.sql#L212) · [合单来源](../snapshot/sql/dbo/POMergeConvertDoMethod.sql#L185)

### VEDO 扫码失败，或 VEDD 点收后仍无库存可用

1. `VEDO` 的离线入口首查采购单选择及二维码原文的格式，过程要求 8 个 `|`，随后分解供应商、品号、外箱、数量和日期。再对采购项以及该 `BoxSN/LotSN` 是否已经写进 `VendorDeliveryItemLot`，并核对 `POItem.ItemQtyReceived`，区分解析失败与已点收重扫。 [格式与字段校验](../snapshot/sql/dbo/PDA_DeliveryReceiveOffLine.sql#L98) · [批号落库](../snapshot/sql/dbo/PDA_DeliveryReceiveOffLine.sql#L336)
2. `VEDD` 先从实扫 `LotSN/BoxSN` 查送货批次与 `VendorDeliveryResItemId`，带上 `VendorDeliveryResId` 和 `VendorDeliveryItemId` 核对数据是否属于当前点收单。勾选上架时首查 `Cell` 的条码、库位类型与状态，核对该库位是否存有别的品号。再查同一库存 `WW_RMInventory` 的 `CellId/WorkcenterId/IsStorage`。WMS 有按缓存处理批次及后续按批号/外箱置上架的多个分支，实际扫描阶段决定应看到的字段。 [库位拒绝分支](../snapshot/sql/dbo/PDA_DeliveryReceiveWMS.sql#L228) · [扫码与点收项](../snapshot/sql/dbo/PDA_DeliveryReceiveWMS.sql#L339) · [库存写库位](../snapshot/sql/dbo/PDA_DeliveryReceiveWMS.sql#L1370) · [按箱或批号上架](../snapshot/sql/dbo/PDA_DeliveryReceiveWMS.sql#L1472)
3. 若表现是报检或检验状态卡住，沿 `VDLY` 找上述送货项，以 `VendorDeliveryItemStatus`、点收项状态及 `IQCCheckinLot` 记录判断停在哪一步。单行收货确认只允许 `00/05/0/10`，已完成 IQC 的记录也有保护。`IQCDO` 按 `VendorDeliveryResId` 及品号查检验批。若有退货或入库记录，先核对撤销动作的限制。 [送货状态校验](../snapshot/sql/dbo/DeliveryReceivedAffirmDoMethod.sql#L214) · [撤销保护](../snapshot/sql/dbo/DeliveryReceivedAffirmDoMethod.sql#L130) · [IQC 检验批追溯](../snapshot/sql/dbo/IQCCheckinLotIQCTreeView.sql#L33)

### STLI 生成不完整，MLTSA 或 MSAXX 发料受阻

1. 先用 `StockListId → StockList_MO.MOId → MOItemId/料站表` 对照备料范围。`STLI` 生成动作通常要求备料单待审核 `10`，正文有特定用户例外。再查是否漏了工单、未释放工单或缺 A/B 面设置。返回消息会同时列出成功数及失败工单，成功部分可按 `MaterialIssuance`、`MaterialIssuanceMO` 对账。 [生成入口与状态](../snapshot/sql/dbo/StockListToItemACDoMethod.sql#L75) · [工单校验](../snapshot/sql/dbo/StockListToItemACDoMethod.sql#L241) · [生成结果](../snapshot/sql/dbo/StockListToItemACDoMethod.sql#L1102)
2. `MLTSA` 扫描先查 `StockListStates` 是否为 `20/30`，工号、实扫物料码及备料明细是否齐。`MSAXX` 则用 `MaterialIssuanceNO → MaterialIssuanceID`，检查发料单状态 `20/30/50/51` 及 A 类分支，再按报错核对操作员工号、发料明细和 A 料站表。审批和扫描使用的是不同单据与状态字段。 [备料扫描门槛](../snapshot/sql/dbo/PDA_MaterialToStockListLotA.sql#L523) · [发料单状态与类别](../snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L330) · [料站检查](../snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L729)
3. 提示已发、库存不足或扫描中断时用 `LotSN + ProductId` 对照 `WW_RMInventory`（库存量、库位、`IsStorage`、`IsIssueToPickingList`）、`StockListItemLot.IsMaterials` 及 `MaterialIssuanceItemLot`（`IsBack/IsCancel`、所连发料行）。A 类这条路径先更新库存，再写发料批次。若看到已发库存而缺对应批次，补查方法锁与近期扫描记录，保留工单、单号、批号和时间作为升级证据。 [库存可用量条件](../snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L967) · [重复批号拦截](../snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L1230) · [先库存后发料明细](../snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L1561)

### ASOS 扫描提示无需发新料，或辅料计划看不到

用 `AccessoryIssueId` 查 `ALFL` 备料计划与客户、料号及工单。计划下拉筛 `UploadStatus <> '50'`。从 `MOItem.ItemQtyRequired/ItemQtyIssued` 与客户、料号对应的 `WW_AccessoryDeposit` 判剩余量，再查 `FL` 的 `PickingList` 和标有“寄存仓分配”的 `PickingListItemLot`。寄存能覆盖需求时，程序先写明细和扣寄存再返回 `-1`，这个提示下先对账。若只在 `FixDeposit` 或出库明细失败，优先检查客户端参数，前者配置只提供计划 ID 和场地，后者的绑定未显式列出 SQL 在派发前要求的 `AccessoryIssueID`。 [下拉条件](../snapshot/sql/dbo/AccessoryIssueName_ViewList.sql#L19) · [寄存写入](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L646) · [写完后的提前返回](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L763) · [按钮传参](../snapshot/tables/MobileObjectMethod.jsonl#L720)

## 成品包装、质量闸口与出货

### POLA 装箱、DCPF/DCPP 装栈时提示重复或数量不符

先按实扫码区分产品 `LotSN`、`BoxSN`、`PalletSN`。`POLA` 从 `LotSN → LotId` 核对订单、批号状态、规程与采集字段，核对箱号是否属于当前订单和 `ShipBox` 中该 `LotId` 的有效记录，再比较标准箱数和已扫描数。装栈从 `ShipBox` 对实装品号和箱号，再看 `ShipPallet.PalletSN + BoxSN`，两个表均核对 `IsCancel`。栈板品号不符、已用栈板或箱数未到标准是独立失败分支。若现有箱、栈已写入，按时间追后续质量单而非仅看界面临时计数。 [装箱门槛](../snapshot/sql/dbo/Txn_DCPackOnLine.sql#L217) · [批号和订单检查](../snapshot/sql/dbo/Txn_DCPackOnLine.sql#L734) · [装箱关系写入](../snapshot/sql/dbo/Txn_DCPackOnLine.sql#L693) · [装栈校验](../snapshot/sql/dbo/Txn_DCPalletOffLine.sql#L213)

### FGIS/FIRG 或 APIGA 报“未抽检、不合格、未判定”

1. 对 `FGIS/FIRG` 先记 `SNType`、仓库和实际工作中心。AV 分支以 `WKC10000005O` 及开启的 `AV 总装 OQA是否管控` 生效，TV 分支以 `WKC10000005S` 及 `TV 总装 OQC是否管控` 生效。`APIGA` 则以 `AV 成品仓` 和同一 AV 开关作为门槛。由实际分支决定去查 OQA 还是 TV OQC。 [直接入库 AV 条件](../snapshot/sql/dbo/PDA_DCFGInStorage.sql#L213) · [直接入库 TV 条件](../snapshot/sql/dbo/PDA_DCFGInStorage.sql#L263) · [预入库确认的 AV 条件](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L219)
2. AV 用有效 `PalletSN → ShipPallet.BoxSN → ShipBox.LotSN → OQACheckItem.OQAOrderId → OQAOrder`。分别确认抽检明细存在、取消条件和 `AffirmResult`。SQL 将 `0` 判未判定、`2` 判不合格。TV 先按 `PalletSN` 查 `OQCOrderTVItem`，再联 `OQCOrderTVId` 查结果。若界面已有 OK 仍挡，保留对应当前箱栈的检验主键和实际判定行，检查是否存在另外一张有效 NG/未判定单命中 `EXISTS`。放行冲突或跨多个箱栈时升为紧急。 [AV 检验链](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L219) · [TV 检验链](../snapshot/sql/dbo/PDA_DCFGInStorage.sql#L265) · [OQA 判定](../snapshot/sql/dbo/Txn_OQACheckOKDoMethod.sql#L38)

### APIGA 已选栈板却无法确认，或状态与库存不一致

用 `PredictInStorageId` 对选中的 `PredictInStorageItemPalletSNId` 和有效批号。候选板须 `IsSelect=1`、`AffirmResult=0`、`IsCancel=0`，母单也须有效。`APIGA` 单列表按工厂 `1010` 和 `Site_User` 筛可见范围。候选正常后按原提示查工号、仓库 `Workcenter.IsCellManage`、有效库位、`Cell_Product` 与 `SysCheckSpecification`；提示已锁定时，以 `SystemMethodLock.MethodName` 等于按钮名、`FlagName` 等于该单 `OrderName` 查证。若入库部分完成，用 `LotId` 核对 `WW_FGInventory` 的当前有效行、`DataChainInStorage`、`Lot` 过站及栈板确认时间。该过程先写库存与数据链再确认栈板，调用移站时没有捕获整数返回码。 [可见范围](../snapshot/sql/dbo/PredictInStorageAVTreeView.sql#L59) · [待确认集合](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L98) · [方法锁](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L258) · [库存和过站](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L309) · [确认及释放锁](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L401)

### DIPDL 小车发货受阻，或发货记录缺行

首查实扫 `DIPFGLotSN → DIPFGLotId`。`SyncStatus=7` 表示该入口要求先确认预入库，发货要求 `9`，并核对 `LotQty` 与单车数量，目标 `AV` 时要求 `LGORT=2001`。对 `StockType='DIP'`，按同一车号搜 `DIPFGLotQCConfirm`，过程先筛 `ConfirmResult='OK'` 再取最新一条 OK，比较最近一次完整检验记录可识别历史 OK 与后续结果的差异。`FGQAC` 写该确认。正常发货改 `SyncStatus=0` 再写 `DIPFGLotLog.Direction='发货'`；工厂 `1050` 且品号前缀 `539` 的分支写预入库主档、状态 `2` 后提前返回，按此分支查目标。 [状态与数量](../snapshot/sql/dbo/PDA_DIPDeliverScan.sql#L82) · [质检前置](../snapshot/sql/dbo/PDA_DIPDeliverScan.sql#L147) · [FGQAC 写入](../snapshot/sql/dbo/PDA_DIPInStockQCConfirmResult.sql#L82) · [专用预入库与普通发货](../snapshot/sql/dbo/PDA_DIPDeliverScan.sql#L160)

### CKDF 装箱无批号、叉车装栈不符，或解绑后关系不齐

1. 用 `BrazilMatIssueId + CKDBoxSN` 核对有效 `CKDPackingBox`。扫 `B` 外箱或 `R/S` 批号时查 `WW_RMInventory` 和相应在途、跨库同步来源，按料号与 `ProductionDateCode` 审查效期条件。随后对照 `PickingListName`、领料批号、`BrazilMatIssueSplitLot` 与 `CKDPacking` 是否已有绑定。过程可能先调用巴西出库，再发现重复装箱或计划归属错误。故看到有发料但未装箱时沿两条写入路径分别查。 [候选来源](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L169) · [效期关](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L238) · [出库调用与后续校验](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L310)
2. 装栈以 `PalletSN → KDPalletInfoId`，核对有效、订单 ID 前缀 `BMI` 的栈板容量、实际已绑箱和界面 `Qty/ScanQty`。持久关系从 `CKDPackingBox.KDPalletInfoId` 与 `ShipPallet` 一起确认。解绑先确认按钮分支的 `IsUnBindPallet/IsUnBindMatIssue`，分别看 `ShipPallet.IsCancel` 与箱号 `_bak`、`CKDPackingHis`、当前包装及领料批次已用量。按发料计划解绑会先处理箱栈关联，再校验可解绑批次。卸载范围超出单箱或出现部分更新时提高优先级。 [容量与装栈写入](../snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L60) · [解绑栈板](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L81) · [按计划解绑](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L226) · [解绑历史](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L384)

### FGDSA 发货缺库存、超量，或 FGDS 确认提示已办

用发货指令 `VBELN → DeliveryReleaseId`，核对 `DeliveryOrderId/DeliveryOrderItemId` 与发货指令行，记录发货仓和扫描类别。箱/栈路径按有效 `ShipPallet → ShipBox.LotId` 找 `WW_FGInventory`，出库候选要求 `StorageStatus='1'`、`IsCancel=0`，并核对料号、扫码数量、交货行要求与已发量。怀疑已扫或超量时先查同 `LotId` 状态 `2` 和其 `DeliveryOrderItemId`。`FGDS` 确认先核实本交货单所属指令，状态 `20` 时拒绝重复确认。界面提示与实际出库不一致时保留 `LotId`、交货行及状态变化证据。 [发货指令与必填项](../snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L128) · [可用库存](../snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L542) · [数量上限](../snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L653) · [扣库写交货行](../snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L916) · [确认边界](../snapshot/sql/dbo/PDA_DCFGDeliveryConfirm.sql#L97)

## SAP 接口与重复过账风险

| 症状和命令 | 首查顺序与分流 |
| --- | --- |
| `PESTD` 采购入库审核或回传失败 | 用 `ProductEntrySTDId` 核对主档与 `ProductEntryItemSTD`。审核动作只接受 `10`。手动回传接受 `40/41/51`，以实际 `ProductEntryName` 和 `ProductEntryType` 调 `MES_UpSAP_POEntery`。接着按接口名、业务单号和时间取回执，再对 `ProveNumber`、`VendorDeliveryRes.SapReceivedqty/Status` 和 `IQCCheckinLot.IsSAP/SapMesg`。出现 SAP 已回执、MES 未同步或采购项数量不一致时，先确认 SAP 凭证和原单明细，再确定补偿对象。 [审核校验](../snapshot/sql/dbo/ProductEntrySTDDoMethod.sql#L86) · [回传资格与入参](../snapshot/sql/dbo/UploadPOEnterySAPInterfaceDoMethod.sql#L43) · [回写](../snapshot/sql/dbo/UploadPOEnterySAPInterfaceDoMethod.sql#L85) |
| `ALFL` 领料提交 SAP 后报失败、单据卡状态 `20` | 找 `PickingListId`、`PickingListStates`、审批时间及 `PickingListItem.PickinglistStatus/SapIssuedQty/SapMessage`。先判断操作账号 `SAPUser`、状态和明细条件，再按 `PickingSubmit`、单据 ID 与时间找 `InterfaceExecLog` 及外部回执。此分支要求调用返回 `0` 且重读 MES 单状态为 `50` 才提示成功。已发、库存变化和 SAP 入账各自核实，出现重复过账迹象按紧急处理。 [账号和状态](../snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L42) · [提交、重读与成功条件](../snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L231) · [接口日志](../snapshot/sql/dbo/Proc_CallWebServiceSAPMD.sql#L90) |
| `ALFL` 库存同步提示失败，外部系统却有访问日志 | 按 `PickingListId` 确认取到的 `LGORT`，在接口日志查 `GetSapMaterialStock` 的实际执行。`SyncSapMaterialStockDoMethod` 没把 `EXEC` 的返回值赋给初值 `99` 的 `serviceStat`，因此当前 SQL 即使完成接口调用也会落入失败分支。把客户端错误与接口结果并列交给维护方。 [动作路径](../snapshot/sql/dbo/SyncSapMaterialStockDoMethod.sql#L55) · [接口日志](../snapshot/sql/dbo/Proc_CallWebServiceItemStock2.sql#L42) |
| 多单同时发不出去，`IFPT/IFSI` 看到项目或配置异常 | 按过程里的准确接口名、业务单号、时间窗找执行结果，查项目当前是否激活，以及是配置分派失败还是业务回执失败。`Interface_CommonToExe` 对接口不存在和未激活分别提前返回，异常处理写 `InterfaceExecLog`。辅料的 `Proc_CallWebServiceSAPMD` 用 `ItemName` 记录 `PickingSubmit`，`RunId` 可为空，需再用时间和外部单号确认对应调用。 [IFPT 发布](../snapshot/tables/SysPlugIn.jsonl#L883) · [IFSI 发布](../snapshot/tables/SysPlugIn.jsonl#L226) · [通用接口分派](../snapshot/sql/dbo/Interface_CommonToExe.sql#L151) · [接口异常落库](../snapshot/sql/dbo/Interface_CommonToExe.sql#L245) |

## 批量告警的实际证据

已有聚合观测显示 12 月 11–13 日 `PickingListItemLot` 仅新增 1 行，同期来料点收 932 行。若现场报告发料下降，首查实际使用的命令、工单与 `StockListItemLot/MaterialIssuanceItemLot`，再比对 `PickingListItemLot` 属于哪一支。包装和出货也需先区分 `ShipBox/ShipPallet`、DIP 小车以及 CKD。通用 OQA、预入库或出库表在选定窗口内没有记录，而 DIP 小车发货持续有记录，需按实际入口和业务键判读。 [业务记录与窗口口径](../business-activity.md) · [12 月 14 日复查](../../../tasks/jiban-mes-prod/ops/business-flow-audit/activity/refresh_20261214.json)
