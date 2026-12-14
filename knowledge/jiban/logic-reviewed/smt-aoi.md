# SMT 炉前炉后、B 面核对与 AOI 查询

依据 2026-12-11 的 `jiban-mes-prod` / `OrBitXIZC` 只读快照。本文按产品入口、动作绑定、C# 脚本和 SQL 实际分支核对。结果说明描述源码行为，客户端部署、设备联机和生产数据结果未经运行验证。 [正式快照清单](../snapshot/manifest.json)

## DSSS 炉后目检

静态事务插件以 `DC StoveStation Scan` 为默认进入对象，另有自动检查、缺陷、清尾、标识卡和交接子对象。配置的 `SQLDoTxn` 与 `TxnParameter` 决定每个按钮绑定。内嵌脚本可跨按钮触发动作，并通过 `ReturnValue` 和返回数据集决定提示、焦点、暂存数据与是否继续。 [插件入口](../snapshot/tables/SysPlugIn.jsonl#L230) [事务对象](../snapshot/tables/MESTxnObject.jsonl#L66)

### 炉后目检 `DC StoveStation Scan`

| 动作 | 输入及处理 |
| --- | --- |
| `StoveStationScan` | `MOid, MOName, LotSN, HideList, Operator, Side, STDMakeupNumber, MakeupNumber, Remaintime`。送 `Txn_DCStoveStationScan`，刷新 `CombineList`。 |
| `SubmitKey` | 传工单、员工、面别、拼板数量、剩余时间及 `HideList`。SQL 将 `LotSN` 设为 `SUBMIT`，统一走提交路径。 |
| `BtnClear` | 同一 SQL 的重置分支，清空 `CombineList`、条码、隐藏批号列表、完成量显示，还原下一步焦点。 |
| `BtnLock` / `BtnPingban` | 对象脚本控制锁定及拼板输入，进入拼板修改态时将焦点移到 `MakeUpNumber`。 |

校验顺序涉及工单、标准/实际拼板数、有效员工、条码和重复扫描、批号状态及规程、所属工单与线体、该面别上料记录。`MOLink` 含 `AB反转` 时分别约束 A 面副条码和 B 面主条码。工具相关分支检查钢网、刮刀、复核和清洗状态，部分情况下提示复核超时、钢网 60 分钟未清洗或 12 小时更换要求。扫描先累积 `HideList` 并回刷列表，达到拼板数提示提交，未达标提交或满板后继续扫会报错。 [方法配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L147) [提交配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1144) [界面脚本](../scripts-export/MESTxnObject/66-ObjectScript.cs#L95) [提交和重置](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L131) [反转检查](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L216) [复核与工具](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L409) [拼板状态](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L697)

提交时将批号解析入暂存表，按装配和工序条件回冲并创建 `LotStepBackflush`，记录 `DCStoveStationScan`、数据链及符合条件的 `SPIItemLot`，可调用 `TxnBase_LotMove` 移站和 `TrialProduceMaterialData` 处理试投，并更新 `MOItemLot.ProductDate`。成功清回刷列表并返回扫描成功提示。 [提交写入](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L798) [数据链及移站](../snapshot/sql/dbo/Txn_DCStoveStationScan.sql#L918)

### `DC StoveStation AutoScan Before` 与 `DC StoveStation AutoScan`

两页由定时器读取配置目录的 AOI 文件。加载默认面别 A，解析 UTF-8 文本、分号字段和每块板的条码、检查状态、不良描述，记录文件创建时间。同步可启停，目录不存在提示并停用定时器。按面别调用对应隐藏按钮。全 OK 时逐板扫描，最后发 `SUBMIT`。含 NG 时解析描述并走 `BtnIsNG`，现有 C# 的 NG 分支对其余板触发的常规扫描只显式处理 A、B。处理失败时退出当前循环，成功后移入 `YD`，炉前脚本还处理已读文件同名。`BtnLock`、`BtnPingban`、`BtnStop` 控制界面状态。两页的 `BtnClear` 与 `btnPCBType` 都绑定 `Txn_AOIAutoScan`，`LoadSOP` 调 `Txn_LoadSOP` 返回 `SOP.JPG`，`OpenSOP` 和 `ShowImage` 在方法表无 SQL 绑定。 [炉前方法配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1447) [炉后方法配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L751) [炉后 B 面动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L991) [炉前文件脚本](../scripts-export/MESTxnObject/459-ObjectScript.cs#L121) [炉前 OK/NG 分流](../scripts-export/MESTxnObject/459-ObjectScript.cs#L263) [炉后 OK/NG 分流](../scripts-export/MESTxnObject/255-ObjectScript.cs#L210) [SOP 返回值](../snapshot/sql/dbo/Txn_LoadSOP.sql#L29)

| 面别与页面 | SQL 入口与主要差异 |
| --- | --- |
| 炉前 A / AB | `Txn_AOIAutoScan_before`。使用完整公共扫描参数以及 `FilePath, txtCreateTime`。校验工单、QMS 停线、批号、反转关系、用户线体、上料和工具。规程不符的一个早期报错分支由 `AND 1 = 2` 屏蔽，成功移站分支按 `SPE10000025P` 判定。 |
| 炉后 A / AB | `Txn_AOIAutoScan`。同一组参数，早期明确限制 A 或 AB，校验厂内拼板、停线、批号、工单投产量和线体上料、钢网刮刀等。其早期规程报错分支也有 `AND 1 = 2`，成功路径的数据链与移站使用 `SPE10000019B`。 |
| 炉前 B | `Txn_AOIAutoScanBSide_before`。公共扫描参数到 `PathWay`。面别非 B 立即返回 `-1`。有从 SPI 规程 `SPE100000262` 先移站再读取 `Lot` 的分支，随后检查炉前 `SPE10000025P`。提交结尾按工单及面别 `COUNT(FrameQnty)` 给出完成量。 |
| 炉后 B | `Txn_AOIAutoScanBSide`。公共扫描参数到 `PathWay`。面别非 B 提前以 `0` 返回且清空返回消息。批次循环按批号、面别、规程检查 `DCBotMinScan`，已记录板不再写入、不移站或增加 B 面耗用，成功消息附跳过清单。最终 `FinishQty` 按当前工单、面别，把同一 `LotSN` 的 `MAX(FrameQnty)` 相加。 |

公共扫描参数为 `MOid, MOName, LotSN, HideList, Operator, Side, STDMakeupNumber, MakeupNumber, Remaintime, IsMakeupNumber, PCBType, WorkcenterName, PathWay`。两组 SQL 以 `CombineList/HideList` 表示拼板暂存，返回警示图、`ReturnValue`、完成量与剩余时间。无工单或有效员工、板数不足、工单未释放、停线、无有效批号/不属工单、超工单量、无相应上料等分别按分支拒绝和回刷。反转工单的扫码规则还依赖面别及条码类别。炉前和炉后 A / AB 的旧首件审批拦截段在快照中处于注释状态。 [炉前首件审批段](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L510) [炉后首件审批段](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L265) [炉前校验](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L322) [炉前规程分支](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L848) [炉后校验](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L140) [炉后规程分支](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L436) [炉前 B 入口](../snapshot/sql/dbo/Txn_AOIAutoScanBSide_before.sql#L88) [炉前 B SPI 路径](../snapshot/sql/dbo/Txn_AOIAutoScanBSide_before.sql#L310) [炉前 B 完成量](../snapshot/sql/dbo/Txn_AOIAutoScanBSide_before.sql#L915) [炉后 B 入口](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L123) [炉后 B 去重](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L841) [炉后 B 完成量](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L944)

- A / AB 成功提交按工序和条件执行回冲、记 `LotStepBackflush`、`DCStoveStationScan`，维护数据链及 SPI 关联，移站与更新 `MOItemLot.ProductDate`，写入 `AOIUploadData`。回冲失败有记录 `AOIUploadError` 的分支。两页使用各自规程和线体过滤统计完成量，再调用缺料预警。 [炉前回冲与失败记录](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L2064) [炉前移站](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L2286) [炉前 AOI 上传](../snapshot/sql/dbo/Txn_AOIAutoScan_before.sql#L2480) [炉后回冲与失败记录](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L1046) [炉后移站](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L1193) [炉后 AOI 上传](../snapshot/sql/dbo/Txn_AOIAutoScan.sql#L1291)
- B 面提交先调用 `SMTBackflushDoMethodNew`，之后遍历批号，按有效规程建立数据链、移站并写 `DCBotMinScan`，对应场景更新 `PCBOnSMT.BUsedQty` 与 `MOItemLot.ProductDate`。炉后 B 的去重检查落在批次回冲调用之后。炉后 B 的 `MOLink` 关联分支允许只记 B 面而等 A 面完成移站，是否实际移站看 `TxnBase_LotMove` 调用条件与批号日志。 [炉前 B 回冲与处理](../snapshot/sql/dbo/Txn_AOIAutoScanBSide_before.sql#L681) [炉后 B 回冲](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L739) [炉后 B 移站与写入](../snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L850)
- 自动 NG 的 `BtnIsNG` 输入 `MOId, MOName, Operator, LotSN, DefectLocation, DefectCode, HideInfo, Side`。`Txn_AOIDefectAutoSubmit` 将 `HideInfo` 拆为不良位置和设备描述，按 `DefectCode.AOINGDesc` 映射不良代码。无有效工单、员工、批号、规程或描述时报错。符合工位和装配分支时先回冲，随后创建或延用缺陷上下文，写入 `WorkflowDefect`、`WorkflowDefectItem`、`DCStoveStationScan`，维护 WIP 数据链、移站、更新时间，返回清空字段和成功码。 [自动 NG 解析](../snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L78) [自动 NG 回冲](../snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L286) [自动 NG 写入](../snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L325) [自动 NG 完成](../snapshot/sql/dbo/Txn_AOIDefectAutoSubmit.sql#L409)

### 炉后不良采集 `DC StoveStation DefectScan`

- `DefaultScanShow` 从目检页继承工单、产品、线体、数量、员工和面别，`DefectScanShow` 传当前页工单、员工、条码和面别。两者用 `Txn_DCStoveStationDefectShow` 初始化输入或读取有效批号和其不良上下文，校验员工及规程后提示继续录入。 [方法配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L148) [初始化与查询](../snapshot/sql/dbo/Txn_DCStoveStationDefectShow.sql#L79)
- `DefectScan` 在上述输入之外传 `DefectLocation, DefectCode, HideInfo`，用 `Txn_DCStoveStationDefectScan` 校验位置、不良代码、工单、批号和规程，将结果返回给 `LotInfo` 和隐藏列表。页面的 `DefectClear` 绑这个过程并只传工单参数，正式 SQL 中专用清除分支判断的是 `OffLineDefectClear`，这两个动作名当前不同，需结合客户端实参确认界面清除行为。 [采集动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L150) [清除判断](../snapshot/sql/dbo/Txn_DCStoveStationDefectScan.sql#L65) [缺陷校验和输出](../snapshot/sql/dbo/Txn_DCStoveStationDefectScan.sql#L211)
- `DefectSubmit` 提交 `MOId, MOName, Operator, LotSN, HideInfo, Side`。过程再校验员工、批号、规程和用户/资源所在线体，按条件回冲和写入 `WorkflowDefect/WorkflowDefectItem`、`DCDefectScan` 及 `DCStoveStationScan`，更新数据链并调用移站。成功回刷 `LotInfo` 并清空不良输入。 [提交动作](../snapshot/tables/MESTxnObjectMethod.jsonl#L151) [提交校验](../snapshot/sql/dbo/Txn_DCStoveStationDefectSubmit.sql#L87) [提交写入](../snapshot/sql/dbo/Txn_DCStoveStationDefectSubmit.sql#L229) [移站](../snapshot/sql/dbo/Txn_DCStoveStationDefectSubmit.sql#L356)

### 拼版不良采集 `Panel Defect Collect`

| 动作 | 内部行为 |
| --- | --- |
| `GetSNInfo(Operator, LotSN)` | 校验人员与批号，按批号所在规程从 `Specification_DefectCode`、`DefectCode` 回填可选不良项与数量，回刷 `DefectList`。 |
| `DefectScan(LotSN, DefectCodeName, DefectQty, NGListStr)` | 解析暂存明细，检查不良代码非空、输入量大于零和累计不良不超过批号当前数量，合并同代码数量并回刷。 |
| `Submit(Operator, LotSN, NGListStr)` | 拒绝空明细。拆分明细后舍弃非正数，按 `WS00` 区分 `BadQty` 与其余不良量，写 `WorkflowDefect` 和 `WorkflowDefectItem`，从 `Lot.Qty` 扣减并设置 `DefectQty`、`BadQty`。成功清列表和条码。 |
| `RevokeEntry` / `RevokeEntrySubmit(RLotSN)` | C# 打开撤销输入并触发 SQL。空条码、无不良记录或批号已在 `DIPFGLotSN` 装真空时拒绝撤销，成功删除匹配缺陷明细和缺陷主记录，将 `Lot.Qty` 恢复为 `OriginalQty` 并清零不良量。 |

撤销两动作已在正式快照方法表确认。 [采集配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1442) [撤销配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1483) [撤销脚本](../scripts-export/MESTxnObject/456-ObjectScript.cs#L106) [条码初始化](../snapshot/sql/dbo/Txn_PanelDefectCollect.sql#L66) [暂存](../snapshot/sql/dbo/Txn_PanelDefectCollect.sql#L125) [提交](../snapshot/sql/dbo/Txn_PanelDefectCollect.sql#L217) [撤销](../snapshot/sql/dbo/Txn_PanelDefectCollect.sql#L289)

### 普通清尾与二手 IC 清尾

- `DC MOClearTail` 的 `StoveStationScan` 将工单、批号、面别、人员、拼板参数和 `IsClearTail` 传给 `Txn_DCMOClearTail`，`BtnClear` 也绑定此过程。正式 SQL 在所有业务分支前直接返回 `工单清尾暂时停用` 和 `-1`。其后的工具、回冲、批号记录和移站代码当前不可达。 [普通清尾配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L858) [停用判断](../snapshot/sql/dbo/Txn_DCMOClearTail.sql#L50)
- `DC MOClearTailSecondHandIC` 的扫描入参为 `MOId, MOName, Operator, Side, LotSN, SecondHandICSN`，用 `Txn_DCMOClearTailSecondHandIC`。`BtnClear` 清条码、二手 IC 和回刷显示。扫描要求有效工单、员工、A/B 面和本工单的可用批号。填了二手 IC 条码时，代码只检查 `Lot` 有对应条码。`DCMOClearTailRecord` 已有同批号未取消行即拒绝，成功仅写入清尾记录，记录产品、线别、面别、二手 IC、操作员信息并返回清空字段和成功图标。异常写 `SqlProcedureIssueLog`。 [二手 IC 清尾配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1459) [输入校验](../snapshot/sql/dbo/Txn_DCMOClearTailSecondHandIC.sql#L46) [二手 IC 检查和记录](../snapshot/sql/dbo/Txn_DCMOClearTailSecondHandIC.sql#L128)

### `SMTPrdRemarkSnPrint` 与 `SMTPrdRemarkSnRevoke`

- `SMTPrdScaning(WorkCenterName, Moname, Operator)` 检查工单和员工，返回产品、订单及按状态累计的历史装板量，提示输入装板量。`SmtMarkLabelPrinter` 的业务字段为工单、装板量、SMT 线体、员工和产品状态 `SoNtype`。过程检查线体与正数量，调用 `Txn_ApplyDeliveryLotSN` 生成条码，写 `SmtProductionMark` 的工单、产品、状态、条码和装板数量，按 `DSSS` 分支输出标签所需字段，配置使用 `SMTMarkCard.mrz`。 [扫描和打印配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1325) [扫描输出](../snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L175) [打印校验](../snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L219) [写入和标签](../snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L281)
- `ExportToExcel` 走同一个 SQL 的导出分支，直接读取 `SmtProductionMark` 并按创建时间排序，导出线体、订单号、工单号、条码、装板数量和人员等字段。`RevokeBtn` 在打印页存在按工单的配置，专用撤销子页还可传 `LotSN, Operator, Moname`。撤销动作核对员工及工单/箱条码，复制历史到 `SmtProductionMarkRevoke`，原记录 `QtyOfBox` 置零，未找到或已失效均返回提示。 [打印页撤销](../snapshot/tables/MESTxnObjectMethod.jsonl#L1441) [专用撤销配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1425) [撤销 SQL](../snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L66) [导出 SQL](../snapshot/sql/dbo/PDA_SMTProductRemarkSn_DoMethod.sql#L164)

### 交接登记与查询

- `DC StoveStationScoreEntry` 的 `DataEntry` 接收 `Workcentername, ShiftName, Moname, CurrRsultQty, MoveOperator, RECOperator, MovetoDip, Side`。工单、线体、班次、面别、交接与接收工号有前置检查。按工单和面别累计实绩及转板量，超过工单剩余量时回报错误。成功写 `DailyResult` 后组装历史行写 `DCStoveStationHistory`，回刷 `Info`，并返回登记成功与清空输入。`ShowMessage1` 与 `MonameShow` 同过程，分别返回当前时间及工单产品、需求/已完/剩余数量。通用校验在这两个分支之前。 [登记配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1338) [前置与辅助动作](../snapshot/sql/dbo/Txn_DCStoveStationScoreDoMethod.sql#L45) [累计校验](../snapshot/sql/dbo/Txn_DCStoveStationScoreDoMethod.sql#L147) [实绩写入](../snapshot/sql/dbo/Txn_DCStoveStationScoreDoMethod.sql#L209) [历史写入和输出](../snapshot/sql/dbo/Txn_DCStoveStationScoreDoMethod.sql#L285)
- `DC StoveStationScoreEntryCheck` 的 `CheckBtn`、`OutputAll` 只传 `MOName`。过程以工单后十位检查历史存在，再按补齐为十二位的工单读取 `DCStoveStationHistory`，返回时间倒序的班别、订单、产品、面别、实绩、累计、转板和交接人员。`CheckBtn` 回刷 `Check_List`。`OutputAll` 还会在末尾返回一次同结构结果用于导出。 [查询配置](../snapshot/tables/MESTxnObjectMethod.jsonl#L1349) [查询 SQL](../snapshot/sql/dbo/Txn_DCStoveStationCheckDoMethod.sql#L31)

## CKPCB B 面工单核对

`SMT CheckPCB` 只有扫描核对 `ScanVerify(WorkOrder, CartNo, BoardBarcode)`。`PDA_PcbSideCheck` 逐项拒绝空工单、车号或 PCB 条码，之后在 `SmtProductionMark` 以 `MOName + LotSN` 匹配工单和车号，并要求标识卡状态为“待A面”。从记录取工单与线别。PCB 条码与 `DCBotMinScan` 工单归属的核验段在快照中被注释，重复核验检查仍执行，以 `BoardBarcodeB` 已有通过且有效的记录为拒绝条件。 [插件配置](../snapshot/tables/SysPlugIn.jsonl#L1370) [扫描方法](../snapshot/tables/MobileObjectMethod.jsonl#L922) [前置检查和标识卡匹配](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L39) [条码核验及去重](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L89)

通过后写 `PcbSideCheck`，含 B 面工单、车号、板条码、核验结果、人员和线别，`IsConfirmed=0` 留给后续确认。过程构造并打印品质复核消息，消息发送调用仍在注释内。返回 `核验通过，记录已保存`、`0`。未知方法和校验失败返回 `-1`，运行异常记录于 `SqlProcedureIssueLog`。 [写入](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L124) [输出和异常](../snapshot/sql/dbo/PDA_PcbSideCheck.sql#L163)

## AOIQ AOI 数据查询

查询元对象 `AOIDataQuery` 的三个按钮在正式快照各自绑定独立过程。 [插件入口](../snapshot/tables/SysPlugIn.jsonl#L704)

| 命令内动作 | 参数 | 实际过滤、计算及输出 |
| --- | --- | --- |
| `btnQuey` | `LineNum, MoName, FromDate, ToDate` | `AOIUploadQueryDoMethod` 从 `AOIUploadData` 读取 PCB/PCBA、路径、工单、PCB 类型、线别、检测状态、描述、检测/创建日期和备注。线别、工单是精确匹配，起始日含当天，结束日用次日零点作排他上界，各条件可省略。SQL 返回数据集和 `0`。 [动作](../snapshot/tables/SysMetadataMethod.jsonl#L643) [查询](../snapshot/sql/dbo/AOIUploadQueryDoMethod.sql#L52) |
| `CovQuey` | `CreateDate, MONames, WorkingTime, WorkcenterName` | `SMTCoverQueryDoMethod` 要求日期和该日期窗口内存在 `SMTOnLineVerify` 数据。以当日 `LotOnSMT` 连接品质复核、工单、线体、产品，按工单与线体条件筛选。按日期、线体、工单、产品、复核时间分组比较已上线与已核对数量，输出时间、白/夜班、工单、产品和 `True/false`。班别计算实际以 SQL 运行当天 07:30 到 19:30 为白班窗口，查历史日期时不能假定使用查询日划分。 [动作](../snapshot/tables/SysMetadataMethod.jsonl#L946) [前置条件及关联](../snapshot/sql/dbo/SMTCoverQueryDoMethod.sql#L49) [聚合及班别](../snapshot/sql/dbo/SMTCoverQueryDoMethod.sql#L90) |
| `HandQuery` | `CreateDate, MOName, Side, ScanProductName` | `HandPasteQueryDoMethod` 要求日期、工单、产品名至少填写其一。填写产品名时用模糊匹配先取批号，再回取相同批号记录及可选工单过滤，随后将同批号的前 50 个料号聚合为逗号串。未填产品名时按可选工单查询后同样聚合。返回日期、工单、面别、料号集合、批号、单板用量、手贴量和员工。当前生效查询未使用传入日期和面别作筛选，日期仍参与输入必填条件判断。 [动作](../snapshot/tables/SysMetadataMethod.jsonl#L955) [输入校验](../snapshot/sql/dbo/HandPasteQueryDoMethod.sql#L34) [有料号分支](../snapshot/sql/dbo/HandPasteQueryDoMethod.sql#L68) [无料号分支](../snapshot/sql/dbo/HandPasteQueryDoMethod.sql#L109) |
