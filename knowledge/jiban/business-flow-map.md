# 基板 MES 业务流程与追溯键

依据 `jiban-mes-prod`（`OrBitXIZC`）2026-12-11 正式库配置与 SQL 快照。这里的连接表示配置明确绑定、SQL 实际写入后被另一功能按相同键读取，或过程之间明确调用。每条支线有自己的工单、规程、客户或仓库条件。现场一批产品依次经过哪些节点，需要核对这批产品实际绑定的流程和业务记录。本文仅做静态核对。 [快照清单](snapshot/manifest.json)

```mermaid
flowchart LR
    MO[工单与物料项] --> LOT[启动生产批号]
    WKF[工作流与作业规程] --> LOT
    LOT --> SMT[工位上料和过站]
    SMT --> PROD[产出与检验]
    PROD -->|有缺陷| REPAIR[不良、维修与返工]
    REPAIR -->|按处置路径| PROD
    PROD --> PACK[装箱和装栈]
    PACK --> QA[抽检结果和栈板确认]
    QA --> FG[成品入库]
    FG --> DO[交货单及出库]
    BUY[采购、来料与 IQC] --> RM[原材料库存]
    RM --> ISSUE[备料和发料]
    ISSUE --> SMT
```

上图表示已核对的功能关系。SQL 的显式调用、写入及下游按同一业务键读取是连接的主证据。插件发布和对象方法证实相应 SQL 在哪个入口可达。查询和专项文档用于辅助定位，单纯同名或共用单据号只能作为线索。DIP/PCBA 小车、CKD 海外包装、AV/TV 成品库存各有独立支线，下文列出区分它们的表和入口。

## 一、工单、规程、流程和实体批号

