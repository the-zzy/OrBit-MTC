# 任务交付物

按需求收集交付文件，和功能库分开。

## 结构

```text
tasks/{MCP名}/{类别}/{功能英文名}/
```

- `{MCP名}`：`jiban-mes-prod`、`jiban-mes-test`、`zongzhuang-mes-prod`、`zongzhuang-mes-test`、`tongxin-mes-prod`、`guangyuan-mes-prod`、`guangyuan-wms-prod`、`shuma-mes-prod`、`mexico-mes-prod`
- `{类别}`：`dev`、`flow`、`plugin`、`ops`
- `{功能英文名}`：英文，建表时没有另给名字就用表名

## 和 library 的分工

- `tasks/`：任务交付物。部署快照、回滚脚本、测试数据、BP/WG、接口文档、变更说明都放这里；历史记录不代替功能源码。
- `library/{plant}/{command}/`：查看和修改功能时优先定位的功能元数据及关联 SQL 源码。`object.json` 由工作台拉取维护，SQL 只放被 `object.json` 引用的过程；源码可能是历史快照，线上一致性需另行核对。同名或多版本冲突时先确认来源。

## 自动化训练

- [基板 MES 功能介绍、设备对接索引与测试 AI 交接](jiban-mes-test/ops/automation-training/测试AI交接.md)

## 需求池

尚未启动的需求记录，定库后再按上方结构落交付目录。

