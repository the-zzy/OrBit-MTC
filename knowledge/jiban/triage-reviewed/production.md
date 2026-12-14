# 基板生产、过站与质量排查手册

适用 `jiban-mes-prod`，证据来自 2026-12-11 采集的 `OrBitXIZC` 正式配置、SQL 及对象脚本。先记录失败时间、命令和渠道、子对象与动作、完整返回消息、看板或扫描页、工单号、批号、线别、面别、工号。设备事务再补机台/资源和请求中的测试类型。本文的表和字段供只读核验，故障结论以实际失败批次的数据和当时版本为准。 [采集清单](../snapshot/manifest.json) [跨业务追溯键](../business-flow-map.md)

| 现场现象 | 首查 |
| --- | --- |
| 工单找不到、不能启批、选错路线 | 工单和批号启动 |
| 显示节点不可操作、未过站或疑似跳站 | 批号当前站与移站历史 |
| 已备料仍无法上料、转单后站位错、PCB 余量不符 | SMT 工位与用料 |
| AOI 有文件却无产出、B 面完成量异常，或 CKPCB 核验被拒 | 炉前炉后、AOI 与 B 面核对 |
| 无号可取、重复写号、测试 PASS 后仍不能下线 | DIP 写号、测试与下线 |
| 不良记录未见、维修不能确认、返工后工单消失 | 不良、维修与返工 |

## 工单和批号启动

### 工单可见但不能启动或启动数量不对

