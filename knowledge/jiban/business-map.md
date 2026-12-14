# 基板业务地图

本页用仓库 `library/jiban/` 的标准对象分类导航，并以 `jiban-mes-prod` 的 `OrBitXIZC` 正式库快照复核以下六条业务链。快照于 2026-12-11 10:26–10:27（北京时间）分批只读采集。下文链接到正式库按钮配置、内嵌脚本及 SQL 定义，保留部分模块的仓库配置链接用于查看对象树。表级关系来自源码读写或查询关联，实际数据库约束应查目录。 [正式快照清单](snapshot/manifest.json)

## 业务域入口

标准元对象快照记录 473 个元对象及 505 个关联命令。以下数量按该文件的 `domainLabel` 汇总，同一实体可以关联多个命令。例如 `APIG` 和 `APIGA` 关联同一组预入库对象，功能入口仍按命令单独定位。查询、静态事务、移动事务和工作流要继续查各自功能配置。 [标准元对象快照](../../library/jiban/standard-metadata.json)

| 业务域 | 标准元对象数 | 代表入口 |
| --- | ---: | --- |
| 仓储与物流 | 93 | `CELL` 库位、`AGVS` AGV轨道、`ALFL` 辅料备料、`APIGA` AV入库确认、`MTIS` 发料单 |
| 生产与计划 | 90 | `MOSTD` 标准工单、`MOLK` 工单关联、`PCRT` 工艺路线、`SMT` 料站表、`BURN` 老化管理 |
| 设备与治具 | 51 | `ACPL` 设备验收、`ASRT` 设备资产登记卡、`ASTH` 设备类别、`EQMT` 设备档案 |
| 质量与检验 | 50 | `DECO` 缺陷代码、`AQLD` AQL明细、`ABRE` 异常问题登记、`DCRC` DIP维修不良预警配置 |
| 物料与产品 | 47 | `MATE` 物料、`PDRD` 产品根表、`PROD` 产品、`CTM` 客户物料对照、`SNRU` SN规则 |
| 系统与平台 | 30 | `APPL` 应用系统、`CHAIN` 数据链配置、`IFPT` 接口项目、`META` 系统元对象、`PLUG` 插件 |
| 组织与基础数据 | 12 | `FACT` 工厂、`SITE` 场地、`DIVI` 部门、`SHIF` 班次、`WKCT` 线别 |
| 往来与购销 | 7 | `CUST` 客户、`CUPO` 客户采购单、`VENDC` 客户供应商管理 |
| 其他 | 93 | `ALOB` 警告事件、`KBST` 看板对象、`LWQX` 炉温曲线管理、`SOP` 作业指导书 |

## 源码核对的业务链

### 辅料备料、扫描出库和提交 SAP