| 需求 | 记录 | 状态 | 对应原卡 / 交付目录 |
|---|---|---|---|
| 需求1：基板 CKD 物料漏发预警推送 | `tasks/jiban-mes-prod/dev/kd-order-finish/` | 进行中（完成状态已上、差异子页已挂正式；预警推送取消；定时任务编排已出，流水号已领，仅剩导入+改数据源+启用） | 收尾步骤见 `tasks/jiban-mes-prod/dev/kd-order-finish/完成步骤.md` |
| 需求2：PCN 锁定批号在总装上线扫描时群推送 | `tasks/requirements/req2-pcn-lock-aups-push.md` | 已完成（2026-12-02 上线通信正式） | `tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/`（衍生自 `tasks/jiban-mes-prod/dev/pcn-first-article-lock/`） |
| 需求3：SN 批量查询 MES 并自动回填 Excel 工具 | `tasks/requirements/req3-sn-batch-query-excel.md` | 进行中（正式库已部署；2026-12-04 全部优化 + 墨西哥/越南整机批号修复，客户端实测通过） | `tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/`（`PLAN.md`、`README.md`、`OPTIMIZE-REVIEW.md`、`FIX-MX-LOTSN.md`、`deploy/DEPLOY-正式库.md`） |
| 需求4：首件制作资料清单准备及系统核查/信息收集 | `tasks/requirements/req4-first-article-docs-preparation.md` | 未完成 | `e:/work/15-Tasks/2026-10-26-first-article-doc-checklist/` |
| 需求5：套模、工装数量自动补充及申请 | `tasks/requirements/req5-tooling-auto-replenish.md` | 进行中（外部对接不做；MES 内事务对象已上线正式库：静态事务对象 `ToolingPrepCheck`+6参数+4按钮+2网格+客户端脚本+2个服务端过程+插件`TPCK`；现场仍报「Excel 里没找到日期行」—— **已确认根因：正式库跑的还是 v2（跳过带 `$` 的整表名），v2.1 从未发布**；本地已改成 v2.4（按现场口径：只读正表、不做多 sheet 兜底、读不到就如实报错），回归 1578 行 = 正式库 `DIPPlan`，**2026-12-09 已发布正式库**（编号 `61908fe700c04de3aefc5e67c6c81f20`，现网 `LEN(ObjectScript)`=31181 与本地一致），待现场重开插件页/重新登录后复测；**同日起按用户确认的口径加「计划有效性」：日期列下面有生产数量（>0）才有效，空/0 的行与整列无生产量的日期都不算**（客户端 v2.5 + `ToolingPlanImportDoMethod` 加 `PlanQty>0` 与按区间清旧，本地回归 40 个日期列→36 个有效日期、1578 行不变；**已随 v2.8 发布**）；**再按现场反馈简化界面**：【导入并核对】导入后自动核对并填两个网格，【按天汇总】【当天明细】两个按钮隐藏，核对过程加 4 天窗口参数 `@From/@Days`（客户端 v2.6，最终窗口定为 7 天）；**最终口径（用户截图确认）**：只读**第一轮星期一到星期日（11/9~11/15）**这 7 个日期列 + **品号/线别/工单号/订单号**四个识别列（订单号放 `ModelName` 位），11/16 起不读；本地回归解析 702 行、7 个有效日期（客户端 v2.8，**2026-12-09 已发布正式库**，编号 `74eedfdba1c74d36a7e7068e397f34b2`，现网 `LEN(ObjectScript)`=37409 与本地 sha256 一致，两个过程已 ALTER、两个按钮已隐藏）；**现场复测报错「DataTable 已属于另一个 DataSet」已热修（客户端 v2.8.1，`OneTable` 改 `t.Copy()`）并发布，编号 `78e56d0df4ba4fe9bc33f18d345286bd`，现网 LEN=37598 与本地 sha256 一致；现场复测确认 v2.8 导入生效：现网 `DIPPlan` = 702 行 / 7 个计划日期 11/09~11/15 / 1 个批次）；**再修「核对网格空」**：v2.8.1 不再报「DataTable 已属于另一个 DataSet」，但自动核对窗口起点取页面「计划日期」、现场为空 → 兜底成今天（12-09）→ 窗口内无计划 → 0 行网格；v2.8.2 改为**页面没选日期时用 Excel 最早日期（11/09）起 7 天**，明细网格同步看窗口起点日（客户端 v2.8.2 已发布，现网 `LEN(ObjectScript)`=37980）；**主网格上方加按钮【查看选中日明细】**（客户端 v2.9：新增 `RowSelected(ParameterName, CellA, CellB)` 取网格选中行第一列 → 按钮按该日期查明细填副网格；方法入参机制已查证：`TxnParameter` 是**页面参数名**列表，网格选中行只能靠脚本 `RowSelected` 拿；**已发布**，编号 `e879228e5bf947e2b304398e45e2ba66`，现网 `LEN(ObjectScript)`=40561、方法表 5 行、按钮可见）；**按现场要求改成「网格参数挂级联方法」**：网格参数 `ToolingPrepGrid` 的「值列表级联参数」= `[ToolingCheckByDate]`，**选中主网格某行自动触发该方法**；新增隐藏参数 `ToolingSelectedDate` 承接选中行的计划日期（客户端 `RowSelected` 写入），方法 `ToolingCheckByDate` 改为隐藏（页面上不再有独立按钮）；**已发布**，编号 `58966173e21c4bcfb0cbcc7de8c73eaa`，现网参数表 7 行、方法表 5 行、`LEN(ObjectScript)`=41279）；**交互定型**：页面「计划日期」日期框**已隐藏**（客户端 v3.1 同时删掉「按页面日期过滤导入行」的逻辑，导入一律第一周全量；导入后只填主网格 7 天汇总，副网格留空，**点主网格某一行**才刷新当天明细），**已发布**，编号 `5c83b1f808174715a5c0407f8b13603f`，现网 `ToolingPlanDate` IsHidden=1、`LEN(ObjectScript)`=39120）；**点行出两条日志已修**（明细只由网格参数级联 `[ToolingCheckByDate]` 触发一次，脚本 `RowSelected` 只记日期不再重复查；客户端 v3.2，编号 `49bd69488e3e4f638d522c87227ecb3d`，现网 `LEN(ObjectScript)`=39214）；**「点 13 显示 14 的明细」定位中**：级联按钮触发排在行选中事件之前，方法读到的是**上一次**选的日期（滞后一行）；客户端 v3.3 改成**明细统一由 `RowSelected` 查、级联分支只记日志**，并加诊断日志（`[RowSelected] 参数/CellA/CellB`），编号 `0322598636504602bada84f736e3f598`，现网 `LEN(ObjectScript)`=39585，**待现场点几行回传日志后定稿**）；**诊断已定位并定稿（客户端 v3.4）**：级联触发早于行选中事件（所以读到上一次日期、点 13 显示 14）、明细被查两遍；v3.4 把明细查询**只保留级联按钮 `[ToolingCheckByDate]` 一个触发点**，`RowSelected` 只记日期不打日志，诊断日志全删；日期优先取**同名页面参数 `ToolingPlanDate`**（网格第一列列名=参数名，客户端选中行时同步赋值，不滞后），兜底取选中行，编号 `578e1d0fb22b4d20a6ea126ef402b203`，现网 `LEN(ObjectScript)`=39251；**待现场看日志末行「来源」确认真值来源**）；**主网格口径改成「每天 x 每个工装类型」**（过程 `ToolingPrepCheckDoMethod` 汇总分支：原来一天一行只有工装类型数，现在按 (计划日期, 工装类型) 一行，列 = 计划日期/工具类型/品号线体组合数/需求数量/现有可用/缺口/是否满足/备注，缺口只显示正值；实测 7 天 = 27 行。客户端 v3.5 只改日志措辞。编号 过程 `2dd92b32c9d149a0845eb8d1b0d9bb04`、客户端 `19074a55db8840b1ba07bb0e9c8f2bb0`，现网 `LEN(ObjectScript)`=39258；**副网格维持「品号+线体+工装类型」明细不变**；待确认：工装类型要不要做成交叉表的列、副网格要不要合成品号线体一行）；**「品号/机型是 0」已查清并修正**（`DIPPlan` 没有品号列也没订单号列：v2.8 把订单号放在 XML 的 `ModelName` 位，明细却拿它当品号显示；702 行里 99 行订单号在 Excel 里就是 0）。修正：过程明细的「品号/机型」改用 `Product.prdname`（真品号）、**新增「订单号」列**（0 显示空），客户端 v3.6 把 Excel 里为 0 的订单号按空处理，编号 `aab56801a2b840cba622701240144938`，现网 `LEN(ObjectScript)`=39432；**现场需重登后重新导入一次**，才能把那 99 个 '0' 覆盖掉）；**「已完工的数据混进正表」已定位并过滤**（本地读 PMC 原件：文件有 Sheet5$/已完工$/正表$ 三张表，客户端只读正表$；但**正表$ 本身有 2554 行，下半段 1487~1849 行是混进来的已完工数据**（线别=返工/拆解/测试、投完日期=结案）；客户端 v3.8 行有效性改为「线别必须是 D+数字 且 工单号/订单号都是纯数字」，实测有品号 1854 行 → 正常线体 1411 行 → **计划行 471**（原来 702），编号 `378a091cf9d145559987dd199f622fb9`，现网 `LEN(ObjectScript)`=40993；现场重登后重导，核对日志里的「已读取 N 条 + 跳过 M 行」）**）；三个工装核对过程已同步进过程档案与本机库 `orbit_jiban_local`） | `tasks/jiban-mes-prod/dev/tooling-auto-replenish/`（状态见 `status-2026-12-03.md` 第五、六节 2026-12-08 复核；2026-12-09 见 `fix-2026-12-09.md`、`continue-2026-12-09.md`） |
| 需求6：基板物料超周期前置管控——节点数据优化 | `tasks/requirements/req6-substrate-material-overdue-control.md` | 未完成 | `e:/work/15-Tasks/2026-10-26-material-overage-control/` |
| 需求7：物料超周期返检流程优化 | `tasks/requirements/req7-material-overdue-reinspection.md` | 未完成 | 同上（与需求 6 同一张卡） |
| 需求8：SMT 套料检查作为上料放行前置条件（套料门禁） | `tasks/requirements/req8-smt-kitting-release-gate.md` | 进行中（基板正式已启用换料真拦截；报表已发布；PC 核对与撤销并入 ABNOR；品质权限与现场闭环待确认） | [状态与现场验收](jiban-mes-prod/dev/smt-kitting-release-gate/STATUS.md) |
| 需求10：怀兴（移远）温湿度设备清单核对与 MES 台账登记 | `tasks/requirements/req10-huaixing-quectel-device-registry.md` | 进行中（2026-12-10 平台清单已取到：兆驰 2 产品 19 台；**HD-9W兆驰 14 台全部登记进总装台账** —— 第一批 3 台 `ddf7c0dea7be4ddf9c5ad1a53e7d95b9`、第二批 9 台 + 看板 3/4/5 楼扩到 6 格 `b7a64d36bd7941748905f99485da3a5d`；WT308W 5 台未登记，需先改 `APIBP_QuectelEnvPull` 的 productKey 口径） | `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/`（清单与口径）+ `tasks/zongzhuang-mes-prod/dev/huaixing-quectel-register/`（登记交付） |
| 需求12：锡膏设备网关接口逻辑补充 + 剩余锡膏明细报表对象开发 | `tasks/requirements/req12-solder-device-gateway.md` | 进行中（2026-12-10 已完成现状盘点与任务拆解，交付目录 `plan.md`/`review.md`/`current-logic.md`/`target-scope.md`/`report-requirements.md`；**口径待确认 11 条，尚未写库**。两个接口过程目前都只往 `xml_tmp` 存报文：Get 只有批号查询、Upload 零业务落库，与库里 11 个锡膏插件比对覆盖 0 个；报表需求「搅拌转速」无来源（`AccessoryStir` 无该列，须设备上报）、「48 小时后无领用」有现成 2880 分钟口径、锡膏冰箱温湿度无专用表。**最高优先级待确认**：4 小时限制/解冻状态机/FIFO/空瓶未回收禁领这四条规则由设备侧自动执行还是仍人工扫码触发 —— 决定工作量差一个数量级） | `tasks/jiban-mes-prod/dev/solder-device-gateway-api/` |
| 需求11：值班/早班排班维护页 | — | 进行中（**2026-12-10 已发布基板正式 `jiban-mes-prod`**：首次 `3a93f12972a94d09b358f61064ffcb6f`，客户端编译报错修正后二次 `22ed9b0f4492492fb7514deb3eef8705`，「未指定月份」弹 4 次修正后三次 `c22286bd873c446f9d77a6842b03c7bf`，月份默认当月后四次 `a84e322e333f47c3923c8bcf5dd00ac9`，网格增删改由脚本控制后五次 `941eb071545d446f8c075c1083b1d958`，「编辑列替代新增/删除」后六次 `a3c89bccd7f7494a9c95f819eabd29cb`，单元格内直接选日期/人员后七次 `3b58827f427b46a99b5e1b54f681f428`，现场四点反馈后八次 `c5430fa32aec472f8a0eb81008bb6e72`，均 released。静态事务对象 `DutySchedule` + 插件 `SDTY` + 两张物理表 `SaturdayDutySchedule`/`MonthlyEarlyShiftSchedule` + 5 过程 + 客户端脚本；固定四人 卓镇宇1003439/熊思思1003153/杨欣雨1003076/饶友明2061399；网格可增删改，保存按当月全量覆盖（缺失行作废）；企微推送走 `API_SendWXGroupMsg`，群 Key 走 `SysParameter` 待业务侧填。**新增工具 `scripts/object_script_tool.ps1`**：客户端脚本本地编译校验 + 生成入库 SQL（旧 compile_object_script.ps1 客户端目录失效且未引用 Infragistics，用了 UltraGrid 的脚本本地编不过）。**剩**：客户端重新登入实测（含网格增删行）、菜单与权限由业务侧手工挂、群 Key 待填） | `tasks/jiban-mes-prod/dev/duty-schedule/`（`plan.md`、`README.md`） |