| 阶段 | 命令与业务逻辑 | 主证据 |
| --- | --- | --- |
| 销售订单与制造订单 | `SO` 管理销售订单。`MO` 制造订单、`MOSTD` 标准工单、`MSTD` 工单共享 `MO` 语义，具体按钮各异。`MO` 的 BOM 展开过程写 `MOItem`，物料项以 `MOId` 归属工单。订单号关联可见于 `MO.SOName = SO.SOName` 的查询，实际生产以 `MOId` 追踪。 | [SO 配置](snapshot/tables/SysPlugIn.jsonl#L34) [MO 配置](snapshot/tables/SysPlugIn.jsonl#L48) [MOSTD 配置](snapshot/tables/SysPlugIn.jsonl#L51) [BOM 展开](snapshot/sql/dbo/Txn_BOMExpandAppDoMethod.sql#L110) [订单工单联查](snapshot/sql/dbo/Txn_FirstToConfirmSoNameScan.sql#L217) |
| 作业规程与工作流 | `SPEC` 管理规程，`SPEG` 管理规程组。`WKF/WKFDI/WKFA/WKFT/MWKF` 按命令显示特定范围的版本。路由以 `WorkflowId` 定版本，`WorkflowStepId` 定节点，节点的 `SpecificationId` 是规程，`WorkflowPath.ToWorkflowStepId` 是目标。工单保存更新 `MO.WorkflowId`，已启动批号的部分换流场景有保护。 | [SPEC 元对象](snapshot/tables/SysMetadata.jsonl#L44) [SPEG 元对象](snapshot/tables/SysMetadata.jsonl#L49) [工作流管理](workflows.md) [工单工作流保存](snapshot/sql/dbo/MOSTDSaveData.sql#L117) [默认路线计算](snapshot/sql/dbo/TxnBase_WkfPathSelect.sql#L37) |
| 启动批号 | `MOSTD` 的标准/基板批号启动涉及 `MOItem_StartLot_DoMethod`、`Txn_LotStartInBaseplateDoMethod`。前者检查流程启用，调用 `TxnBase_LotStart` 并写 `MOItemLot`。后者按工作流起点及默认路线选择位置，写 `MOItemLot`、`Lot`、`DataChain`、`DataChainStart`。批号从这里可用 `LotId + MOId` 回查工单和启动历史。 | [标准启动](snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L246) [标准启动与批号关联](snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L330) [基板起点](snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L494) [基板批号与数据链写入](snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L621) |
| 正常和非标准过站 | `TxnBase_LotMove` 用当前批号和节点计算默认/条件路线，更新 `Lot` 当前和下一节点，记录 `DataChainMove` 并调用工作流事件；非标入口 `TxnBase_LotNonStdMove` 接收明确目标节点，也留 `DataChainMove`，并记录原因。`DSSS`、`POLA`、`FGIS` 等分别在各自分支调用共享过站。 | [过站选路](snapshot/sql/dbo/TxnBase_LotMove.sql#L101) [记录与事件](snapshot/sql/dbo/TxnBase_LotMove.sql#L297) [非标过站](snapshot/sql/dbo/TxnBase_LotNonStdMove.sql#L234) [条件路径配置取值](snapshot/sql/dbo/TxnBase_WkfPathSelect.sql#L52) |

`PCRT` 工艺路线也可关联产品、工作中心等配置，但主要落在 `ProcessRoute` 和 `ProcessRouteItem`。批号的运行时路径应以 `Lot.WorkflowId`、`WorkflowStep` 和 `WorkflowPath` 为准。仅凭同名品号或线名，无法将 `PCRT` 的某条工艺路线行直接等同于批号节点。 [PCRT 元对象](snapshot/tables/SysMetadata.jsonl#L849) [工艺路线主表](snapshot/sql/dbo/ProcessRouteSaveData.sql#L832) [工艺路线工序明细](snapshot/sql/dbo/ProcessRouteSaveData.sql#L1099)

## 二、采购、来料、备料到 SMT 产出

| 交接点 | 主链及共享业务键 | 证据 |
| --- | --- | --- |
| 采购订单到送货单 | `PO` 的 `PO_ConvertToDeliveryDoMethod` 从采购单及采购项生成 `VendorDelivery/VendorDeliveryItem`，送货项保留 `POId, POItemId`。`VDLY` 管理送货单、批号、收货确认和 IQC 流程动作，`INOD` 管理通知单与合单，合单用 `VendorDeliveryItemPOItem` 留各来源采购项。 | [PO 发布](snapshot/tables/SysPlugIn.jsonl#L44) [送货项保留来源](snapshot/sql/dbo/PO_ConvertToDeliveryDoMethod.sql#L212) [VDLY 发布](snapshot/tables/SysPlugIn.jsonl#L78) [合单引用](snapshot/sql/dbo/POMergeConvertDoMethod.sql#L185) |
| 来料点收到 IQC、库存 | `VEDO` 的二维码离线点收写 `VendorDeliveryItemLot`，更新 `POItem.ItemQtyReceived`。`VEDD` 的 WMS 点收读取 `VendorDeliveryRes`、其明细和送货批号；`PDA_DeliveryLotsnToWW` 按 `VendorDeliveryItemLot.LotSN = WW_RMInventory.LotSN` 联查，并在对应分支恢复库存状态。`VDLY` 的 IQC 动作以送货、采购项和物料写入/更新 `IQCCheckinLot`，`IQCDO` 提供抽检及 MRB 入口。收货确认过程也按 `VendorDeliveryResItemId → VendorDeliveryItemLot → VendorDeliveryItemId` 回查送货主档。 | [离线点收写入](snapshot/sql/dbo/PDA_DeliveryReceiveOffLine.sql#L336) [点收库存关系](snapshot/sql/dbo/PDA_DeliveryLotsnToWW.sql#L146) [送货到 IQC](snapshot/sql/dbo/DeliveryIQCResultDoMethod.sql#L254) [收货确认联查](snapshot/sql/dbo/DeliveryReceivedAffirmDoMethod.sql#L110) [IQC 入口](snapshot/tables/SysPlugIn.jsonl#L557) |
| 采购入库与上架 | `PESTD` 是采购入库单标准入口，处理 `ProductEntrySTD/ProductEntryItemSTD` 审核状态，另绑上传 SAP 的过程。`DEDR` 是点收上架清单，有查询 AGV 库位路径，而 `VEDD` 点收过程内另有按箱号/批号置 `WW_RMInventory.IsStorage` 的分支。上述操作可能共用来料数据，但 `PESTD` 单据和每次上架记录之间没有从这些代码确认统一一对一关系。 | [PESTD 入口](snapshot/tables/SysPlugIn.jsonl#L909) [采购入库单状态](snapshot/sql/dbo/ProductEntrySTDDoMethod.sql#L102) [DEDR 入口](snapshot/tables/SysPlugIn.jsonl#L1165) [上架动作](snapshot/sql/dbo/PDA_DeliveryReceiveWMS.sql#L1472) |
| 工单备料到发料 | `STLI` 由 `StockList_MO.StockListId + MOId` 取得工单及其 `MOItem`；`StockListToItemACDoMethod` 可生成 `MaterialIssuance` 和 `MaterialIssuanceMO`。`MLTSA` 扫描备料批次，维护 `StockListItemLot` 并更新 `WW_RMInventory`。`MTIS` 管理发料单，`MSAXX` A 类发料扫描按领料分支写 `MaterialIssuanceItem/ItemLot`、更新原料库存和备料批次。`StockListId, MaterialIssuanceId, MOId, LotSN` 用于对照这一段。 | [备料与工单关联](snapshot/sql/dbo/StockListToItemACDoMethod.sql#L173) [生成发料单](snapshot/sql/dbo/StockListToItemACDoMethod.sql#L604) [备料批次](snapshot/sql/dbo/PDA_MaterialToStockListLotA.sql#L3217) [A 类发料库存写入](snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L1561) [A 类发料批次](snapshot/sql/dbo/PDA_MaterialIssuanceScanA.sql#L1615) |
| SMT 料站和上线 | `SMT` 配置料站表 `SMTMount`/物料明细，`SMTP/SMTPU` 管理 SMT 上料。`PDA_SMTCheckMLotInput` 系列写 `LotOnSMT` 和 `MOLotOnRecord`，以 `MOId, WorkcenterId, MachineNumber, SLotNO, LotSN` 表示哪条线、机台和站位加载何料，明细另含 `LotProductId`、面别等。`SMTP` 的品质复核写 `SMTOnLineVerify`，`AOIQ` 可用 `MOId + WorkcenterId + LotProductId` 联查上线和复核。 | [料站配置](snapshot/tables/SysPlugIn.jsonl#L49) [上料入口](snapshot/tables/SysPlugIn.jsonl#L207) [上线记录](snapshot/sql/dbo/PDA_SMTCheckMLotInput2.sql#L1674) [材料追溯记录](snapshot/sql/dbo/PDA_SMTCheckMLotInput2.sql#L1728) [复核写入](snapshot/sql/dbo/PDA_SMTOnLineVerify.sql#L441) [复核查询连接](snapshot/sql/dbo/SMTCoverQueryDoMethod.sql#L70) |
| PCB、过站及用料追溯 | `SMTPC` 在 PCB 上料写 `PCBOnSMT`、`MOLotOnRecord`，更新原料库存。`DSSS` 炉后/AOI 路径在条件满足时回冲并过站，回冲重用 `MOId`、线别和 `LotOnSMT`，B 面可更新 `PCBOnSMT.BUsedQty`。要从某卷原料回追工单，可用 `ISQU` 从 `WW_RMInventory` 的料卷条码、拆分关系连接 `MOLotOnRecord` 和 `MO`。一个工单可以有多个产品批号，追到工单后仍需结合站位、时间和数据链确认板件范围。 | [PCB 上料写入](snapshot/sql/dbo/PDA_SMTPCBScanDoMethod.sql#L412) [回冲匹配](snapshot/sql/dbo/SMTBackflushDoMethodNew.sql#L354) [B 面用料](snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L892) [ISQU 方法配置](snapshot/tables/SysMetadataMethod.jsonl#L182) [追溯关联](snapshot/sql/dbo/MaterialAssIssueQuerydoMethod.sql#L141) [料卷拆分关系](snapshot/sql/dbo/MaterialAssIssueQuerydoMethod.sql#L173) |

辅料链按 `AccessoryIssueId` 切入 `ALFL → ASOS`，生成/更新领料单及批次，锡膏另走出冰箱、解冻、搅拌和上料。辅料与主物料共用部分库存键，实际领取和使用需读各动作自身记录。 [辅料专项](logic-reviewed/material.md) [锡膏专项](logic-reviewed/accessories-equipment.md)

## 三、检验、不良、维修与返工

| 场景 | 已核对的交接 | 证据 |
| --- | --- | --- |
| 首件与在线品质 | `DCFTC` 按工单读写 `FirstToConfirm` 的操作员、客户确认时间和状态。`SMTP` 的在线复核另落 `SMTOnLineVerify`。`DSSS` 的 A/AB 炉前、炉后 SQL 中，旧首件审批拦截段处于注释；存在首件数据不能据此推导该 AOI 动作有硬性审批门。 | [首件动作](snapshot/tables/MESTxnObjectMethod.jsonl#L1262) [确认状态](snapshot/sql/dbo/Txn_FirstToConfirmSoNameScan.sql#L87) [炉前炉后专项](logic-reviewed/smt-aoi.md) |
| 炉后不良与 AV 不良 | `DSSS` 的 NG 处理维护 `WorkflowDefect`、`WorkflowDefectItem`、`DCStoveStationScan`。`DCCJA` 的新 AV 不良采集另外写 `DCDefectScan`，按 `LotId, WorkflowDefectId` 追同一事件。其去维修分支优先使用批号的下一步，缺目标时从同工作流当前节点查维修规程路径，再按 `Repaire` 调非标准过站。 | [DSSS NG 写入](snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L365) [DCCJA 发布](snapshot/tables/SysPlugIn.jsonl#L610) [AV 不良记录](snapshot/sql/dbo/Txn_DCDefectScanSubmitAVNew.sql#L304) [去维修路由](snapshot/sql/dbo/Txn_DCDefectScanSubmitAVNew.sql#L430) |
| 维修处理 | `DCSS` 记 SMT 单板维修，`DCAV` 记 AV 整机维修。两类提交可写 `DCRepairRecord`，包含 `LotId` 和 `WorkflowDefectId`。`DCAV` 维修确认还以同一键检查 `DCRepairMaterialChange` 或维修记录，并按条件发非标移站。单一 `LotId` 可能对应多次缺陷，关联时保留 `WorkflowDefectId`。 | [SMT 维修写入](snapshot/sql/dbo/Txn_DCSMTLotRepairSubmit.sql#L246) [AV 维修写入](snapshot/sql/dbo/Txn_DCAVAssemblyRepairSubmit.sql#L305) [维修确认前置](snapshot/sql/dbo/Txn_DCAVAssemblyRepairAffirm.sql#L144) [维修返回动作](snapshot/sql/dbo/Txn_DCAVAssemblyRepairAffirm.sql#L221) |
| 在制品返工 | `WIPR` 的 `Txn_WIPRework` 校验目标 `WorkflowId` 和 `WorkflowStepId`。部分分支按产品在目标工单取 `MOItemId`，更新 `Lot.MOId` 与 `MOItemLot.MOId`，然后非标过站。历史工单可按 `LotId` 查移动前的数据链或原工单上下文，单凭 `Lot.MOId` 只能看到当前归属。`SDRK` 另有标准返工及工作流预览配置。 | [返工目标校验](snapshot/sql/dbo/Txn_WIPRework.sql#L90) [工单变更](snapshot/sql/dbo/Txn_WIPRework.sql#L178) [返工过站](snapshot/sql/dbo/Txn_WIPRework.sql#L265) [标准返工入口](snapshot/tables/SysPlugIn.jsonl#L380) |

## 四、装箱、装栈、入库和发货

### 成品箱栈和库存

1. `DCPA` 的成品包装可以按 `LotId` 记录采集项、`CollectSN` 和规程到 `DataChainAssembly`；`POLA` 的成品装箱另写 `ShipBox` 的 `BoxSN, LotId, LotSN` 并调用过站。`DCPF/DCPP` 由箱号查 `ShipBox`，维护 `ShipPallet` 的 `PalletSN → BoxSN`。从一个成品栈找产品可沿 `ShipPallet.BoxSN → ShipBox.BoxSN → ShipBox.LotId`，查询时核对 `IsCancel`，逐条保留实际箱批记录。 [包装采集](snapshot/sql/dbo/Txn_DCPackingScanAuto.sql#L500) [成品箱](snapshot/sql/dbo/Txn_DCPackOnLine.sql#L693) [装栈关联](snapshot/sql/dbo/Txn_DCPalletOffLine.sql#L326) [在箱产品](snapshot/sql/dbo/Txn_DCPalletOffLine.sql#L528)
2. `OQAO` 管理 OQA 送检单，`OQAC` 提供抽检、锁定及 OK/NG 判定。`OQACheckItem` 的产品 `LotSN` 经 `ShipBox` 回到栈板，`OQAOrderId` 回到质量单结果。`FGIS/FIRG` 的入库路径有 OQA 缺记录、未审核或 NG 拦截；TV 等条件分支改查按 `PalletSN` 关联的 `OQCOrderTVItem/OQCOrderTV`。`OQC/OQCC` 是另外的 OQC 操作入口，产品类别、质量单和通过规则须依实际分支判读。 [OQA 确认](snapshot/sql/dbo/Txn_OQACheckOKDoMethod.sql#L38) [FGIS 入库质量关](snapshot/sql/dbo/PDA_DCFGInStorage.sql#L208) [TV 栈板质量校验](snapshot/sql/dbo/PDA_DCFGInStorage.sql#L265) [OQC 确认示例](snapshot/sql/dbo/Txn_OQACheckAffirmOKDoMethod.sql#L35)
3. `FPIS/FPPG` 是 PC/PDA 成品预入库，保存 `PredictInStorage → PredictInStorageItemPalletSN → PredictInStorageItemLot`，以内部主键串主档与两级明细并保留 `PalletSN, LotId`。`APIGA` 选择未确认且未取消的栈板做 AV 确认，经过条件校验，写 `DataChainInStorage` 和 `WW_FGInventory` 并更新栈板确认状态。直接入库入口 `FGIS/FIRG` 也可写 `WW_FGInventory`。实际选择直接入库或预入库，需以当前订单配置和使用入口核实。 [预入库主档及栈板](snapshot/sql/dbo/Txn_DCPredictInStorage.sql#L276) [PDA 预入库](snapshot/sql/dbo/PDA_DCFinishedProductPredictInStorage.sql#L422) [AV 选栈过滤](snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L130) [成品库存写入](snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L334) [直接入库](snapshot/sql/dbo/PDA_DCFGInStorage.sql#L713)
4. `DLRS` 管理发货指令，`FGDS/FGDSA` 创建或扫描发货，`DOTV` 有 MES 交货单确认。`FGDSA` 以发货指令 `DeliveryRelease.VBELN` 找 `DeliveryReleaseId`，写 `DeliveryOrder` 和 `DeliveryOrderItem`。扫描以箱/栈板找 `ShipBox.LotId` 和可用的 `WW_FGInventory`，验证发货品号/交货项，写库存 `StorageStatus='2'`、交货明细关联和已发数量。`FGDS` 绑定独立的确认动作 `PDA_DCFGDeliveryConfirm`，按交货主档和明细处理确认。 [发货指令](snapshot/tables/SysPlugIn.jsonl#L476) [生成 AV 交货单](snapshot/sql/dbo/PDA_DCFGDeliveryCreateAV.sql#L83) [从箱到可用库存](snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L542) [出库写入](snapshot/sql/dbo/PDA_DCFGDeliveryScanAV.sql#L916) [发货确认](snapshot/sql/dbo/PDA_DCFGDeliveryConfirm.sql#L97)

### 有独立标识的出货支线

- **DIP/PCBA 小车。** `PCBIS` 可写 `DIPFGLot`，记录 `DIPFGLotSN, MOId, ProductId, SOName, StockType` 等。`FGQAC` 扫码把结果写入 `DIPFGLotQCConfirm`，`DIPDL` 以同一 `DIPFGLotSN` 查 OK 结果并对 `StockType='DIP'` 做品质拦截，发货分支写 `DIPFGLotLog`。一个特定工厂与料号条件的分支写 `PredictInStorage` 主档后提前返回，未见该分支同时写 AV 确认所需的栈板和批号明细，因此不能把它直接接成 `APIGA` 入库。 [PCBA 入库](snapshot/sql/dbo/PDA_DIPWarehousingOrDroid.sql#L430) [FGQAC 配置](snapshot/tables/MobileObjectMethod.jsonl#L379) [品质结果写入](snapshot/sql/dbo/PDA_DIPInStockQCConfirmResult.sql#L82) [出货质量关和预入库分支](snapshot/sql/dbo/PDA_DIPDeliverScan.sql#L147) [出货日志](snapshot/sql/dbo/PDA_DIPDeliverScan.sql#L199)
- **CKD 海外装箱。** `CKDF` 以巴西发料计划和料批做装箱，将 `CKDPacking.CKDBoxSN` 对应 `CKDPackingBox.BoxSN`，装栈时以 `KDPalletInfoId` 关联箱并维护 `ShipPallet`。该分支与通用装栈复用部分实体，是否能从箱一路查到通用 `WW_FGInventory` 仍取决于路线和后续入库动作。 [CKD 装箱](snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L487) [CKD 装栈](snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L100) [CKD 逐动作](logic-reviewed/material.md)

## 五、系统配置与定位入口

| 要回答的问题 | 入口与跟踪方式 |
| --- | --- |
| 哪个业务按钮会运行哪个过程 | 查 `PLUG` 的插件发布及 `META` 元对象；PC 静态/移动事务结合 `SysPlugIn.PluginParameter` 和各自方法表，标准/查询功能沿 `MetadataId → MetadataFieldGroupId → SQLDoMethod`；有脚本时读取 `ObjectScript` 的实际入口。`MENU` 通过插件值列表组织页面，`USRG` 通过用户组管理人员。菜单或插件出现本身不能证明某个账号有权限。 [插件发布配置](snapshot/tables/SysMetadata.jsonl#L7) [元对象配置](snapshot/tables/SysMetadata.jsonl#L3) [菜单插件选择](snapshot/tables/SysMetadataField.jsonl#L134) [用户组保存配置](snapshot/tables/SysMetadata.jsonl#L9) [插件渠道](plugin-channels.md) |
| 哪条线、哪个规程触发记录 | 空间和线别看 `WKCT` 工作中心及 `SUPT` 的工作中心选择。运行时过程可能按 `SysUser.WorkcenterId`、资源、批号或显式传入线别解析，应用实际逻辑优先。例如 `DSSS` 手工扫描读取系统用户工作中心，`Lot` 当前节点与运行规程由过站层更新。 [工作中心发布](snapshot/tables/SysPlugIn.jsonl#L25) [系统用户线别配置](snapshot/tables/SysMetadataField.jsonl#L3497) [事务线体](snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L401) |
| 从批号查事件和操作日志 | `CHAIN` 是数据链查询定义配置。生产过程经 `TxnBase_DataChainMainLine` 以 `LotId, MOId, MOItemId, WorkcenterId, SpecificationId, WorkflowStepId, TxnCode` 写 `DataChain`，具体动作看 `DataChainStart、DataChainMove、DataChainAssembly、DataChainInStorage` 等明细。以 `DataChainId` 找同一事件的细节，以 `LotId` 聚合同一实体的历史。 [查询定义配置](snapshot/tables/SysMetadata.jsonl#L68) [数据链主写入](snapshot/sql/dbo/TxnBase_DataChainMainLine.sql#L39) |
| SAP、QMS、WMS 实际同步到哪里 | `IFPT/IFSI` 各自提供接口项目、执行记录及详细设置。采购、辅料提交和发货存在按业务单据调用外部接口或回写状态的路径。按具体过程拿到业务键后再对接口记录。SQL 中出现调用不能证明外部系统已成功接收或入账。 [接口项目](snapshot/tables/SysMetadata.jsonl#L930) [接口执行记录](snapshot/tables/SysMetadata.jsonl#L931) [接口详细设置](snapshot/tables/SysMetadata.jsonl#L315) [辅料 SAP 调用示例](snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L238) |

## 六、跨业务追溯时优先保留的键

| 已知标识 | 核对顺序 | 容易混淆的地方 |
| --- | --- | --- |
| 工单号 `MOName` | 解析 `MOId`，再找 `MOItemId`、`MOItemLot.LotId` 和当前 `Lot.WorkflowId` | 过程可能补零或比较工单号尾段。发生换工单时保留 `LotId` 和历史事件的 `MOId`。 |
| 生产条码 `LotSN` | `LotId → DataChain / WorkflowDefect / ShipBox / WW_FGInventory` | 物料料卷也用 `LotSN`。原料从 `WW_RMInventory` 进入 `MOLotOnRecord`，成品从 `Lot` 或实际箱栈查。 |
| 缺陷或维修 | `LotId + WorkflowDefectId`，连缺陷项并找 `DCRepairRecord`、换料和后续移站 | 同批号多次维修或撤销可产生不同事件，另查 `IsExe` 和 `IsCancel`。 |
| 箱、栈板或小车 | 成品用 `BoxSN → ShipBox`、`PalletSN → ShipPallet`，DIP 小车用 `DIPFGLotSN` | 活动绑定须看取消状态，DIP 小车与 AV/TV 栈板标识不可凭字符串合并。 |
| 采购送货号或成品交货号 | 采购沿 `POItemId / VendorDeliveryItemId / VendorDeliveryResItemId`，成品沿 `DeliveryReleaseId / DeliveryOrderId / DeliveryOrderItemId` | 送货和交货来自不同业务实体，源系统单号、MES 单号和内部主键需保留原始字段。 |

尚未连到运行证据的部分包括每条线当班采用的有效流程版本、某批次实际经过的全部可选分支、设备/外部插件的本地行为、接口实际回执，以及部分 IQC 或预入库流程在客户/工厂之间如何切换。以上各处均保留正式配置和存储过程入口，可按 `MOId、LotId、WorkflowStepId、BoxSN、PalletSN` 等从实际业务记录交叉核验。
