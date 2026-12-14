# 基板辅料、CKD 包装与 AV 入库逻辑

以下动作以 2026-12-11 从 `jiban-mes-prod`（`OrBitXIZC`）只读采集的插件配置和 SQL 为依据。`0` 表示过程返回成功或允许继续录入，`-1` 表示过程报告业务失败。客户端结果集中的同名列用于回填控件，`I_ReturnMessage` 提供提示，`I_ExceptionFieldName` 供客户端定位输入项。共享过程的其它命令分支以实际按钮名称和传参为准。 [采集清单](../snapshot/manifest.json)

## ALFL 辅料备料

### 准备计划、工单和批次

| 动作 | 数据与条件 |
| --- | --- |
| 列表和计划详情 | 列表无主键时读取 `UploadStatus < '50'` 的计划，联查客户和创建用户。保存后传主键时走单行刷新，联查计划工单。详情按 `I_PKId` 读取 `AccessoryIssue`，带出关联工单和客户。客户、场地的选择项分别走 `AccessoryCustomer_ViewList`、`SiteFUlIAO_ViewList`。 [列表](../snapshot/sql/dbo/AccessoryIssueTreeView.sql#L31) [详情](../snapshot/sql/dbo/AccessoryIssueMainView.sql#L21) [客户](../snapshot/sql/dbo/AccessoryCustomer_ViewList.sql#L8) [场地](../snapshot/sql/dbo/SiteFUlIAO_ViewList.sql#L8) |
| 保存计划 | `I_PKId` 为空返回 `-1`。校验主键后调用 `TxnBase_GetSNCounter`，按 `TVFL`、当天日期及五位流水号组成 `AccessoryIssueName`，新建和更新共用取号路径。初建写 `AccessoryIssue` 并设置 `I_IsNewRow=1`。更新前对比已有工单客户与新 `CustomerId`，不一致报错返回 `-1`。保存有变动时写修改历史，正常 `0`。 [校验与取号](../snapshot/sql/dbo/AccessoryIssueSaveData.sql#L74) [客户检查和审计](../snapshot/sql/dbo/AccessoryIssueSaveData.sql#L154) |
| 删除计划 | 进入过程即设置“不允许删除”，返回 `-1`。下面的主表、子表删除代码位于提前返回之后。 [删除入口](../snapshot/sql/dbo/AccessoryIssueDeleteData.sql#L29) |
| 工单明细 | 树按当前主键刷新或按父计划筛选，详情联查 `MO` 和 `Product`。保存要求主键、父计划和工单号，工单须存在且客户与计划一致，父计划下同一 `MOId` 只能挂一次。成功写 `AccessoryIssueItem` 和变更历史。删除按明细主键移除并写历史。 [列表](../snapshot/sql/dbo/AccessoryIssueItemTreeView.sql#L31) [详情](../snapshot/sql/dbo/AccessoryIssueItemMainView.sql#L21) [保存检查](../snapshot/sql/dbo/AccessoryIssueItemSaveData.sql#L65) [删除](../snapshot/sql/dbo/AccessoryIssueItemDeleteData.sql#L32) |
| 发料批号明细 | 详情按批次明细主键读取，按父计划浏览时先从 `AccessoryIssueItem` 找计划内 `MOId`，再筛 `AccessoryIssueItemLot`。保存按主键插入或更新，记录工单、批号、数量、发料关联和修改历史。删除按批次明细主键执行并写历史。 [列表](../snapshot/sql/dbo/AccessoryIssueItemLotTreeView.sql#L31) [详情](../snapshot/sql/dbo/AccessoryIssueItemLotMainView.sql#L21) [保存](../snapshot/sql/dbo/AccessoryIssueItemLotSaveData.sql#L77) [删除](../snapshot/sql/dbo/AccessoryIssueItemLotDeleteData.sql#L32) |
| 领料单与批号 | `FuLiaoMatPickingList` 子页以计划名称匹配类型 `FL` 的 `PickingListName`，按主键时限定单据类型。领料明细联查料号、单位、工单，批号再按领料明细进入。`OverPicking` 和寄存物料是浏览页，寄存列表用父计划客户筛 `WW_AccessoryDeposit`。 [领料单列表](../snapshot/sql/dbo/FuLiaoMatPickingListTreeView.sql#L31) [领料单详情](../snapshot/sql/dbo/BrazilMatPickingListMainView.sql#L21) [领料明细](../snapshot/sql/dbo/BrazilMatPickingListItemTreeView.sql#L34) [批号列表](../snapshot/sql/dbo/BrazilMatPickingListItemLotTreeView.sql#L66) [赠送](../snapshot/sql/dbo/OverPickingTreeView.sql#L31) [寄存物料](../snapshot/sql/dbo/WW_AccessoryDepositTreeView.sql#L40) |

对象层级由 `SysMetadata` 定义，三个额外按钮分别挂在辅料领料单和辅料领料批号页。 [插件](../snapshot/tables/SysPlugIn.jsonl#L1145) [对象配置](../snapshot/tables/SysMetadata.jsonl#L1226) [按钮配置](../snapshot/tables/SysMetadataMethod.jsonl#L1432)

### 领料单提交 SAP

1. 用 `I_OrBitUserId` 取 `SysUser.SAPUser`，账号为空即失败。按本单 `PickingListItem.PickinglistStatus` 最小值刷新 `PickingList.PickingListStates`，另将 `PickingList` 中空状态清为 `10`。再检查领料单存在、当前状态不为 `30` 或 `50`、至少有一条领料明细。状态刷新发生在这些业务拦截之前。 [账号、状态与提交资格](../snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L42)
2. 本单进入 `20` 并记录审批人、审批时间。以当前主键为接口参数调用 `Proc_CallWebServiceSAPMD` 的 `PickingSubmit`，然后重读领料单状态确认结果。 [调用路径](../snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L231)
3. 接口返回 `0` 且本单状态为 `50` 才判定通过。关联拆解记录 `PreDisassemblyInfoCJ.IsClose=3`，批次及寄存关联所对应的 `WW_RMInventory` 标记已发，并保存操作人，返回 `0`。其他结果把关联拆解记录设 `IsClose=4`，从本单读取 `SAPMessage` 并返回 `-1`。SAP 入账情况需要接口运行记录支持。 [成功和失败写入](../snapshot/sql/dbo/SAPFuLiangTiJiaODoMethod.sql#L248)

### 同步 SAP 库存

以 `I_PKid` 读取首条领料明细的 `LGORT`，默认 `ARRY`，并组成 `PickingList/PickingListItem/<主键>`。调用 `Proc_CallWebServiceItemStock2` 的 `GetSapMaterialStock`，工厂参数为 `1000`。此快照中本地 `serviceStat` 初始化为 `99`，`EXEC` 语句只以 `I_ReturnMessage OUTPUT` 接收消息，未将接口返回值赋给 `serviceStat`，后续判断因此会走失败分支，读取领料单 `SAPMessage` 后返回 `-1`。此前已发起外部请求，接口过程的异常分支会记录 `InterfaceExecLog`。 [过程参数和默认值](../snapshot/sql/dbo/SyncSapMaterialStockDoMethod.sql#L45) [调用及返回分支](../snapshot/sql/dbo/SyncSapMaterialStockDoMethod.sql#L69) [接口实现](../snapshot/sql/dbo/Proc_CallWebServiceItemStock2.sql#L33)

### 取消领料批号

用分号拆 `I_Parameter` 得所选 `PickingListItemLotId`，空输入或找不到批号返回 `-1`。过程取首个匹配明细作状态拦截和后续汇总目标。该明细 `SapIssuedQty > 0` 且 `SapMessage` 不等于超领提示，或 `PickinglistStatus='50'`，即拒绝撤销。通过后按所选批号将 `WW_RMInventory` 恢复未发并写退回备注、时间，删除选中 `PickingListItemLot`，按条件清理空明细和空单，再汇总剩余批次数量回写 `QtyIssued`。在 `ALFL` 调用时落在通用撤销路径，`DIPFGLot` 更新属于 `MOBSL` 分支。成功返回 `0`。 [校验与写入](../snapshot/sql/dbo/PickinglistitemlotCancelDoMethod.sql#L32) [汇总与返回](../snapshot/sql/dbo/PickinglistitemlotCancelDoMethod.sql#L83)

## ASOS 辅料出库

两个对象是 `AccessoryOutStorage` 和 `AccessoryOutStorageDetailed`，共有三个动作，均调用 `PDA_AccessoryOutStoragebyMo2`。发料计划下拉筛未完成 `UploadStatus <> '50'`，仓库下拉复用 `WareHouse_ViewListEx` 的 `ASOS/FULI` 分支，辅料选项按辅料类型及计划下工单用料取得。 [插件](../snapshot/tables/SysPlugIn.jsonl#L1147) [插件对象关联](../snapshot/tables/SysParameter.jsonl#L841) [三项动作配置](../snapshot/tables/MobileObjectMethod.jsonl#L720) [计划值列表](../snapshot/sql/dbo/AccessoryIssueName_ViewList.sql#L19) [仓库值列表](../snapshot/sql/dbo/WareHouse_ViewListEx.sql#L83) [料号值列表](../snapshot/sql/dbo/FULiaoProductName_ViewList.sql#L10)

### 辅料扫描出库

1. 输入字段包括 `AccessoryIssueName`、`AccessoryIssueID`、`InputSN`、`Operator`、`WareHouseName`、`SiteId` 和 `ProductName`。过程先将扫描码转大写并去首尾空格，计划 ID 为空即失败。扫描值若匹配 `PersonInfo.PersonNumber`，回填人员、清扫描栏并提示继续，返回 `0`。普通扫描要求料号已选且能从库存找对应物料。`...` 清料号的分支位于库存料号查询之后。 [入参](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L54) [前置条件](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L195) [工号、料号与重置](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L261)
2. 按 `B` 箱号或 `R` 小包号组候选批次。校验发料计划名称和 ID，`Operator` 为空时进入工号及人员部门检查，随后核对库存、计划是否包含该料号、批号重复以及剩余需求。过程把 `WareHouseName` 写入明细 `LGORT`，对 `SiteId` 的必填检查在当前正文被注释。校验失败清 `InputSN` 或标记对应字段，返回 `-1`。正常定位或生成以计划号命名的 `FL` 领料单。 [扫描条件和候选批次](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L349) [计划与批次校验](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L502) [领料单](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L551)
3. 优先消耗同客户、同料号的正数寄存量。按工单需求生成 `PickingListItem` 和标有“寄存仓分配”的 `PickingListItemLot`，增加 `MOItem.ItemQtyIssued`，扣减 `WW_AccessoryDeposit.Qty`。寄存完全覆盖需求时，过程在以上写入之后提示无需发新料并返回 `-1`。 [寄存匹配](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L600) [分配写入](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L646) [无需发新料分支](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L763)
4. 剩余需求从本次扫描批次分配，候选优先取等量、再取大于需求、最后取小于需求的批次。超出需求的数量按当前 `DepositType='1'` 转寄存，记录 `MLotAdjustRecord`。实际发料分配回工单并新建或累加状态 `10` 的领料明细，新增领料批次，增加已发量。库存出完标为已发和关联本单，部分处理时更新剩余量。返回清空后的 `InputSN`、`MoIssuedQty` 和 `MoRequiredQty`，分别提示继续扫或料号已发完。 [候选和余量](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L787) [批次调整和工单分配](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L902) [库存与返回](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L1032)

### 出库明细与寄存仓分配按钮

- `AccessoryOutStorageList` 是唯一按 `I_Sender` 分出的查询路径。配置传上一页 `AccessoryIssueName`、`Siteid`，SQL 在此分支之前仍要求 `AccessoryIssueID`。进入查询分支后，以该计划的工单项汇总需求和已发量，联查同客户同料号的正余额寄存量，另返回计划 ID 和场地供回填，刷新 `ChuKuMingXiList`，返回 `0`。配置未显式列出 `AccessoryIssueID`，由客户端如何补入需运行证据。 [方法配置](../snapshot/tables/MobileObjectMethod.jsonl#L721) [参数检查和查询](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L195)
- `FixDeposit` 配置只传 `AccessoryIssueID` 和 `Siteid`，共享过程正文对它没有独立派发，直接进入常规输入校验。仅凭配置的两个参数调用时，若带有效计划 ID，后面会因 `ProductName` 为空返回 `-1`。寄存的实际分配在扫描出库路径中依赖库存批次推出的料号。 [方法配置](../snapshot/tables/MobileObjectMethod.jsonl#L722) [共享过程派发及料号校验](../snapshot/sql/dbo/PDA_AccessoryOutStoragebyMo2.sql#L208)

## APIGA AV 入库确认（ALL）

### 查看预入库单、栈板和批号

`APIGA` 与 `APIG` 共用 `AVPredictInStorage` 元对象。`APIGA` 列表限工厂 `1010` 并依照 `Site_User` 筛当前用户可见场地，保留全部日期。`APIG` 分支保留近七天或仍有未确认栈板的记录。主列表数量按未取消栈板下的未取消批号记录计数，状态文案取关联的待确认栈板。详情按主键联查产品、工号和工单。栈板树按父单显示未取消板，批号树按父板取其批号，两个子页均支持按当前主键读取。 [APIGA 插件](../snapshot/tables/SysPlugIn.jsonl#L479) [主列表两条分支](../snapshot/sql/dbo/PredictInStorageAVTreeView.sql#L32) [主详情](../snapshot/sql/dbo/PredictInStorageAVMainView.sql#L20) [栈板列表](../snapshot/sql/dbo/PredictInStorageItemPalletSNAVTreeView.sql#L31) [批号列表](../snapshot/sql/dbo/PredictInStorageItemLotAVTreeView.sql#L31)

### 选择和撤销栈板

- `SelectPallSN√` 先按按钮和用户调用 `MetadataPermissionCheckDoMethod`，从 `I_Parameter` 拆分选中行 ID。没有选中行、参数拆不出选中值，或已有选择标记的有效栈板，都会返回 `-1`。通过后将符合 `IsSelect=0` 且 `IsCancel=0` 的板标记为 `IsSelect=1`，提示选择成功并返回 `0`。 [正式按钮](../snapshot/tables/SysMetadataMethod.jsonl#L359) [权限和选中列](../snapshot/sql/dbo/Txn_PredictInStorageSelectPallSNDoMethod.sql#L33) [更新选择状态](../snapshot/sql/dbo/Txn_PredictInStorageSelectPallSNDoMethod.sql#L68)
- `RevocationPallSN√` 也先查权限，再按多选主键校验。若板未选中、已取消或已经入库确认，拦截并返回 `-1`。通过后仅将有效已选板的 `IsSelect` 清零，提示撤销成功 `0`。共享过程中另有 `ReActiverReturnStep`、`ReActiverPalletsn` 的配货或激活分支，当前按钮使用普通撤销分支。 [正式按钮](../snapshot/tables/SysMetadataMethod.jsonl#L360) [权限及专用分支](../snapshot/sql/dbo/Txn_RevocationPredictInStorageSelectPallSNDoMethod.sql#L157) [撤销校验和写入](../snapshot/sql/dbo/Txn_RevocationPredictInStorageSelectPallSNDoMethod.sql#L212)

### 确认入库

1. `PredictInStorageAffirm` 从对话框读取仓库名、库位和员工号，用 `I_ParentPKId` 定位预入库单。员工须在 `PersonInfo` 生效，仓库名必填，单下至少有一张已选、未确认、未取消的板。候选批号取该范围内未取消的 `PredictInStorageItemLot`。 [按钮和对话框参数](../snapshot/tables/SysMetadataMethod.jsonl#L361) [前置校验](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L76) [批号筛选](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L130)
2. 仓库按 `Workcenter.IsCellManage` 管库位时，要求生效库位，限定产品的库位还要求 `Cell_Product` 匹配。逐一对批号调用 `SysCheckSpecification`；开启 AV 总装 OQA 管控且仓库为 `AV 成品仓` 时，按 `ShipPallet/ShipBox` 查栈板抽检，缺抽检、有不合格订单或抽检未判定均失败。以上校验返回 `-1`。 [库位及规程](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L145) [OQA 条件](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L219)
3. 以按钮和订单号查 `SystemMethodLock`，已有记录则返回 `-1`。插入锁后，每个不同 `LotId` 先取消旧的有效 `WW_FGInventory`，调用 `TxnBase_DataChainMainLine`，写 `DataChainInStorage` 和新库存，并调用 `TxnBase_LotMove`。这里传入移动消息输出参数，但未捕捉 `TxnBase_LotMove` 的整数返回码。最后按本单范围更新有效待确认栈板的 `AffirmResult='1'`、员工、时间，删除锁，返回 `0`，提示本次不同批号数及耗时。 [方法锁](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L258) [库存、数据链和转站](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L309) [确认结果和返回](../snapshot/sql/dbo/Txn_AVPredictInStorageAffirmDoMethod.sql#L384)

## CKDF CKD 包装扫描

PC 与独立 OrDroid 发布可追到相同四个对象 ID `MBO1000000ZH`、`MBO1000000ZR`、`MBO1000000ZQ`、`MBO1000000ZU`。四个对象分别负责海外装箱、批号或栈板解绑、海外装栈和批号合并。 [PC 发布](../snapshot/tables/SysPlugIn.jsonl#L806) [PC 对象次序](../snapshot/tables/SysParameter.jsonl#L443) [OrDroid 发布](../snapshot/tables/OrDroidPlugin.jsonl#L12) [OrDroid 对象引用](../snapshot/tables/OrDroid_MobileObject.jsonl#L38)

### 海外装箱

出库批次下拉从 `BrazilMatIssue` 取 `IssueFlag=0` 且未取消的发料计划，联查客户简称，返回计划单号、客户和 `BrazilMatIssueId`。 [字段配置](../snapshot/tables/MobileObjectParameter.jsonl#L1444) [值列表 SQL](../snapshot/sql/dbo/BrazilPickingList_ViewList.sql#L19)

1. `CKDPacking` 和 `CKDPackingShow` 均调用 `PDA_CKDPacking_Forein`。配置传工号、调拨或领料单、客户、已扫数、CKD 箱号、扫描码和 `BrazilMatIssueid`。`CKDPackingShow` 额外列了 `OrderName`，SQL 签名没有这个参数，也没有按该 sender 派发的显示专用分支。条码处理前要求工号和出库批次，箱号为空时从同一发料计划的有效 `CKDPackingBox` 查本次扫描码，查到就回填箱号、已扫数并提示扫批号。 [两项配置](../snapshot/tables/MobileObjectMethod.jsonl#L364) [SQL 入参与箱号校验](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L22)
2. 扫 `B` 开头码按外箱找库存，找不到时查 `VendorDeliveryItemLot`，并可为对应库存补箱号。扫 `R` 或 `S` 按批次取有效库存，本地缺而联接库存在时先调用 `SYNC_WWRMInventoryFromSM`。两段效期判断分别检查 PCB（按物料前缀、特许物料和 12 周）及其它受控族（按 `IQCReportSetup.overdue - 12` 和例外维护）。未找到记录、超期和格式不符均返回 `-1`。 [库存来源](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L169) [效期管控](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L238)
3. 候选批次均未匹配领料批次时调用 `PDA_BrazilMatOutStoragebyMo`，其 `-1` 原样传回。已有领料时可将旧领料批次、领料单标为 `BR` 并对齐单号。随后套用拆分数量、筛取消批次和重复装箱，再验证出库单归属。通过时分配包装主键，先将已有包装数量合计写入 `CKDPackingBox.LotQty`，再插本轮 `CKDPacking` 明细，标记领料/拆分批次的已用数量和箱号，并标记库存已发。成功返回 `0`，清 `ScanSn` 并回填本箱包装记录计数及 `DC`。 [出库联动](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L310) [重复与归属](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L350) [包装和回填](../snapshot/sql/dbo/PDA_CKDPacking_Forein.sql#L465)

### 批号解绑、栈板解绑和按计划解绑

- `BoxRelieveScanShow` 仅接收 `Operator`，要求 `PersonInfo` 工号生效，回填 `PersonName`。工号无效返回 `-1`。确认动作 `BoxRelieveScan` 另接收箱号、扫描码、累计扫描串和两个解绑标记。若 `IsUnBindPallet=1`，优先按扫描箱号查有效栈板绑定，清 `CKDPackingBox.KDPalletInfoId`，将 `ShipPallet` 的对应箱号追加 `_bak` 并取消，清界面字段并提前返回 `0`。无板绑定返回 `-1`。 [配置](../snapshot/tables/MobileObjectMethod.jsonl#L375) [工号和栈板解绑](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L49)
- 普通解绑先扫箱，在 `ScanStr` 累计分号分隔箱号，达到三次箱号累计可选择整箱包装批次，否则按外箱库存批次或单独批号，以及拆分记录补齐候选。箱内还存在未出库批次时，按箱尝试会被拦截。`IsUnBindMatIssue=1` 时以扫描箱追溯巴西发料计划，对计划关联栈板进行解绑，再取该计划下有关包装批次。该计划分支先改板、箱关系，之后才核验是否有可解绑的包装批次。 [扫箱与候选](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L120) [发料计划分支](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L226)
- 共用收尾筛掉找不到包装关联和非正数批次，空集合返回 `-1`。按 SQL 的关联条件恢复 `PickingListItemLot`、`BrazilMatIssueSplitLot` 的已用量及箱关联，按批号生成 `CKDPackingHis`，删除对应的 `CKDPacking`，清界面并返回 `0`。 [还原和异常](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L280) [历史、移除和返回](../snapshot/sql/dbo/PDA_BoxRelieveScan.sql#L384)

### 海外装栈

- `PalletQtyShow` 根据有效且订单 ID 前缀 `BMI` 的栈板查容量，统计 `CKDPackingBox` 已绑定个数，并按生效工号找姓名。回填 `Qty`、`PersonName`、`ScanQty`，输出下一输入字段，返回 `0`。 [动作配置](../snapshot/tables/MobileObjectMethod.jsonl#L374) [容量查询](../snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L60)
- `PalletScan` 检查传入的目标数量大于零、板未满、板号非空、箱有效且未挂其它板，失败返回 `-1`。按板号取 `KDPalletInfoId` 后更新箱的栈板关联，新增 `ShipPallet`。成功令前端计数加一，满栈清板号、箱号和容量，未满仅清箱号并提示继续。容量拦截和成功计数用客户端传入的 `Qty/ScanQty`。 [动作配置](../snapshot/tables/MobileObjectMethod.jsonl#L373) [确认检查](../snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L78) [装栈写入与返回](../snapshot/sql/dbo/PDA_KDPalletScanForien.sql#L124)

### 合并批号

`CKDLotsnMerge` 的 `CKDPacking` 通过 `PDA_CKDPacking_Merge` 接收 `Operator`、`MergeLotSn`、`InputSN`、`MregeQty`。首次未填工号时将扫描码当生效工号验证，成功后回填工号。尚无目标批号时要求扫描有效、未取消的 `BrazilMatIssueSplitLot` 并回填批号和数量。已选目标后，每个合并来源须也是未取消的拆分批次，将其 `LotQty` 加到目标，原批次置取消及数量为零，同时对原批号领料批次执行保持 `IsCancel=0` 的更新。开始产生累计合并量后，扫描 `..` 或目标原码完成当组，清目标批号和累计量。无效工号或查无批号返回 `-1`，其他成功与提示阶段返回 `0`。 [方法配置](../snapshot/tables/MobileObjectMethod.jsonl#L380) [工号和目标批次](../snapshot/sql/dbo/PDA_CKDPacking_Merge.sql#L22) [批次变更和回填](../snapshot/sql/dbo/PDA_CKDPacking_Merge.sql#L76)