## 当前任务

| 任务 | 目录 |
|---|---|
| 总装温湿度 3D 看板接入 PLCM | [需求卡](zongzhuang-mes-prod/dev/th-3d-kanban-plcm/plan.md)（2026-12-08 两批均已上线正式库。第一批 `a6a260b724b54413a60e4013754be632`：`02a` 平台下拉加 PLC + `02b` 台账加 5 台 PLCM 设备 + 码表加「PLCM 温湿度」`URC1000003TH`，台账 6→11 行。第二批 `233c0100d9714e368d0c0ed0d6c0dd4f`：新增过程 `APIBP_PLCEnvPull`（PLC 温湿度 → 插件明细表 `TemperatureDeviceData` + 阈值告警）并在 `Interface_PLC_ValueSetAndGet` 的 `@TypeId='2'` 分支挂调用；实调 Rc=0、明细表 `ClientId='PLC'` 5 行。仍缺：需求 1 历史日志开关未发、现场采集链路未恢复。见 [DEPLOY-STATUS.md](zongzhuang-mes-prod/dev/th-3d-kanban-plcm/DEPLOY-STATUS.md)） |
| 基板 TPDD 温湿度设备台账：只允许改设备名称/简称，不允许新增和删除 | [交付说明](jiban-mes-prod/dev/tpdd-device-readonly/README.md)（2026-12-10 基板正式 `jiban-mes-prod` `0987ea0388ea4d898caf9e66c6960fe6` released：TreeView 列表加「仓库名称」列并按 `LocationNo` 排序、MainView 保持 7 列、SaveData 只写设备名称/简称、DeleteData 一律拒绝、`MainDelete` 置空、5 个字段设只读。上一版 `e7870e43f58c42d5b378a1d6bafa7db8` 因引用基板表不存在的 `SysPKId` 列整批失败未落地） |
| 基板 3D 温湿度看板：与总装看板同步（两层改动） | [交付说明](jiban-mes-prod/dev/th-3d-kanban-plcm/README.md)（① 2026-12-09 二层上限 12→13、`C00220207ACB 基板IQC` 上板：基板 `WebAPI_THKanbanFlash` `f6704fd6a8ed4e498466b0eca62f7dc8`、`WebAPI_THKanbanAll` `e7969a8182384343a687f5617758c634`、总装 `WebAPI_THKanbanFlash` `14d84bc4874341a4a20542be63a8a009`。② 2026-12-10 3/4/5 楼 4 格→6 格，与总装侧同步：基板 `WebAPI_THKanbanFlash` + `WebAPI_THKanbanAll` `d36ec0c0bc154623b33c34bf882d372d`，总装 `WebAPI_THKanbanFlash` `b7a64d36bd7941748905f99485da3a5d`。两边看板除取数源外同一份代码） |
| 总装 CKD 柜量配置（SKD6）链路核实 | [核实记录](zongzhuang-mes-prod/ops/ckd-container-flow/README.md)（2026-12-09 现网只读核实：SKD6 插件与页签树、10 个按钮的 MethodName/SQLDoMethod/文案、SKD6 与基板侧按订单号对接、`ContainerInfo`/`ContainerItem`/`KDBoxInfo` 字段与现网数据量。续写《CKD 出货数据流转》总装侧前的取证；未读 `ContainerMaterialDoMethod`/`AddBoxIntoContainerDoMethod` 正文，现场扫箱插件待定） |
| CKD 装箱（越南）合盘校验 | `tasks/jiban-mes-prod/dev/pda-ckd-packing-yn/` |
| PDA_BindBarCodeDoMethod 一对多绑定修复 | `tasks/jiban-mes-prod/dev/pda-bind-barcode-domethod/` |
| SMT 套料检查放行门禁 | `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/` |
| STSQ 菜单挂载（给 CK1072 开 C料库存更新查询权限） | `tasks/jiban-mes-prod/dev/stsq-menu-auth/`（2026-12-07 已记录用户手动补加及正式库核对结果，客户端待验收，见目录内 `STATUS.md`） |
| AUPS上线拦截提示补全基板订单/工单号并保持红色 | `tasks/tongxin-mes-prod/ops/aups-pcn-lock-message-show-order-mo/` |
| PCN 锁定批号在 AUPS 上线扫描时群推送（需求2） | `tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/` |
| 墨西哥退料不良统计口径修正 | `tasks/mexico-mes-prod/ops/linematreturn-fix/` |
| 光元 WMS 交货单 2609290021-01 造数与改值 | `tasks/guangyuan-wms-prod/ops/delivery-order-2609290021-01/` |
| 怀兴（移远）平台「兆驰」设备清单拉取 | 已并入需求10，见 `tasks/requirements/req10-huaixing-quectel-device-registry.md`（2026-12-10 本机直连跑通：18 台，清单见 `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/out/`） |
| 炉后自动检查 B 面完成数量虚高（已上线并完成数据清理与本机同步，待现场观察） | [异常任务卡](requirements/issue-dsss-bside-finish-qty.md) · [交付说明](jiban-mes-prod/dev/dsss-bside-finish-qty/README.md)（2026-12-10 基板正式 `jiban-mes-prod` `e76cb75630c5437380d5d3a95fc01148` released：`Txn_AOIAutoScanBSide` 末尾 `@FinishQty` 由 `COUNT(FrameQnty)` 改为按 `LotSN` 去重后 `SUM(MAX(FrameQnty))`，其余逐字不动，现网定义与交付件一致。工单 001011282709 B 面由 5564 变 1208（428 个批号，其中 800 是误记的别的工单批号）。同日清理该工单 B 面重复扫描行 `624c970c9d054e85a227261e138078aa` released：5564 → 428 行（每个批号留最早一行，删 5136 行，回滚件 `cleanup-duplicates.rollback-01~05.sql`）；20 行误记的别的工单批号已改归属到 `001011265956`（`3c8d22ff410a43f7a8da12576dd0ee3c`，回滚件 `reattribute-misrecorded.rollback.sql`），本工单 B 面完成数量现为 408；这 20 个批号的 `DataChain` 工单仍是错的，未改。本机已把 `library/jiban/_procedures/Txn_AOIAutoScanBSide.sql` 按现网重写（sha256 `34b7cd93…`，版本 3）并刷新索引，本机开发库 `orbit_jiban_local` 也已载入改动后定义，差异在工具记录里点「查看差异」可比对。待现场继续扫描观察；排查记录见 `tasks/jiban-mes-prod/ops/moct-finish-qty/README.md`） |