1. `ALFL` 配置包含计划主表 `AccessoryIssue`、工单明细 `AccessoryIssueItem` 和批次明细 `AccessoryIssueItemLot`，并显示领料单及其明细和批次。`AccessoryIssueSaveData` 新建或更新计划。批次保存过程维护 `PickingListId` 等关联字段。 [ALFL 配置](../../library/jiban/ALFL/object.json) [计划保存](snapshot/sql/dbo/AccessoryIssueSaveData.sql#L97) [批次保存](snapshot/sql/dbo/AccessoryIssueItemLotSaveData.sql#L93)
2. `ASOS` 用 `AccessoryIssueName_ViewList` 从 `AccessoryIssue` 选出 `UploadStatus <> '50'` 的计划。扫描出库、出库明细和 `FixDeposit` 三个动作绑定同一个过程 `PDA_AccessoryOutStoragebyMo2`。按传入动作和业务分支，该过程生成或更新 `PickingList`、`PickingListItem`、`PickingListItemLot`，并更新 `MOItem`、`WW_RMInventory` 或 `WW_AccessoryDeposit`。 [ASOS 方法配置](snapshot/tables/MobileObjectMethod.jsonl#L720) [发料计划值列表](snapshot/sql/dbo/AccessoryIssueName_ViewList.sql#L19) [扫描出库](snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L562)
3. `ALFL` 的 `SAPFuLiangTiJiaODoMethod` 提交动作读取领料明细、处理领料单状态，并调用 `Proc_CallWebServiceSAPMD`。快照记录了 MES 侧调用，SAP 侧的入账结果需查实际接口记录。 [提交按钮](snapshot/tables/SysMetadataMethod.jsonl#L1432) [提交过程](snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L42) [接口调用](snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L238)

### 锡膏出冰箱、搅拌和明细查询

`AccessoryOutRefrigerator` 对象脚本调用 `Txn_AccessoryOutRefrigeratorDoMethod` 写出冰箱记录。`AGUA` 锡膏搅拌的员工扫描绑定 `Txn_ScanOperatorStirScanOperator`，由 `PersonInfo` 返回员工号和姓名。辅料扫描按钮 `MyButton` 由内嵌 C# 调用 `Txn_AccessoryStirDoMethod`，过程检查出冰箱状态、至少四小时解冻、料号配置的解冻时长、最长 48 小时限制、产线空瓶与重复搅拌，成功后写 `AccessoryStir`。`AYCD` 辅料管控明细的 `QueryAccessoryStir` 调用 `Query_AccessoryStirDoMethod`，从该表读取搅拌记录。 [出冰箱脚本](scripts-export/MESTxnObject/145-ObjectScript.cs#L321) [出冰箱写入](snapshot/sql/dbo/Txn_AccessoryOutRefrigeratorDoMethod.sql#L94) [员工扫描配置](snapshot/tables/MESTxnObjectMethod.jsonl#L1009) [搅拌脚本](scripts-export/MESTxnObject/338-ObjectScript.cs#L322) [搅拌校验](snapshot/sql/dbo/Txn_AccessoryStirDoMethod.sql#L71) [搅拌写入](snapshot/sql/dbo/Txn_AccessoryStirDoMethod.sql#L179) [查询配置](snapshot/tables/SysMetadataMethod.jsonl#L1016) [搅拌明细 SQL](snapshot/sql/dbo/Query_AccessoryStirDoMethod.sql#L39)

### SMT 炉前、炉后和 AOI 不良分流

1. `DSSS` 的炉后目检 `StoveStationScan` 绑定 `Txn_DCStoveStationScan`。该过程读取批号、工单和规程，成功分支可记录回冲和 `DCStoveStationScan`、维护数据链，并在条件满足时移站。炉前自动检查分别绑定 `Txn_AOIAutoScan_before` 和 `Txn_AOIAutoScanBSide_before`，炉后自动检查分别绑定无 `_before` 后缀的两个过程。两页内嵌 C# 都读取 AOI 文件并处理 OK/NG。 [炉后目检 SQL](snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L798) [炉前方法配置](snapshot/tables/MESTxnObjectMethod.jsonl#L1447) [炉前脚本](scripts-export/MESTxnObject/459-ObjectScript.cs#L132) [炉后脚本](scripts-export/MESTxnObject/255-ObjectScript.cs#L127)
2. 自动扫描可走不同写入路径。`Txn_AOIAutoScan` 的分支涉及回冲、数据链、批号移站，并写 `AOIUploadData`。`Txn_AOIAutoScanBSide` 的分支写 `DCBotMinScan`，并可更新 `PCBOnSMT` 和 `MOItemLot`。`AOIQ` 的 `AOIUploadQueryDoMethod` 读取 `AOIUploadData`，按线别、工单和日期筛选。 [炉后自动检查 SQL](snapshot/sql/dbo/Txn_AOIAutoScan.sql#L1046) [炉后 B 面自动检查 SQL](snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L739) [AOI 查询配置](snapshot/tables/SysMetadataMethod.jsonl#L643) [AOI 数据查询 SQL](snapshot/sql/dbo/AOIUploadQueryDoMethod.sql#L54)
3. 自动检查的 `BtnIsNG` 调用 `Txn_AOIDefectAutoSubmit`，解析并映射不良明细，分支写 `WorkflowDefect`、`WorkflowDefectItem` 与 `DCStoveStationScan`。人工炉后不良采集有独立的查看、扫描和提交动作，其中提交绑定 `Txn_DCStoveStationDefectSubmit`，可维护数据链及写不良记录。 [自动不良方法配置](snapshot/tables/MESTxnObjectMethod.jsonl#L756) [自动不良提交](snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L325) [人工不良方法配置](snapshot/tables/MESTxnObjectMethod.jsonl#L151) [人工不良提交](snapshot/sql/dbo/Txn_DCStoveStationDefectSubmit.sql#L229)
4. `DSSS` 的 `SMTPrdRemarkSnPrint` 通过 `PDA_SMTProductRemarkSn_DoMethod` 维护 `SmtProductionMark`。移动端 `CKPCB` 把工单、车号和板条码交给 `PDA_PcbSideCheck`。过程从 `SmtProductionMark` 查找状态为“待A面”的工单与车号组合，检查重复核验并向 `PcbSideCheck` 写入结果。快照中通过 `DCBotMinScan` 核验板条码是否属于该工单的代码处于注释状态。 [标识卡 SQL](snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L281) [CKPCB 方法配置](snapshot/tables/MobileObjectMethod.jsonl#L922) [核验 SQL](snapshot/sql/dbo/PDA_PcbSideCheck.sql#L63)

### CKD 海外装箱、装栈与撤回

1. `CKDF` 的 `CKDPacking(Forein)` 调用 `PDA_CKDPacking_Forein`，入参包括领料单、箱号、扫描码和巴西发料计划 ID。过程按分支联动巴西物料出库，更新 `CKDPackingBox` 的箱内数量并写入 `CKDPacking` 明细。 [CKDF 方法配置](snapshot/tables/MobileObjectMethod.jsonl#L364) [装箱 SQL](snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L322)
2. `CKD Pallet Scan(Forein)` 通过 `PDA_KDPalletScanForien` 把合格的未绑定箱关联到 `KDPalletInfo`，并维护 `ShipPallet`。`CKD RelieveBox` 调用 `PDA_BoxRelieveScan` 处理解绑，其中拆栈分支同时更新箱与栈板记录。`CKDLotsnMerge` 则调用 `PDA_CKDPacking_Merge` 修改拆分批次的数量和取消状态。 [装栈 SQL](snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L100) [解绑 SQL](snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L81) [合并 SQL](snapshot/sql/dbo/PDA_CKDPacking_Merge.sql#L94)

### AV 预入库、栈板选择与库存确认

`APIGA` 展示 `PredictInStorage`、`PredictInStorageItemPalletSN` 和 `PredictInStorageItemLot` 三层对象。栈板选择过程校验权限和选择状态后写 `IsSelect`。确认过程只处理所选且未确认、未取消的栈板及有效批号，并按条件检查人员、仓库、库位、批号规程和品质记录。执行路径写 `DataChainInStorage`、`WW_FGInventory`，调用 `TxnBase_LotMove`，最后更新栈板确认结果。选择撤销入口是 `Txn_RevocationPredictInStorageSelectPallSNDoMethod`，按传入按钮走相应分支。 [APIGA 对象树](../../library/jiban/APIGA/object.json#L680) [正式按钮配置](snapshot/tables/SysMetadataMethod.jsonl#L359) [栈板选择](snapshot/sql/dbo/Txn_PredictInStorageSelectPallSNDoMethod.sql#L33) [确认过滤](snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L130) [库存写入](snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L309) [撤销 SQL](snapshot/sql/dbo/Txn_RevocationPredictInStorageSelectPallSNDoMethod.sql#L37)

### 资产、老化柜负载与维保查询

1. `ASTH` 的资产明细保存过程在设备类别为“老化柜”时调用 `AgingCabinetLoad_GenerateForAssetDetail`，新建与已有资产未生成负载时均有调用路径。生成过程默认建立 56 个负载，编码由资产编号和补零至三位的序号组成，并在已有有效负载时跳过。负载树按 `AssetDetailId` 过滤，负载子对象保存过程拒绝手工维护。 [ASTH 对象树](../../library/jiban/ASTH/object.json) [资产保存](snapshot/sql/dbo/AssetDetailSaveData.sql#L91) [负载生成](snapshot/sql/dbo/AgingCabinetLoad_GenerateForAssetDetail.sql#L38) [负载保存](snapshot/sql/dbo/AgingCabinetLoadSaveData.sql#L32)
2. 移动对象 `AgingCabinetLoadMaintPDA` 绑定员工查询、负载扫码校验和 `Submit` 三个方法。`PDA_AgingCabinetLoadMaint` 校验有效员工与负载，处理维修、报废和更换，报废须填原因，提交时写 `AgingCabinetLoadMaintLog`。`ACLWB` 的汇总和明细读取该表，按资产编号、负载编码及时间范围筛选，汇总按老化柜统计三类动作次数。已核实移动对象及其三个方法。快照的 `SysPlugIn`、`OrDroidPlugin` 和 `OrDroid_MobileObject` 中均未发现用该对象名称或 ID 直接绑定的独立入口命令。 [移动对象](snapshot/tables/MobileObject.jsonl#L498) [维保方法配置](snapshot/tables/MobileObjectMethod.jsonl#L937) [维保提交](snapshot/sql/dbo/PDA_AgingCabinetLoadMaint.sql#L93) [统计配置](snapshot/tables/SysMetadataMethod.jsonl#L1851) [统计 SQL](snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L34)
3. 老化柜点检另走 `PDA_DeviceDJForTVScan` 的点检分支，调用 `AgingCabinetLoad_WriteLoadAssetCheck`，将结果写入 `AssetCheck` 和 `EquipmentUpkeep`。维保记录与逐负载点检记录各自保存在对应业务表中。 [点检配置](snapshot/tables/MobileObjectMethod.jsonl#L217) [点检过程调用](snapshot/sql/dbo/PDA_DeviceDJForTVScan.sql#L528) [点检写入](snapshot/sql/dbo/AgingCabinetLoad_WriteLoadAssetCheck.sql#L126)

## 顺着源码继续查

- 标准对象先查 `objects[]` 中的对象树、表和 `procedures`，再看 `style` 内的方法及值列表。CRUD 过程名与按钮过程都能直接链接到 `_procedures/`。
- 查询对象优先查按钮的 `sql` 和方法参数。`ACLWB`、`AOIQ` 的 `objects[].procedures` 为空，实际过程绑定可在 `style` 内查到。
- 静态事务与移动事务先查 `txn.objects[]` 或 `mobile.objects[]` 的 `sections.methods.rows[].SQLDoTxn` 和 `TxnParameter`，再读对象级 `ObjectScript` 以及值列表。和方法配置并存的内嵌 C# 可能独立调用数据库过程，`AGUA` 是一个可复现的例子。
- 共享表提供跨功能追踪线索。写入与读取是否构成同一业务链，继续用主键、状态、按钮分支与实际 SQL 核实。