1. **保留标识。** `MOName` 的完整值、`MOId`、选中 `MOItemId`、行号、产品号、申请数量和选择的 `WorkflowId`。在 `MOSTD` 区分普通批号申请 `MOItem_StartLot_DoMethod` 与基板启动 `Txn_LotStartInBaseplateDoMethod`。程序可能按完整工单号或补零后的工单号匹配，单靠界面显示的尾号容易匹配错。 [MOSTD 发布](../snapshot/tables/SysPlugIn.jsonl#L51) [MOSTD 功能动作](../logic/PC/MOSTD.md)
2. **看失败分支。** 普通入口重点比对选中项、行次 `000`、`MOItem.ItemQtyRequired` 与历史申请累计量，并核实工作流启用。基板入口优先检查 `MO` 与产品/客户订单关联、启动数量和流程选择。提示 MAC 数量不足时按提示所落分支查预置 MAC 数量；也要查 `MO.WorkflowId` 对应起点和默认路线。 [普通申请前置](../snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L90) [计划和累计校验](../snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L195) [工作流启用检查](../snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L246) [基板选项和数量](../snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L69) [基板流程与预置量](../snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L249) [配置起点](../snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L494)
3. **查落点。** 正常申请先按 `MOId + MOItemId` 找 `MOItemLot`；用其中的 `LotId/LotSN` 找 `Lot` 及 `DataChainStart`。序号存在而板未开始作业时，检查 `Lot` 当前节点及批号实际 `WorkflowId`。工单保存对部分已启批工作流更换有前置保护，尤其要比对工单流程和批号流程。 [普通启动写入](../snapshot/sql/dbo/MOItem_StartLot_DoMethod.sql#L330) [基板启动写入](../snapshot/sql/dbo/Txn_LotStartInBaseplateDoMethod.sql#L621) [换流保护](../snapshot/sql/dbo/MOSTDSaveData.sql#L117)

## 批号当前站与移站历史

### 当前节点不允许操作、冻结、隔离或线别不匹配

- 用现场原始条码查 `Lot.LotId`，核对 `LotStatus, MOId, WorkflowId, WorkflowStepId, SpecificationId, NextWorkflowStepId`。按 `WorkflowStep.SpecificationId` 查规程，以 `LotId` 固定此板身份。同批号还应保留扫码时间和事务动作，避免把后续工序状态当作扫码时状态。 [LOT 读数与参数](../snapshot/sql/dbo/SysCheckSpecification.sql#L69)
- 确认实际入口调用 `SysCheckSpecification` 时传的 `MESTxnObjectName` 或移动对象名，核对该对象规程关联 `MESTxnObjectSpecification` / `MobileObjectSpecification` 对应的 `SpecificationId`。若返回用户、资源或工作中心错误，再核对登录 `SysUser.WorkcenterId`、资源配置和代码实际传入的检查开关。遇冻结、隔离、异常清单类消息沿相应分支确认记录。 [静态事务规程校验](../snapshot/sql/dbo/SysCheckSpecification.sql#L106) [移动事务规程校验](../snapshot/sql/dbo/SysCheckSpecification.sql#L156) [用户和资源](../snapshot/sql/dbo/SysCheckSpecification.sql#L210) [冻结、隔离和异常](../snapshot/sql/dbo/SysCheckSpecification.sql#L268)

### 页面显示成功，但板未到预期站或历史疑似跳站

1. 先要求一块板的 `LotId` 和完整时间。按 `DataChainMove.LotId` 排序，逐条比对 `DataChainId、WorkflowStepId、ToWorkflowStepId、LotOutDate、IsNonStdMove、UserId`，再用 `DataChainId` 回 `DataChain` 对照 `TxnCode、PluginId、SpecificationId、WorkflowStepId`。最后比当前 `Lot` 和同版本 `WorkflowPath` 默认/条件路径。遇到子流程或返工，继续查 `WorkflowStack` 和非标准移站记录。 [默认路径](../snapshot/sql/dbo/TxnBase_WkfPathSelect.sql#L37) [子流程展开](../snapshot/sql/dbo/TxnBase_LotMove.sql#L159) [标准移站记录](../snapshot/sql/dbo/TxnBase_LotMove.sql#L297) [非标移站记录](../snapshot/sql/dbo/TxnBase_LotNonStdMove.sql#L234)
2. 当主链和移站目标不一致，按同一 `LotId`、时间窗口、`DataChainId` 展开相邻事件。快照中的标准移站过程在更新 `Lot` 后回读实际节点写入 `DataChainMove`，主链入参使用过程计算值。共享账号、相邻事件或跨终端重复提交都应首先当作待核实线索。需要操作端时间、人员与资源记录共同证实。 [Lot 更新](../snapshot/sql/dbo/TxnBase_LotMove.sql#L249) [Lot 回读](../snapshot/sql/dbo/TxnBase_LotMove.sql#L268) [主链和移站写入](../snapshot/sql/dbo/TxnBase_LotMove.sql#L297)

## SMT 工位与用料

| 症状 | 首查与分流 |
| --- | --- |
| 上料提示料站、替代料、工单或机台不匹配 | 取 `MOId、WorkcenterId/MachineNumber、Side、SLotNO、ScanSN`。根据 `SMTP` 或 `SMTPU` 按钮核实走 `PDA_SMTCheckMLotInput` 或 `PDA_SMTCheckMLotInput2`。对照 `SMTMount/SMTMountItem/SMTMountItemReplace` 的机型、站位和料号，结合 `WW_RMInventory` 实际料批、`MOLotOnRecordLog` 失败分支；成功行再查 `LotOnSMT` 和 `MOLotOnRecord`。备料或发料完成只说明这批料可以在仓储记录里追到，是否上线以当前站位记录为准。 [SMTP](../logic/PC/SMTP.md) [SMTPU](../logic/PC/SMTPU.md) [料站与原材料](../snapshot/sql/dbo/PDA_SMTCheckMLotInput2.sql#L637) [实际上线写入](../snapshot/sql/dbo/PDA_SMTCheckMLotInput2.sql#L1674) |
| 转工单后部分站位消失或还挂旧工单 | 从 `SMTM` 取旧/新 `MOName`、机台、线别、面别。`Get DifferenceList` 对照旧工单 `LotOnSMT`、新工单 `MOItem` 和站位替代料。`ConvertAffirm` 的 `PDA_SMTMOConvert` 可把匹配站位转给新工单，也可将部分上料写 `LotOnSMTLog` 后移出在线表。按相同机台/面别/站位对读当前表和历史，确认是否确属转换分支。 [转单动作](../snapshot/tables/MobileObjectMethod.jsonl#L129) [转单差异配置](../snapshot/tables/MobileObjectMethod.jsonl#L641) [转换更新及历史写入](../snapshot/sql/dbo/PDA_SMTMOConvert.sql#L468) |
| 显示已上料，复核仍失败 | 从 `SMTP` 的品质复核动作取机台、工单、线别、面别、原料条码；核对 `LotOnSMT` 当前料批与 `SMTOnLineVerify`。`AOIQ` 的 `CovQuey` 按工单、线别、原料产品联表，返回分组复核结果，历史日期的班别计算使用运行当天的窗口。定位单次复核要用原记录的时间和站位。 [复核前置](../snapshot/sql/dbo/PDA_SMTOnLineVerify.sql#L245) [复核写入](../snapshot/sql/dbo/PDA_SMTOnLineVerify.sql#L441) [AOIQ 聚合](../snapshot/sql/dbo/SMTCoverQueryDoMethod.sql#L70) |
| PCB 已上料或已回冲，板数/库存仍对不上 | `SMTPC` 按工单和 PCB 料批写 `PCBOnSMT` 与 `MOLotOnRecord`，更新 `WW_RMInventory`。从 `LotSN` 区分物料卷/PCB 料批与产出板，追 `PCBOnSMT.BeginQty/BUsedQty`、`LotOnSMT`、`LotStepBackflush`；结合炉后或 B 面动作和回冲调用条件解释数量。`QUMR` 可先筛上料记录，`ISQU` 可从原料批及拆分关系回查工单。 [PCB 上料写入](../snapshot/sql/dbo/PDA_SMTPCBScanDoMethod.sql#L412) [QUMR](../logic/PC/QUMR.md) [ISQU 联查](../snapshot/sql/dbo/MaterialAssIssueQuerydoMethod.sql#L141) [回冲的站位及工单匹配](../snapshot/sql/dbo/SMTBackflushDoMethodNew.sql#L354) |

## 炉前炉后、AOI 与 B 面核对

1. **人工 `DSSS` 无法提交。** 收集 `MOId, LotSN, Operator, Side, HideList, STDMakeupNumber, MakeupNumber` 与真实按钮。`StoveStationScan` 先校验批号并累积拼板，`SubmitKey` 将条码改为 `SUBMIT`，两者的校验和回刷不同。先核对拼板数量、先前的条码清单、`Lot` 规程和反转工单的主副条码。若报无上料/工具异常，再查实际工单/线别/面别上料、钢网、刮刀、品质复核或清洗。成功分支同时可能写 `LotStepBackflush`、`DCStoveStationScan`、数据链和 `MOItemLot.ProductDate`，逐板确认停在哪一段。 [提交分流](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L131) [拼板和提交检查](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L701) [数据写入](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L918)
2. **AOI 有结果，MES 没扫进。** 先区分炉前/炉后，核对日期、线体、面别、目录与文件创建时间。两页脚本读文件并按 OK/NG 分流，A/AB 用 `AOIAutoScan`，B 用 `AOIAutoScanBSide`。如文件没有归档，查定时器、文件解析与首条报错。若已调用 SQL，看 `IsMakeupNumber`、工单释放、QMS 停线、工单和批号归属、料站及工位覆盖情况。A/AB 查 `AOIUploadData`、`AOIUploadError`，NG 查 `WorkflowDefect`；`AOIQ` 的 `btnQuey` 只读 `AOIUploadData`，单靠该列表无法证实 B 面或 NG 没有业务记录。 [炉前脚本](../scripts-export/MESTxnObject/459-ObjectScript.cs#L121) [炉后 OK/NG 分流](../scripts-export/MESTxnObject/255-ObjectScript.cs#L170) [回冲错误记录](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L1093) [AOI 查询范围](../snapshot/sql/dbo/AOIUploadQueryDoMethod.sql#L52) [四条 SQL 路径](../logic-reviewed/smt-aoi.md)
3. **B 面完成量不符或同板多行。** 按 `MOId + Side` 筛 `DCBotMinScan`，分批号比较 `FrameQnty` 和 `SpecificationId`，再对 `PCBOnSMT.BUsedQty`、`MOItemLot.ProductDate`、`DataChainMove`。炉后 SQL 在回冲调用之后按 `LotSN + Side + SpecificationId` 跳过批次中已处理板，最终完成数按每个 `LotSN` 的最大 `FrameQnty` 相加。炉前 B 的最终统计仍按 `COUNT(FrameQnty)`。如果正常记录混在多个规程或时间范围，先统一页面和查询口径。 [炉后去重](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L841) [炉后计数](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L944) [炉前计数](../snapshot/sql/dbo/Txn_AOIAutoScanBSide_before.sql#L915)
4. **`CKPCB` 车号不匹配或板已核验。** 输入工单、车号、PCB 条码。先查 `SmtProductionMark` 工单、`LotSN` 和 `ProdStatus='待A面'`，再查 `PcbSideCheck` 有效 `BoardBarcodeB`、`CheckResult`、`IsConfirmed`。成功会写记录并初始化 `IsConfirmed=0`。快照中由 `DCBotMinScan` 核验板是否归属工单的旧判断被注释，核验记录本身只足以证明通过该功能的有效检查。 [核验入口](../snapshot/tables/MobileObjectMethod.jsonl#L922) [标识卡匹配和重复核验](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L63) [记录写入](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L128)
5. **清尾入口报停用。** `DSSS` 的普通 `DC MOClearTail` 在正式 SQL 直接返回停用。二手 IC 子对象独立，取工单、员工、A/B 面、板号和可选二手 IC 扫描码，先查 `Lot` 及同板有效 `DCMOClearTailRecord`。成功写清尾记录，未见该过程调用移站。 [普通清尾早退](../snapshot/sql/dbo/Txn_DCMOClearTail.sql#L55) [二手 IC 写入](../snapshot/sql/dbo/Txn_DCMOClearTailSecondHandIC.sql#L128)

## DIP 写号、测试与下线

| 症状 | 首查与分流 |
| --- | --- |
| 设备取不到号或提示已用 | 取板条码、订单号、测试设备/规程、扫码阶段、返回消息。先查 `ODDIP` 对应订单和机型的预置设置及 `MALT` 的 MAC 分配。`ADC_GetDipWriteData` 的订单、规程和批号检查后，在不同分支按 `OrderFieldSettingId`、`LotSN`、`IsUse`、`isSelect`、`IsCancel` 和 SN/MAC 空值选号或关联。按设备实际调用的过程确认失败分支，不能只依据界面“写号”名称认定调用。 [订单设置](../logic/PC/ODDIP.md) [MAC 分配](../logic/PC/MALT.md) [设备取号的规程检查](../snapshot/sql/dbo/ADC_GetDipWriteData.sql#L109) [预置号选择](../snapshot/sql/dbo/ADC_GetDipWriteData.sql#L379) |
| 设备报提交成功，写号历史或节点对不上 | 同一 `LotId/LotSN` 对读 `DIPOrderSetItem` 的绑定及使用标记、`WriteDataTest` 写号测试和 `DataChainTEST` 的 `TestItem/TestResult/TestTime`。不同入口分表：`VADC_SubmitDIPWRITE` 有更新预置及写 `DataChainTEST` 再移站的分支，`VADC_SubmitDIPWIPTestData` 可写 `WriteDataTest` 和 `DataChainTEST` 并随结果移动；`VADC_SubmitTestDataDIPTEST` 还有独立测试回写路径。查设备实际请求分支、批号与测试 XML 中批号是否一致、返回文本、后续移站，确定写号数据究竟落在哪张表。 [写号提交](../snapshot/sql/dbo/VADC_SubmitDIPWRITE.sql#L679) [写号提交的测试链](../snapshot/sql/dbo/VADC_SubmitDIPWRITE.sql#L752) [在制测试的写号历史](../snapshot/sql/dbo/VADC_SubmitDIPWIPTestData.sql#L540) [在制测试与移站](../snapshot/sql/dbo/VADC_SubmitDIPWIPTestData.sql#L596) [另一路测试写入](../snapshot/sql/dbo/VADC_SubmitTestDataDIPTEST.sql#L1267) |
| 重新激活拒绝、原 SN 不一致 | `DIPMA` 的 `DIPWriteMACActivation` 实参 `PersonNumber, LotSN, ScanSN`。比 `Lot.LotStatus`、`DIPOrderSetItem.LotSN/SN/MAC`，核对 `MacInfo` 已存在的板或 MAC。已在写号规程和不在写号规程走不同分支，后者需同一工作流中找到目标节点并非标移站，活化成功会清该板预置记录的 `LotSN` 和 `IsUse`。 [激活配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L884) [批号和绑定校验](../snapshot/sql/dbo/Txn_DIPWriteMACActivation.sql#L76) [目标和激活](../snapshot/sql/dbo/Txn_DIPWriteMACActivation.sql#L138) |
| “没有写号测试记录，不允许下线” | 区分 `DIPO`、`DPOF` 走 `Txn_DIPOffLineScan`，`DIPON` 走 `Txn_SpecialCirDIPOffLineScan`。从 `Lot` 确认 `LotId、WorkflowId、WorkflowStepId`。共享下线 SQL 仅在本版本有默认入边、入边起点规程为 `SPE10000024M` 时按 `LotId` 找 `WriteDataTest`。条件只要求有记录。现场有设备截图、预置占号或 `DataChainTEST` 行时仍要核对这张表。另核对工单/机型、批号状态、采集项 `CollectStr` 与规程。 [DIPO 动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L174) [DPOF 动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L1148) [DIPON 独立 SQL 绑定](../snapshot/tables/MESTxnObjectMethod.jsonl#L1402) [写号测试存在性门](../snapshot/sql/dbo/Txn_DIPOffLineScan.sql#L467) [采集项判断](../snapshot/sql/dbo/Txn_DIPOffLineScan.sql#L491) |
| 线外测试查不到，或结果没带动过站 | `DIPTE` 取员工号、板条码、测试项目/分组、结果、缺陷描述、线别及同步老化设置。`FAIL` 需缺陷描述，`PASS` 分支也校验描述与结果是否一致；按测试项目核对老化、产出或其他路径。先在 `DataChainTEST` 按板、测试项、结果、取消状态和时间找记录，再按 `DataChainMove` 判断实际移站，线外查询用 `DIPTQ`。 [线外测试动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L1313) [结果和缺陷前置](../snapshot/sql/dbo/Txn_DIPTESTExtraScan.sql#L311) [测试写入](../snapshot/sql/dbo/Txn_DIPTESTExtraScan.sql#L546) [PASS 分支](../snapshot/sql/dbo/Txn_DIPTESTExtraScan.sql#L579) [线外测试查询](../logic/PC/DIPTQ.md) |

历史 DIP 漏站记录可用于设计对照：同板将扫描、回冲、数据链、移站和测试按时间并排，逐项比较目标节点和 `DataChainId`。类似报错可由不同工位和分支产生，历史事件仅提供复核方向。 [历史事件记录](../../../tasks/jiban-mes-prod/ops/dip-writenumber-race/HANDOFF.md) [正式下线门槛](../snapshot/sql/dbo/Txn_DIPOffLineScan.sql#L467)

## 不良、维修与返工

| 症状 | 首查与分流 |
| --- | --- |
| AOI NG 或人工采集后，无不良单或走错维修站 | 取板号、面别、原始设备不良描述、人工选择的不良码和提交动作。`DSSS` 自动 NG 按 `DefectCode.AOINGDesc` 映射，人工采集与 `DefectSubmit` 为不同动作。`DIPO` DIP 不良、`DCCJA` AV 不良有各自提交过程。统一用 `LotId + WorkflowDefectId` 查 `WorkflowDefect、WorkflowDefectItem`；另查 `DCDefectScan` 或 `DCStoveStationScan`、当前/目标规程。`DCCJA` 去维修优先实际下一步，缺目标才查配置路径。 [自动 NG 映射](../snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L78) [DIP 不良写入](../snapshot/sql/dbo/Txn_DCDefectScanByDipSubmit.sql#L339) [AV 不良及目标](../snapshot/sql/dbo/Txn_DCDefectScanSubmitAVNew.sql#L430) |
| 已录维修但不能确认或未回到测试 | 区分 `DCSS` 的 `SingleLotRepairSubmit/Affirm` 和 `DCAV` 的 `AssemblyRepairSubmit/Affirm`。取 `LotSN`、维修员工、换料动作和计划返回站，按 `LotId + WorkflowDefectId` 查当前未关闭缺陷、`DCRepairRecord` 及 `DCRepairMaterialChange`。`DCSS` 确认检查工作节点不良后走标准移动。`DCAV` 还有未提交输入、未选返回站、换料或维修未录及返回工作流不一致的判断，按按钮和目标分流标准/非标过站。 [SMT 维修提交](../snapshot/tables/MESTxnObjectMethod.jsonl#L496) [SMT 维修确认](../snapshot/sql/dbo/Txn_DCSMTLotRepairAffirm.sql#L133) [AV 维修确认动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L371) [AV 确认检查与移站](../snapshot/sql/dbo/Txn_DCAVAssemblyRepairAffirm.sql#L144) |
| 返工后原工单查不到该批号 | `WIPR` 按批号、返工原因、目标工作流/站与目标工单核对参数。过程的部分分支改 `Lot.MOId` 和 `MOItemLot.MOId`，再调非标过站，历史应按稳定的 `LotId` 查数据链中的原工单。`SDRK` 是标准返工入口，先核实实际按钮及脚本。 [WIPR 参数与逻辑](../logic/PC/WIPR.md) [目标检查](../snapshot/sql/dbo/Txn_WIPRework.sql#L90) [换工单](../snapshot/sql/dbo/Txn_WIPRework.sql#L178) [非标过站](../snapshot/sql/dbo/Txn_WIPRework.sql#L265) [标准返工入口](../logic/PC/SDRK.md) |
| 首件审批有记录，AOI 仍卡住或放行和预期不符 | `DCFTC` 用 `MOId` 读 `FirstToConfirm`，对 `ConfirmStuas`、确认人和确认时间。`SMTP` 在线复核独立写 `SMTOnLineVerify`；炉前、炉后 AOI A/AB 快照中的旧首件审批拦截段处于注释，其他停线或线上工具校验仍需以实际错误分支核对。 [首件状态](../snapshot/sql/dbo/Txn_FirstToConfirmSoNameScan.sql#L87) [炉前旧首件检查](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L510) [炉后旧首件检查及后续停线判断](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L265) |

## 需要升级调查时的最小证据

- 留一块失败板和同工单同面别的一块可比对的正常板，附失败时间、动作、原样错误、当前及目标规程。炉后拼板再留一次提交的完整板号组；DIP 设备再留写号、测试与下线三条调用的类型、时间和返回码。
- 首查结论应能落在一处：配置绑定或规程不足、失败校验、已产生数据但后续步骤未完成、页面查询口径不同、或现有资料缺少设备/业务记录。工单、批号与功能历史跨表时以 `LotId` 和事件 `DataChainId` 关联，避免用条码相似度归并。