## 已完成需求

| 需求 | 环境 | 完成日期 | 任务卡 |
|---|---|---|---|
| 需求9：移动盘点（PDOT）APP 在数码正式环境落地 | 数码正式 | 2026-12-10 | [需求卡](requirements/req9-pdot-stocktake-prod.md) · [交付目录](shuma-mes-prod/dev/pdot-pda-api/) |

## 无 OA 异常问题（已完成）

| 任务 | 环境 | 完成日期 | 任务卡 |
|---|---|---|---|
| 总装 DCPZ 22 寸 NEC 标签打印异常 | 总装正式 | 2026-12-07 | [异常任务卡](requirements/issue-dcpz-nec22-print-data.md) |
| 基板套模扫描报错指向错工单（4793 vs 4792） | 基板正式 | 2026-12-07 | [异常任务卡](requirements/issue-template-matching-scan-wrong-mo.md) |
| ISQU 物料追溯查询增加开始/结束时间条件并优化查询速度 | 基板正式 | 2026-12-09 | [异常任务卡](requirements/issue-isqu-material-trace-date-filter.md) |

## 历史任务（已完成，从 `e:/work` 接过）

来源是旧工作台 `e:/work/15-Tasks` 的任务卡，按 OA 申请主题认领。**只接摘要卡，交付实体仍在 `e:/work`**。

