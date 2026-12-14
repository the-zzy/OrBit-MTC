# 锡膏、辅料与设备功能的操作逻辑

依据基板 MES 正式库 2026-12-11 快照。本文记录插件配置、C# 事件和存储过程所执行的分支。行号对应快照中的 JSONL、单独提取的 C# 文件或 SQL 正文。现场操作与打印设备未实测。 [采集清单](../snapshot/manifest.json)

## AGUA · 锡膏搅拌

入口绑定静态事务 `AccessoryStir`，启用对象脚本。线别值列表从 `Workcenter` 联查站点，仅显示固定站点 `SIT100000005` 下启用的线别。搅拌员工值列表按人员编号连接 `UserCode` 的人员配置，返回编号、姓名、描述和职位。员工输入 `StirScanOperator` 配置触发 `MyButtonName`，其过程按 `PersonInfo.PersonNumber` 取记录，返回 `ScanOperator`、`StirPersonName` 等字段，设置 `I_ExceptionFieldName=AccessoryBarcodeScan` 并返回 `0`。该过程查询不到人时结果集为空，启用状态在实际搅拌提交时检查。 [插件](../snapshot/tables/SysPlugIn.jsonl#L879) · [控件](../snapshot/tables/MESTxnObjectParameter.jsonl#L3783) · [按钮](../snapshot/tables/MESTxnObjectMethod.jsonl#L1008) · [线别值列表](../snapshot/sql/dbo/SMTWorkcenter_ViewList.sql#L17) · [人员值列表](../snapshot/sql/dbo/AccessoryAtirPersonInfo_ViewWindowWithRev.sql#L29) · [扫员工过程](../snapshot/sql/dbo/Txn_ScanOperatorStirScanOperator.sql#L23)

### 扫条码

1. C# 的 `ScriptLoad` 初始化 `LotInfo` 网格，列为序号、辅料条码、工号、领用时间，绑定面板缩放。通用按钮前置事件返回 `true`。条码控件绑定 `MyButton`，该按钮的 `ButtonClick` 调用 `DataMethod`。脚本把条码、线别名称、工号以及当前登录用户、命令、资源传给 `Txn_AccessoryStirDoMethod`，从首行读取过程返回值和输出消息。捕获到异常时保留默认 `-1` 并显示异常消息。 [控件绑定](../snapshot/tables/MESTxnObjectParameter.jsonl#L3784) · [初始化与缩放](../scripts-export/MESTxnObject/338-ObjectScript.cs#L46) · [按钮事件](../scripts-export/MESTxnObject/338-ObjectScript.cs#L121) · [执行过程](../scripts-export/MESTxnObject/338-ObjectScript.cs#L308)
2. SQL 先按名称找线别。工号为空、人员不存在或未启用都返回 `-2`。线别未选或不存在、条码为空、找不到同条码且 `IsCancel=0` 的出冰箱记录，均返回 `-1` 并给出相应消息。取出冰箱时间时没有排序。时间晚于当前时间减 4 小时报“锡膏出冰箱未超过4个小时，不允许搅拌”。 [校验和固定门槛](../snapshot/sql/dbo/Txn_AccessoryStirDoMethod.sql#L37)
3. 按条码从 `WW_RMInventory` 取品号，经 `Product`、`ProductRoot` 和 `RemoveZero` 将品号与 `UserCode` 的解冻规则匹配。出冰箱超过 `2880` 分钟，或未达到配置小时数乘以 60，返回 `-1`。规则未匹配得到 NULL 时，配置小时这一比较不会触发。过程计算了同料号未用、未取消的最早出冰箱条码，`NextOne=1` 时用 `TOP 2` 赋值，校验扫描条码是否等于候选的代码已被注释。脚本也没有传 `NextOne`。 [解冻与候选](../snapshot/sql/dbo/Txn_AccessoryStirDoMethod.sql#L101)
4. 若线别已有未取消、未回瓶领用记录，同时找不到该线别 `ReplaceNewFlag=0` 的车间空瓶回收记录，报“线体有空瓶未回收”并返回 `-1`。已有未取消的同条码搅拌记录也返回 `-1`。通过后申请主键，向 `AccessoryStir` 插入条码、料号、线别、操作工号、资源、登录用户和当前时间，`BottleIsReturn=0`，返回 `0` 和“成功搅拌”。更新出冰箱使用标志、消费空瓶回收记录的两段 SQL 均处于注释中。 [空瓶、重复及落库](../snapshot/sql/dbo/Txn_AccessoryStirDoMethod.sql#L165)
5. 界面收到 `-2` 时清空并聚焦 `ScanOperator`，收到 `-1` 时清空并聚焦批号框。两者都显示 NG 图、左箭头和消息框。收到 `0` 后才按会话内列表检查重复，唯一条码加入网格，时间使用客户端当前时间，按四位序号倒序显示，加 OK 图、右箭头和 SQL 消息并继续扫条码。会话内重复提示先清空条码再取其值，提示可能显示空条码。复位事件未清空本地列表。 [界面结果](../scripts-export/MESTxnObject/338-ObjectScript.cs#L135) · [复位](../scripts-export/MESTxnObject/338-ObjectScript.cs#L302)

## AGUE · 锡膏领用

`SysParameter` 对该插件参数配置两个页签，按 `ParameterValueEx` 顺序是搅拌 `AccessoryStir`、领用 `AccessoryGetUse`。搅拌页执行上文的同一个对象脚本和 SQL。领用页的线别值列表左联 `Workcenter`、`Site`，返回线别名、描述、站点和 `Location`，过程没有站点或启用过滤。领用员工列表按 `UserCode` 人员配置与 `PersonInfo` 联查。扫员工触发 `MyButtonName`，按 `StockScanOperator` 查询人员，返回 `ScanOperator` 和 `StockPersonName` 等列，设置下一个字段为 `AccessoryBarcodeScan` 并返回 `0`。正式领用过程另验人员启用。 [插件](../snapshot/tables/SysPlugIn.jsonl#L358) · [两页映射](../snapshot/tables/SysParameter.jsonl#L301) · [线别](../snapshot/sql/dbo/Workcenter_ViewList.sql#L17) · [人员列表](../snapshot/sql/dbo/AccessoryGetUsePersonInfo_ViewWindowWithRev.sql#L29) · [扫员工](../snapshot/sql/dbo/Txn_ScanOperatorStockScanOperator.sql#L23)

### 扫条码并领用

1. 领用页的 `ScriptLoad` 初始化同样的扫描历史网格。条码控件绑 `MyButton`，该按钮通过 `DataMethod` 将条码、线别名称、工号、当前用户、命令及资源传给 `Txn_AccessoryGetUseDoMethod`。脚本从首行读过程返回值及输出消息。SQL 或取结果异常映射为默认 `-1`。 [条码控件](../snapshot/tables/MESTxnObjectParameter.jsonl#L1377) · [C# 初始化](../scripts-export/MESTxnObject/146-ObjectScript.cs#L46) · [按钮](../scripts-export/MESTxnObject/146-ObjectScript.cs#L131) · [执行过程](../scripts-export/MESTxnObject/146-ObjectScript.cs#L303)
2. SQL 校验工号、启用人员、线别、批号及未取消的出冰箱记录，工号类返回 `-2`，其余返回 `-1`。查不到 `WW_RMInventory` 同条码且 `LotStatus='1'` 的记录时返回“在库存表中不存在”。取最近一次未取消的出冰箱时间，固定 4 小时起步，再校验最长 `2880` 分钟和品号解冻配置小时数。读取用于计算品号的库存行时按条码 `TOP 1`，这条读取本身没有库存状态和排序条件。 [人员、库存及解冻](../snapshot/sql/dbo/Txn_AccessoryGetUseDoMethod.sql#L39)
3. 从同料号、未取消且未使用的出冰箱记录按出冰箱时间升序取候选，脚本未传 `NextOne`，走默认首瓶；两个条码去首尾空格后不等，返回 `-1` 并提示先用候选瓶。随后检查线别未回瓶与可用回收记录、同条码未取消的搅拌记录，以及同条码未取消的领用记录，分别可能返回“有空瓶未回收”“未搅拌”“已经领用”。 [候选、回收与搅拌](../snapshot/sql/dbo/Txn_AccessoryGetUseDoMethod.sql#L149)
4. 通过后向 `AccessoryGetUse` 插入条码、料号、线别、工号、资源和用户，`BottleIsReturn=0`。把同条码尚未使用的出冰箱记录标成 `IsUsed=1`，此更新条件没有 `IsCancel`。再把当前线别最小主键、`ReplaceNewFlag=0` 的回收记录标记为已换新。返回 `0` 和“成功领用”。过程正文未包显式事务。 [三段写入及返回](../snapshot/sql/dbo/Txn_AccessoryGetUseDoMethod.sql#L206)
5. 界面收到 `-2` 或 `-1` 时显示 NG 和错误，分别清空工号或条码并回焦。收到 `0` 后先把条码保存到隐藏字段 `LotSN`，再做会话内去重，唯一条码加入网格，显示 OK 并执行 `RunMethod("LabelPrint")`。因此本地去重只控制展示和打印，发生在 SQL 之后。 [错误及成功分支](../scripts-export/MESTxnObject/146-ObjectScript.cs#L135) · [自动打印](../scripts-export/MESTxnObject/146-ObjectScript.cs#L212)

### 打印领用标签

配置把 `LotSN` 传给 `Txn_SolderPasteLabelPrintDoMethod`，模板为 `SolderPasteLabel.mrt`。SQL 沿 `WW_RMInventory.OriginalLotSN` 回溯原始批次，先从 `VendorDeliveryItemLot` 取收货时间，缺失则用库存创建时间。有效期按收货加 6 个月计算，回温取出冰箱时间，搅拌固定 3 分钟，开封取领用时间，失效取开封加一天。查询返回拆成数字字段的标签数据、`0` 和成功消息。出冰箱和领用时间查询没有取消标志或时间排序过滤，缺少来源记录时相应日期字段可为 NULL。 [打印绑定](../snapshot/tables/MESTxnObjectMethod.jsonl#L1317) · [数据来源与返回](../snapshot/sql/dbo/Txn_SolderPasteLabelPrintDoMethod.sql#L28)

## AYCD · 辅料管控明细

查询元对象为 `AccessoryControlDetailsQuery`，按钮分别调用下列过程。综合明细、退回明细、历史上线读条码、料号、线别和起止日期。线别值列表返回 SMT 或 AI 站点的工作中心，过滤名称包含“复制”或 `BAK` 的记录。 [入口配置](../snapshot/tables/SysPlugIn.jsonl#L365) · [元对象](../snapshot/tables/SysMetadata.jsonl#L433) · [控件](../snapshot/tables/SysMetadataQuery.jsonl#L772) · [线别值列表](../snapshot/sql/dbo/WorkcenterSMT_ViewList.sql#L17)

除搅拌查询外，下表其余过程将当前 SQL Server 机器名和 `SysParameter` 中 `[Report Server]` 配置比较。不等时返回 `-1`，提示去报表服务器。如果配置子查询给出 NULL，比较结果为未知，不会进入拒绝分支。正常查询返回 `0`，业务表只读，历史上线过程会写入会话临时表。 [报表机判断示例](../snapshot/sql/dbo/PickingOutStorageDetailsQueryDoMethod.sql#L38) · [搅拌参数判断](../snapshot/sql/dbo/Query_AccessoryStirDoMethod.sql#L32)

| 按钮 | 实际查询和返回 | 源码 |
| --- | --- | --- |
| `Refresh` 领料 | 读取未取消的 `AccessoryPickingOutStorage`，按批号关联未取消的仓库空瓶回收，返回条码、品号、领料人和时间、回收人和时间。正常时还返回耗时秒数。 | [过程](../snapshot/sql/dbo/PickingOutStorageDetailsQueryDoMethod.sql#L44) |
| `Refresh1` 出冰箱 | 读取未取消的 `AccessoryOutRefrigerator`，内联产品根、产品与人员，返回大写条码、去前导零品号、姓名和出冰箱时间。 | [过程](../snapshot/sql/dbo/__15795c5e4cfc7583079fba9b.sql#L38) |
| `Refresh2` 入冰箱 | 读取未取消的 `AccessoryInRefrigerator`，返回大写条码、去前导零品号、姓名和入冰箱时间。 | [过程](../snapshot/sql/dbo/InRefrigeratorDetailsQueryDoMethod.sql#L38) |
| `Refresh3` 领用 | 读取未取消的 `AccessoryGetUse`，联查线别、领取人和领用时间，按条码左联未取消的车间空瓶回收记录。 | [过程](../snapshot/sql/dbo/GetUseDetailsQueryDoMethod.sql#L40) |
| `Refresh5` 仓库空瓶 | 读取未取消的 `AccessoryEmptyBottleRecovery`，返回大写条码、去前导零品号、姓名和回收时间。 | [过程](../snapshot/sql/dbo/EmptyBottleRecoveryDetailsQueryDoMethod.sql#L38) |
| `Refresh6` 退回 | 读取未取消的 `AccessoryBackspace`，返回大写条码、去前导零品号、线别、退回人和时间。 | [过程](../snapshot/sql/dbo/BackspaceDetailsQueryDoMethod.sql#L39) |
| `Refresh7` 车间空瓶 | 读取未取消的 `AccessoryPlantEmptyRecoveryBottle`，返回大写条码、原产品根品号、人员和回收时间。 | [过程](../snapshot/sql/dbo/PlantEmptyRecoveryBottleQueryDoMethod.sql#L39) |
| `Refresh8` 辅料综合明细 | 一支从 `StockListItemLot` 取领料流水并关联入冰箱、出冰箱、产线领用、车间和仓库回收，日期按领料时间。另一支取未取消的领用记录中没有同条码领料流水的行，日期按领用时间，领料人及时间为 NULL。按条码、品号、线别、开始日和结束日次日零点可选筛选，两支都限于配置品号组，使用 `UNION` 合并。第二支的入、出冰箱“操作员”列取工号。 | [第一支](../snapshot/sql/dbo/AccessariesMaterialDetailDoMethod.sql#L110) · [补充支](../snapshot/sql/dbo/AccessariesMaterialDetailDoMethod.sql#L174) |
| `AccessoryBackspace` 锡膏退回明细 | 从未取消的退回记录取退回线别、退回人、时间，显示入冰箱、两组出冰箱与领用、两处回收。按 `IsCancel=1`、`0` 分别对应显示“首次”“二次”出冰箱和领用；过程未用排序判定先后。日期按退回记录，开始日包含、结束日次日零点排除。 | [返回与关联](../snapshot/sql/dbo/AccessoryBackspaceDetailDoMethod.sql#L54) · [日期及线别筛选](../snapshot/sql/dbo/AccessoryBackspaceDetailDoMethod.sql#L117) |
| `HisUpLine` 历史上线 | 将 `AccessoryFeeding` 的“锡膏上线”和 `AccessoryUpline` 的上线类别文字汇入 `#TempHisUpLine`。联查产品、工单、员工、线别和供应商，按日期、条码、品号、线别筛选。`IsCancel=0` 条件在两支都被注释，返回“是否取消”列。结果还含供应商、生产周期、批次、工单、销售单、操作人和上线时间。 | [两支写临时表](../snapshot/sql/dbo/FeedingDetailsDefaultQueryDoMethod.sql#L73) · [返回列](../snapshot/sql/dbo/FeedingDetailsDefaultQueryDoMethod.sql#L130) |
| `QueryAccessoryStir` 搅拌 | 输入搅拌批号与起止时间，三项均空时提示条件并返回 `-1`。非空时按条码相等、创建时间严格大于起点且小于终点加一天筛选。返回线别、品号、条码、工号、搅拌时间及领用状态；同条码任一领用行可标注“已领用”，两侧都没有取消状态筛选。 | [过滤及输出](../snapshot/sql/dbo/Query_AccessoryStirDoMethod.sql#L23) |

## ASTH · 设备类别

根对象 `AssetHead` 下配置 `AssetTypeObject`、`AssetDetail`、`AssetDetailModify`，其中 `AssetDetail` 下有 `AssetCheck`、`AgingCabinetLoad`。六个对象均使用配置的 SQL，未启用内嵌脚本。 [入口](../snapshot/tables/SysPlugIn.jsonl#L652) · [类别及项目](../snapshot/tables/SysMetadata.jsonl#L684) · [明细](../snapshot/tables/SysMetadata.jsonl#L662) · [点检及无类别明细](../snapshot/tables/SysMetadata.jsonl#L691) · [负载](../snapshot/tables/SysMetadata.jsonl#L1508)

| 对象与动作 | 处理、异常、写入与返回 | 源码 |
| --- | --- | --- |
| 类别 · 列表与详情 | 树按 `I_PKId` 可查单个类别，否则返回全部，左联部门。详情按类别主键内联部门，返回类别名称、编码、部门、类别 ID、微信字段和取消标志。查询正常返回 `0`。 | [列表](../snapshot/sql/dbo/AssetHeadTreeView.sql#L31) · [详情](../snapshot/sql/dbo/AssetHeadMainView.sql#L21) |
| 类别 · 保存 | 缺主键返回 `-1`。新增获取最大类别编码转整数加一，空库用 `1000000001` 作加一前基数，写入名称、部门、类别 ID、微信和取消字段，置 `I_IsNewRow=1`。更新可按传入编码改原记录。依 `iscancel` 将直属设备明细的 `IsKeeupCheck` 置 0 或 1。字段有变化写修改历史，返回 `0`。 | [保存](../snapshot/sql/dbo/AssetHeadSaveData.sql#L69) |
| 类别 · 删除 | 读取原记录供审计。若设备明细或类别检查项目仍引用此类别，返回 `-1` 并提示已存在明细。否则物理删除 `AssetHead`，写修改历史。 | [删除](../snapshot/sql/dbo/AssetHeadDeleteData.sql#L32) |
| 检查项目 · 列表与详情 | 树先按类别父键查，否则按本记录主键查，两者皆空列全部。返回项目 ID、类别 ID、值、频次、名称、上下限、单位和创建时间。详情按项目主键取记录。 | [列表](../snapshot/sql/dbo/AssetTypeObjectTreeView.sql#L32) · [详情](../snapshot/sql/dbo/AssetTypeObjectMainView.sql#L21) |
| 检查项目 · 保存、删除 | 缺主键、`LEN(Value)<>5` 或首字符与 `typecode` 不符均返回 `-1`。正常写入 `AssetTypeObject`，字段包括父类别、值、项目名、频次、单位、上下限；新增置 `I_IsNewRow=1`，有变化写修改历史。删除按项目 ID 物理删除并写历史。频次值列表固定 `D/W/M/Q/Y`，依次为日点检、周/月/季/年保养。 | [保存](../snapshot/sql/dbo/AssetTypeObjectSaveData.sql#L69) · [删除](../snapshot/sql/dbo/AssetTypeObjectDeleteData.sql#L32) · [频次](../snapshot/sql/dbo/AssetObjecttype_ViewList.sql#L17) |
| 设备明细 · 列表与详情 | 常用树有 `I_PKId` 时实际按 `AssetheadId` 匹配该值，次选父键，均空时列所有 `Activer=1` 的资产，并带部门。修改视图有主键则按 `AssetDetailID` 取完整行，否则列 `AssetHeadid` 为空的行。两者的详情共用 `AssetDetailMainView`，按设备 ID 取资产资料，左联类别和部门。 | [明细列表](../snapshot/sql/dbo/AssetDetailTreeView.sql#L31) · [修改列表](../snapshot/sql/dbo/AssetDetailModifyTreeView.sql#L31) · [详情](../snapshot/sql/dbo/AssetDetailMainView.sql#L21) |
| 设备明细 · 保存 | 缺主键返回 `-1`。由部门查工厂与公司名，类别文字为空时按父类别取值。新增以父键作类别、资产设为有效；更新按输入类别 ID、资产号、公司、部门、保管人、成本中心、工作中心、位置、描述等更新已有行。类别为“老化柜”时走下文负载生成；生成返回非零且消息不含“跳过生成”则向上返回 `-1`，正常返回 `0`。 | [输入补全、写入和异常](../snapshot/sql/dbo/AssetDetailSaveData.sql#L71) |
| 设备明细 · 删除 | 仅 `AssetDetailModify` 配置删除过程。该过程读取原记录、按设备主键物理删除 `AssetDetail` 并写修改历史。常用 `AssetDetail` 页未绑定删除。 | [绑定](../snapshot/tables/SysMetadata.jsonl#L692) · [删除](../snapshot/sql/dbo/AssetDetailDeleteData.sql#L32) |
| 点检 · 列表、详情、删除 | 树优先按设备父键，其次按点检主键查，均空列点检表全部。前两支内联检查项目，显示资产号、点检年月、项目名、`D01–D31`，详情按点检主键取记录。删除读取原值并物理删除 `AssetCheck` 后写修改历史。当前元对象没有保存绑定。 | [绑定](../snapshot/tables/SysMetadata.jsonl#L691) · [列表](../snapshot/sql/dbo/AssetCheckTreeView.sql#L30) · [详情](../snapshot/sql/dbo/AssetCheckMainView.sql#L21) · [删除](../snapshot/sql/dbo/AssetCheckDeleteData.sql#L32) |
| 负载 · 列表、详情、手工保存和删除 | 树按设备明细父键读未取消负载，按序号排序并返回负载编码和修改时间。详情按负载主键读未取消档案。手工保存直接返回 `-1`，要求在保存老化柜时自动生成。删除也直接返回 `-1`，要求联系管理员。四个过程在 SQL 异常中写 `SqlProcedureIssueLog` 并返回 `-1`。 | [列表](../snapshot/sql/dbo/AgingCabinetLoadTreeView.sql#L25) · [详情](../snapshot/sql/dbo/AgingCabinetLoadMainView.sql#L22) · [保存限制](../snapshot/sql/dbo/AgingCabinetLoadSaveData.sql#L28) · [删除限制](../snapshot/sql/dbo/AgingCabinetLoadDeleteData.sql#L20) |

设备明细值列表包括厂别、类别名称、工作中心、设备部门和原设备归属。厂别读取 `Factory`，类别取去尾空格后的 `AssetTypeName`，工作中心带站点。类别根的部门列表读 `Division`；设备明细的部门和原归属则通过登录用户部门关联的工厂限制候选，部门列表有空选项。 [厂别](../snapshot/sql/dbo/Factory_ViewList.sql#L11) · [类别](../snapshot/sql/dbo/Assethead_ViewList.sql#L18) · [工作中心](../snapshot/sql/dbo/Workcenter_ViewList.sql#L17) · [类别部门](../snapshot/sql/dbo/DivisionEquid_ViewListex.sql#L24) · [设备部门](../snapshot/sql/dbo/EquipmentDivision_ViewListex.sql#L23) · [原归属](../snapshot/sql/dbo/Divisionorginal_ViewListex.sql#L24)

### 开启与关闭设备每日提醒

- **开启 `EnableDailyRemind`**。按钮带负责人编号和密码，过程同时从 `I_Parameter` 读分号分隔的所选设备 ID。未选设备、密码空或错误、负责人工号空、不存在或停用，均返回 `-1`，输入问题会填写对应异常字段。解析后若存在找不到的设备 ID，或设备已开启提醒，整批拒绝。实际更新只写未删除、未开启的 `AssetDetail`，设置 `IsDailyRemind=1`、`CheckResponsible`、修改人和时间。已软删除但仍存在的设备仅在更新时排除，存在性预检未按 `DeleteFlag` 过滤。返回成功行数和 `0`。捕获 SQL 异常则清临时表、写异常日志并返回 `-1`。 [按钮](../snapshot/tables/SysMetadataMethod.jsonl#L1807) · [输入检查](../snapshot/sql/dbo/AssetDetail_EnableDailyRemindDoMethod.sql#L41) · [批量处理](../snapshot/sql/dbo/AssetDetail_EnableDailyRemindDoMethod.sql#L104) · [异常](../snapshot/sql/dbo/AssetDetail_EnableDailyRemindDoMethod.sql#L160)
- **关闭 `DisableDailyRemind`**。按钮传密码，同样由 `I_Parameter` 传分号分隔的设备 ID。密码空或错误、设备列表空、所选设备中有不存在或软删除、已有未开启设备时，均返回 `-1`。通过后批量关闭仍处于启用状态的设备，清负责人并写修改人和时间，返回成功行数和 `0`。SQL 异常写日志并返回 `-1`。 [按钮](../snapshot/tables/SysMetadataMethod.jsonl#L1806) · [输入检查](../snapshot/sql/dbo/AssetDetail_DisableDailyRemindDoMethod.sql#L42) · [批量处理](../snapshot/sql/dbo/AssetDetail_DisableDailyRemindDoMethod.sql#L65) · [异常](../snapshot/sql/dbo/AssetDetail_DisableDailyRemindDoMethod.sql#L141)

### 自动生成老化柜负载

`AssetDetailSaveData` 先写资产明细，随后当类别名称等于“老化柜”时调用 `AgingCabinetLoad_GenerateForAssetDetail`。旧设备更新分支仅在该资产没有**任何**负载记录时调用，取消过的记录也会使这个分支跳过。生成子过程校验资产 ID 和资产编码，数量非正或为 NULL 时取 56。已有未取消记录则带“跳过生成”消息返回 `0`。正常按 1 到数量插入负载，主键由序列和 `Fn_GetObjectPKId` 生成，编码为资产号去尾空格加连字符和三位序号，写入创建、修改时间及 `IsCancel=0`。生成失败写异常日志后返回 `-1`，调用过程没有显式事务把资产写入和负载生成包在一起。 [父过程新增与更新](../snapshot/sql/dbo/AssetDetailSaveData.sql#L97) · [生成校验及插入](../snapshot/sql/dbo/AgingCabinetLoad_GenerateForAssetDetail.sql#L24) · [异常](../snapshot/sql/dbo/AgingCabinetLoad_GenerateForAssetDetail.sql#L75)

## ACLWB · 老化柜负载维保统计

`MaintSummary` 和 `MaintDetail` 共用 `Query_AgingCabinetLoadMaintStatsDoMethod`，输入为资产编码、负载编码、开始和结束时间。过程对编码去首尾空格，编码为空表示不筛。结束时间未传默认次日零点，开始未传默认结束往前 3 个月。日志时间按 `CreateDate >= DateFrom AND CreateDate < DateTo` 过滤，显式结束时间原样采用。两种查询都要求关联的当前资产类型为“老化柜”，按编码精确匹配。 [插件](../snapshot/tables/SysPlugIn.jsonl#L1391) · [两个按钮](../snapshot/tables/SysMetadataMethod.jsonl#L1851) · [输入与缺省值](../snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L23)

| 动作 | 读取、输出和返回 | 源码 |
| --- | --- | --- |
| 汇总 `MaintSummary`，以及空按钮标识 | 从 `AgingCabinetLoadMaintLog` 内联 `AssetDetail`，按资产编码和描述分组，以 `OpType` 分别计数维修、报废、更换，按资产编码排序。无日志的设备没有汇总行。返回查询成功和 `0`。 | [汇总](../snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L42) |
| 明细 `MaintDetail` | 在日志与设备之外，按同资产及负载编码左联未取消的当前负载档案，按工号左联人员。返回资产编码、描述、日志里的负载编码、当前负载序号、操作类型、报废原因、操作工号、姓名和格式化操作时间。资产与负载序号升序，同组操作时间降序。历史负载匹配不到当前有效档案时，日志仍可返回，负载序号为空。 | [明细](../snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L63) |
| 其他标识或 SQL 异常 | 未知按钮返回 `-1` 和“未知查询按钮”。SQL 异常把过程名、错误号、行号、错误文本及用户写到 `SqlProcedureIssueLog`，返回 `-1` 和异常消息。正常查询没有业务写入。 | [异常路径](../snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L90) |