> **口径**：下列任务业务上均已完成。卡内记录以**库内实际存储过程与对象为准**，文字与库内不一致时以库内为准；各卡「历史遗留」段只作追溯，不代表未完成。

| 任务 | 申请主题 | 涉及环境 | 状态 | 摘要卡 |
|---|---|---|---|---|
| 越南退料标签补印 | 越南退料制程条码开发 | 总装正式（总装测试为基准） | 已完成 2026-10-19 | `tasks/zongzhuang-mes-prod/dev/vn-return-label-reprint/` |
| 工单清尾[二手IC] | 二手IC管控，实现二手IC与PCBA条码绑定 | 基板正式 + 基板测试 | 已完成 | `tasks/jiban-mes-prod/dev/dcmocleartail-secondhand-ic/` |
| 烽火老化测试插件优化 | 烽火老化测试插件优化 / 烽火测试功能补充逻辑 | 基板正式 + 基板测试 | 已完成 2026-11-03 | `tasks/jiban-mes-prod/dev/bfho-burnfenghuo/` |
| PCN 送还首件开发 | PCN 送还首件开发 | 基板正式 + 通信正式 | 已完成 2026-10-19 | `tasks/jiban-mes-prod/dev/pcn-first-article-lock/`（通信侧 `tasks/tongxin-mes-prod/dev/pcn-first-article-lock/`） |
| 总装温湿度接口发布（易维联） | 总装温湿度接口发布-接入易维联数据平台 | 总装正式 + 网关 8020/8030/8021 | 已完成 | `tasks/zongzhuang-mes-prod/dev/temp-humidity-1weilian-api/` |
| TPDD 温湿度明细：尘埃粒子列为空 / 温湿度历史无新行 | 插件温湿度历史与明细排查 | 总装正式 | 排查完成（未写库） | `tasks/zongzhuang-mes-prod/ops/plc-dust-history-missing/` |
| SMT 料站表 vs 产品 BOM 对比 | SMT 料站表 vs 产品 BOM 对比 | 基板正式（+基板测试） | 已完成 | `tasks/jiban-mes-prod/dev/smt-station-bom-compare/` |
| OQCF 目检补采与 T-CON 抽检 | OOCF 自检补采与 T-CON 抽检数据基础建设 | 基板正式 + 基板测试 | 已完成 | `tasks/jiban-mes-prod/dev/oqcf-tcon-sample/` |
| 锡膏设备网关 API 过程评审 | 锡膏设备对接（API_GetSolderData / API_UploadSolderData） | 基板正式 | 评审完成（未改库） | `tasks/jiban-mes-prod/dev/solder-device-gateway-api/`（`review.md`、`current-logic.md`、`target-scope.md`、`report-requirements.md`） |
