# SMT 套料检查放行门禁 —— 当前状态（压缩交接）

> 2026-11-25　目标库 `jiban-mes-prod`（基板正式）　开发库 `jiban-mes-test`
> 交付目录 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/`　详细说明见 `README.md`，设计见 `plan.md`，**测试步骤见 `TEST.md`**

## 当前交接（依据 2026-12-04 核查）

- 基板正式换料门禁已启用真拦截，上料入口保持原口径。报表已发布，PC 核对及撤销入口在 ABNOR，PDA 保留 SMTK。
- 品质权限码在核查时为空。由现场确认权限码、正反账号及授权范围，再验证有权账号能核对和撤销、无权账号无法操作。
- 现场先确认 S82_01 待点 OK 与 S81_01 NG 的当前状态。测试库验收待点 OK 的换料拦截、重扫后当前轮次与历史流水的区分、人工撤销后恢复换料、跨午夜按 ShiftDate 归班。下述机台状态均为历史快照。
- 真拦截与换料过程接入已核实。完整过程重跑、自检和现场验收分别留证，执行记录缺失的条目保留待核对。

## 2026-12-04：正式库今日增量数据核查（见 `DAILY-2026-12-04.md`）

- 今日流水 4 条（全 `EMP`），N 班（`ShiftDate=2026-12-03`）：S81_02 ×2 NG、S81_01 NG(17)、S82_01 待点OK。**无 SYS_SHADOW / SYS_RESET / EMP_CANCEL**。
- 库内现状：`SMTKittingGateEnabled=1`、`SMTKittingGateShadowMode=0`（**真拦截**），`PDA_SMTCheckMLotInput2`（换料）已插门禁调用 —— 与本文「影子模式、只记录不拦」的旧记载不一致，**以库内为准**。
- 核查时 S82_01 仍是「待点 OK」，真拦截下该机台换料全站位被拦；S81_01 NG 未闭环。
- `SqlProcedureIssueLog` 今日 0 行，无程序异常。

## 2026-12-04：核对功能并入 ABNOR（PC 端）

客户口径：「把 ABNOR 里的『SMT制程查询』和『基板装车检查』移走，然后把『（新）SMT套料检查』移到 ABNOR 里面」。

- **移走两项**：`InspectionSMTRecordQuery`（SMT制程查询）、`DipOQACheckQty`（基板装车检查）从 ABNOR 的页签组 `[MOBILETXN:上料缺漏查询PDA]` 删除 —— 两项在别处都有入口（SMT制程查询：独立插件 `ISRQ` 的组、`[MOBILETXN:巡检单]`；基板装车检查：`[MOBILETXN:首件检验]`、`[MOBILETXN:基板过板接收]`、`[MOBILETXN:光照度点检]`）。
- **并入**：核对 + 撤销两个移动事务挂到 ABNOR 组，序号 35 / 36（接原最大 34 之后）。
- **PC 独立插件 `SMTK` 撤掉**：菜单行（01.SMT seq 27）与 `SysPlugIn` 行一并删除，独立页签组 `[MOBILETXN:SMT套料核对]` 清空。
- **PDA 不动**：OrDroid 插件 `OD0100000039` 与两个页面映射、移动事务对象 `SMTKittingAudit` / `SMTKittingCancel` 全部保留。
- 交付件：`config/MoveKittingToABNOR.insert.sql.tpl`（幂等，已并入 `deploy.ps1` 的 `Plugin` 分组末尾）；`verify.py` 的 Plugin/UI 检查项改成新形态。
- 两库（测试 + 正式）已发，自检 0 FAIL；正式库已查库核实（ABNOR 组 17 行、PC 插件 0、PDA 插件 1 / 2 页、移动事务 2 个）。

## 2026-12-03：门禁转真拦截 + 关掉定时撤销管控（**代码已改，正式库待重跑最后一批**）

客户口径：「去掉影子模式，真拦截，有撤销功能，不慌」+ 需求8 第 3 项「关闭定时 7:30/18:30 撤销管控（不做）」。

**已完成**
- 影子模式关掉、总开关打开：`config/GateTurnOn.sql`（幂等）→ 正式库已跑，`SMTKittingGateEnabled=1`、`SMTKittingGateShadowMode=0`（已查库确认）。
- 关掉定时撤销管控（三个过程）：
  | 过程 | 原来 | 现在 |
  |---|---|---|
  | `PDA_SMTKittingGateCheck` | 状态行时间 < 班次重置点 → 自动放行 | 不再放行，**核对状态一直有效**到品质点 OK 或人工撤销 |
  | `PDA_SMTKittingAudit` | 旧状态过重置点 → 补一条 `SYS_RESET` 重置流水 | 不再补重置流水 |
  | `PDA_SMTKittingCancel` | 轮次编号、未闭环 NG 闭环都限本班次 | 不限班次（状态行跨班存在时也能正确撤销并闭环） |
- 拦截口径（不变，已核对过）：**正常站位（正确换正确）拦**，异常站位放行去修；异常站位放行、其余拦截的判定在 `PDA_SMTKittingGateCheck.sql:132-149`。
- 人工撤销通道已有：移动事务 `SMTKittingCancel`（`MBO100000197` / 方法 `KittingCancel`）→ 作废状态行 + 写 `EMP_CANCEL` 流水 + 未闭环 NG 置已闭环，撤销后门禁回到「未纳管」放行。

**踩到的三个坑（都已修在脚本里）**
1. `config/SysParameter.insert.sql` 里 `SMTKittingGateShadowMode` / `SMTKittingGateResetTimes` 的 `ELSE` 分支**每次跑 Core 都把值顶回去**（ShadowMode 被顶回 1 → 真拦截设置被冲掉）。已改成「已存在就不改值」。
2. 撤销过程 `PDA_SMTKittingCancel` 在 **`Plugin` 分组**里，不在 `Core` → 只发 `Gate` 分组不会带上它。发布要用 **`-Feature Gate,Plugin`**。
3. `verify.py` 新增 5 项检查（影子模式关 / 总开关开 / 三个过程含「不做定时撤销管控」标记）。

**待办**
- [ ] 正式库重跑：`deploy.ps1 -Env jiban-mes-prod -Feature Gate,Plugin -Verify` → 再跑一次 `scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File config/GateTurnOn.sql`（保险）
- [ ] 测试库同样补 `-Feature Plugin`（Cancel 过程还没装到测试库）
- [ ] 文档：需求卡 `req8` 的口径/进展、`REPORT-QUMR.md` 待办清单同步


## 2026-12-03：查询报表 = 独立插件 + 查询元对象（**已发正式库**）

客户口径：查询报表是**全新功能** —— 发布自己的插件（`SKRP`「SMT套料检查报表」）、自己的查询元对象（`SMTKittingAuditReport`），按钮全部新增（核对流水 / 未闭环NG / 按班汇总 / 按班推送）。

- 3 个取数过程：加 `@MOName` 工单号过滤；按班汇总加「撤销次数 / 撤销机台数」（人工撤销的记录也要进查询）。
- `config/ReportMetadata.insert.sql.tpl`：未闭环NG / 按班汇总 两组各加 `MOName` 条件 + 按钮参数同步；新增 5.1 段 9 条 `SysText` 文案（原来界面标题会是英文）。
- 菜单挂载：**和 QUMR「上料记录查询」挂同一组、序号紧跟其后** —— `SUU10000023Q`（B.Inquiry / TV 通用查询组），QUMR 在该组是 02，本插件排 03。模板 `config/ReportMenu.insert.sql.tpl` 已填好，随 `Report` 分组自动跑。
- 口径、部署命令、待办见 **`REPORT-QUMR.md`**。
- **已发库**：测试库 + 正式库 `jiban-mes-prod`（`deploy.ps1 -Feature Report -Verify`），自检 **23/23 PASS**（插件 SKRP、元对象、3 页签、14 条件、4 按钮、9 条文案、菜单行、撤销统计列）。
- **已实测**（测试库造 1 条 `EMP_CANCEL` 撤销流水）：核对流水 32 行含该撤销记录（显示「品质撤销 / 已撤销」）；未闭环NG 4 行**不含**撤销记录（撤销后回到未纳管）；按班汇总 5 行含新增「撤销次数 / 撤销机台数」。
- **2026-12-03 追加合并**：三个查询条件本来是同一套，页签从 3 个合并成 **1 个「套料核对记录」**，4 个按钮（核对流水 / 未闭环NG / 按班汇总 / 按班推送）共用 6 个条件，各按钮只取自己过程声明过的参数。迁移脚本 `config/Report_MigrateSingleGroup.sql` 幂等，测试库与正式库都已跑完，自检 0 FAIL。
- **2026-12-03 换料门禁已发正式库（影子模式）**：`deploy.ps1 -Feature Gate` → `PDA_SMTCheckMLotInput2`（换料）已插门禁调用，`PDA_SMTCheckMLotInput`（上料）保持不插（11-27 决定）。开关 `SMTKittingGateEnabled=0`、`SMTKittingGateShadowMode=1` → **只写流水不拦，现场无感**；观察期统计「真拦会拦多少次、拦在哪些站位」。转真拦前要先填品质权限码 `SMTKittingGateAccessCode`（现为空）。回滚：`rollback.ps1 -Env jiban-mes-prod -Feature Gate`。自检 13/13 PASS。
- **2026-12-03 企微推送不做**：客户决定不做推送 —— 报表里的「按班推送」按钮已删（正式库实测确认只剩核对流水 / 未闭环NG / 按班汇总 3 个），`deploy.ps1` 的 `Push` 功能分组已撤，测试库与正式库都已重跑、自检 0 FAIL。推送**过程** `PDA_SMTKittingShiftPushDoMethod` 保留（核对过程结束会调它，靠 `SMTKittingPushEnabled=0` 开关关着），以后要做推送打开开关即可。
- **2026-12-03 QUMR 页签里只加 1 个按钮**：客户端 QUMR「套料/物料核对记录查询」页签里手工加的红框按钮「新套料记录管控查询」**库里没有这一行**（红字=没绑查询）。现已补上（序号 04，绑 `Query_SMTKittingAuditDoMethod` 薄包装过程，条件复用该页签已有的 DateFrom/DateTo/MOName，文案中英繁齐全）。两库已发，自检 0 FAIL；实测不传开始日期会被拦、正常区间出 32 行。
- **2026-12-03 补插件名中英文**：客户端插件页「插件多语言翻译」区是空的 —— 少了 `SysText`（`TextOwner='[Public Text]'`、`TextModule=插件中文名`）那一行。已补 `Text1='SMT Kitting Audit Report'` / `Text2='SMT套料检查报表'` / `Text3='SMT套料檢查報表'`，模板 5.1 段同时改成 upsert（8 条文案，英文/简中/繁中都填）。两库已发，自检 0 FAIL。**规则已写进 skill**：`dev-plugin` 新增 §3.1 + 验收项，`dev-report-metadata` 自检清单加「界面标题都有中文」。
- **2026-12-03 开始日期改必填**：三个取数过程不传开始日期直接返回 -1「请先选择开始日期!」，不查数据（不填等于查全量，数据量会爆）；另加跨度上限 1 年（超了报「查询跨度不能超过一年」）。实测：留空 / 起止颠倒 / 超一年 三种情况都被拦下，正常区间正常出数。两库已发，自检 0 FAIL。

## 2026-12-02：菜单挂载（正式库，权限发布）

挂到 SMT 上料用户组的 `01.SMT` 菜单组（`SMG1000000W2`），权限字符串 `(0)` 完全控制，和 ABNOR 一致。走 `SysMenuODSaveData` / `SysMenuSaveData`，保留修改历史。

| 端 | 表 | ID | 顺序 | 插件 |
|---|---|---|---|---|
| OrDroid | `SysMenuOD` | `SMO10000005Q` | 03 | `OD0100000039` / SMTK |
| PC | `SysMenu` | `SMU1000005FV` | 27 | `SPI10000034L` / SMTK |

## 2026-12-01：新插件 `SMTK` + 撤销核对（已发正式库）

**需求**：SMT 套料核对（新）发布到新的插件（普通插件 + OrDroid 插件），并开发一个撤销功能。

| 对象 | 正式库 jiban-mes-prod | 测试库 jiban-mes-test |
|---|---|---|
| 普通插件 | `SPI10000034L` / `SMTK` / 「（新）SMT套料核对」/ Type=5 / `PluginParameter='[MOBILETXN:SMT套料核对]'` | `SPI10000034A` |
| 页签组 | `[MOBILETXN:SMT套料核对]`：`SMTKittingAudit`(seq 1, `SPR100000407`) + `SMTKittingCancel`(seq 2, `SPR100000408`) | 同结构 |
| 旧组迁移 | 核对页签已从 `[MOBILETXN:上料缺漏查询PDA]` 移出（旧行删除） | 同 |
| 撤销移动事务 | `MBO100000197` / `SMTKittingCancel` / 「（新）SMT套料核对撤销」 | `MBO10000018Z` |
| 撤销方法 | `MBOM000001QI` / `KittingCancel` → `PDA_SMTKittingCancel` | `MBOM000001Q0` |
| OrDroid 插件 | ✅ `OD0100000039` / `SMTK` / 「（新）SMT套料核对」（页面 seq01=核对、seq02=撤销），**脚本调平台过程生成**，不用现场点按钮 | 同 |

**撤销口径**：作废「工单 + 机台 + 面别」这条未作废的核对状态行 + 其异常明细（`IsCancel=1`，历史行不删）；写流水 `ConfirmSource='EMP_CANCEL'` / `ResultStatus=4`；同班未闭环 NG 置已闭环；撤销后门禁回到「未纳管」放行，可重新核对；没有可撤销记录时直接报错不写库。

**实测**（测试库）：撤销后状态行/明细作废、流水正确、重复撤销报错；撤销前换正常站位被门禁拦、撤销后放行。

**交付件**：`proc/PDA_SMTKittingCancel.sql`、`config/Plugin.insert.sql.tpl`、`config/Plugin.rollback.sql`；改：`config/MobileObject.insert.sql.tpl`（页签迁移）、`config/gen_config.py`（多模板共享计数器）、`deploy.ps1` / `rollback.ps1`（新增 `Plugin` 分组）、`config/verify.py`（新增 17 项自检）、`proc/PDA_SMTKittingLogQueryDoMethod.sql`（流水报表显示「品质撤销 / 已撤销」）。

> ⚠️ `gen_config.py` 之前是**一个模板一次调用**，多个模板各自从 max+1 算，会算出同一个 ID（SysParameter / SysText / MobileObject 都可能撞车）。现改成一次调用传多个模板、共享计数器，`deploy.ps1` 同步改了。

## 需求一句话

品质扫一次机台号 → 系统拿 `MOLotOnRecord`（在机）跟料站表 `SMTMountItem` 全量比对 → 一次列出全部异常；有异常即 NG，NG 期间只有异常站位能上料；每班 07:30/18:30 自动清空状态。

## 进度

| 步 | 内容 | 状态 |
|---|---|---|
| 1 | 3 张表 + 元对象登记 | ✅ 测试库已建并验收，**正式库已装** |
| 2 | 3 个新过程（扫描落库 / 点OK / 清单 / 门禁判定） | ✅ 测试库已跑通，**正式库已装** |
| 3 | 门禁接入 `PDA_SMTCheckMLotInput` / `Input2` | ⛔ **2026-11-27 撤销并已回滚**（卡控点改「上线/开工」，见下） |
| 4 | 界面挂载（移动事务 + PDA/PDA系统参数两处） | ✅ 测试库已装并验过；**正式库已装**（`MBO100000195`，PDA seq 25 / PC ValueEx 8，两处都末位） |
| 5 | MES 报表 + 企业微信推送 | ✅ 报表三层已建并跑通（测试库）；推送已建，**群 Key 待客户**，开关默认关。**正式库未装** |
| 5b | 报表菜单挂载 | ⬜ **待定用户组**（元对象已建，没挂 `SysMenu`，挂不上就看不见） |
| 6 | 2026-11-25 正式库部署快照 | 🟡 当时已发布核对功能（Table+Core+UI）；最新门禁与报表状态见顶部交接 |
| 7 | 新插件 `SMTK` + 撤销核对 | ✅ 测试库已验证，**正式库已发**（2026-12-01）；普通插件 + OrDroid 插件都已装 |

## 正式库现状（jiban-mes-prod，2026-11-25）

**已发布（核对功能）**：`deploy.ps1 -Env jiban-mes-prod -Feature UI -Verify` → 21/21 自检通过

| 对象 | 正式库 ID |
|---|---|
| 移动事务 | `MBO100000195` / `SMTKittingAudit` / 「（新）SMT套料检查」 |
| 3 个方法 | `MBOM000001QC` KittingScan、`MBOM000001QD` KittingOK、`MBOM000001QE` AbnormalList |
| PDA 挂载 | `OrDroid_MobileObject` → `OD0100000005` seq `25`（末位） |
| PC 挂载 | `SysParameter` `[MOBILETXN:上料缺漏查询PDA]` / `SMTKittingAudit` / ValueEx `8`（末位） |
| 过程 | `PDA_SMTKittingAudit`、`PDA_SMTKittingAbnormalListDoMethod`、`PDA_SMTKittingGateCheck`、`PDA_SMTKittingShiftPushDoMethod` |
| 表 | `SMTKittingRelease` / `SMTKittingReleaseItem` / `SMTKittingReleaseLog` |

**未发布**：`Gate`（两个上料过程没改）、`Report`（报表）、`Push`（推送配置项）

> 2026-11-25 二次发布：去隐藏参数 + 替代料口径对齐旧「SMT 套料检查」（替代料算正常，不计异常，单列 `ReplaceCount`）。
> 正式库 `SMTKittingRelease` 的参数变成 11 个，页面需重开。

> 正式库 `SMTKittingGateEnabled=0`（手动关的）。门禁过程虽然装了，但上料过程没调它，所以完全不生效。
> `SysParameter.insert.sql` 已改成**已存在就不改值**，以后重跑部署不会把开关顶回 1。

**正式库待办**：
- 品质权限码填 `SMTKittingGateAccessCode` + 移动事务/方法的 `AccessCode`
- 企业微信群 Key → `SMTKittingPushWXKey` + `SMTKittingPushWorkCodes`，再把 `SMTKittingPushEnabled` 改 1
- 报表挂哪个用户组
- 上料管控（Gate）：等影子模式实现 + 权限码到位后再发

## 2026-11-27 现场问题：页面字段没翻译（已修）

**现象**：套料检查页面（PC 端）字段标题/按钮/网格列显示英文；PDA 端功能入口也没了。

**原因**：2026-11-26 凌晨 03:59~04:02 有人在客户端把本功能**手工重建了一遍**（新建 11 条 `SysText` 行，每条隔 16 秒，只填了 `Text1` 英文名，`Text2` 空），把 11-25 部署时**已有中文的旧行删掉重建**了；重建时还把 **PDA 挂载行丢了**（`OrDroid_MobileObject` 里 `OD0100000005` 组原 seq 25 的 SMTKittingAudit 不见了，现在组内最大 seq=24）。

> 翻译表 = `SysText`（`TextOwner`=归属、`TextModule`=字段/控件名、`Text1`=英文、`Text2`=简体中文、`Text3`=繁体）。页面字段标题、按钮文字、网格列头**全靠 `SysText.Text2`**。

**已修（正式库 jiban-mes-prod）**：

| 功能 | TextModule | 中文 |
|---|---|---|
| 套料核对 | SMTKittingAudit / SlotTotal / SlotOK / AbnormalCount / SlotDataIssue / ReplaceCount / KittingResult / KittingList / KittingScan / KittingOK / AbnormalList | SMT套料检查 / 站位总数 / 正常数 / 异常数 / 数据问题 / 替代料 / 结论 / 差异明细 / 核对 / OK放行 / 异常清单 |
| 套料核对 | BOMProductName（新建精确大小写行 `STX10000D9LD`） | 正确料号 |
| 替代料网格 | SubstituteList / SubNeedQty / SubBomQty / SubIssuedQty / GridSubstitute / GridSubstituteClear | 替代料使用情况 / 需求 / BOM/板 / 已发 / 替代料刷新 / 清空替代料网格 |

> ⚠️ **大小写坑**：`BOMProductName` 与老对象的 `BomProductname` 只差大小写。SQL 比较大小写不敏感，部署脚本的 UPDATE 会命中老行，导致新列没有自己的翻译行；客户端按名字精确取列头就取不到。模板已改成 `COLLATE Latin1_General_BIN2` 精确匹配。
> 原值备份在 `var/systext_kitting_backup.tsv`（回滚就是把 Text2 写回 NULL）。

**同步改的交付物**：`config/MobileObject.insert.sql.tpl`（加标题文案 + BOMProductName 精确匹配）、`config/verify.py`（UI 自检从 3 条文案检查扩到 12 条，防止再漏）。

**遗留**：**PDA 不挂载**（用户确认）：插件 `OD0100000005` 最多 24 个事务，正式库已挂满，IT 已提醒过，插第 25 项会被叫去删。功能只走 **PC 端**（`SysParameter` 页签组 `[MOBILETXN:上料缺漏查询PDA]`）。
> 模板已改：PDA 组已满 24 项时直接跳过 PDA 挂载（打印提示），避免下次重跑 UI 又插成第 25 项；`config/verify.py` 的挂载检查也改成「组满则允许不挂」。
> 11-26 那次手工重建把 11-25 挂的 seq 25 删掉了，正好把组恢复到 24 项 —— 这次不用补回。

## 2026-11-27 决策：门禁只保留在**换料**，上料撤销

**用户口径（最终）**：
- **上料不需要新增卡控** —— 核对结果对上料没用：没上料时核对全是"未扫描"，卡了等于不让上料；上对了核对是 OK，本来就不用拦；上错了核对是 NG，那是换料要处理的事。加上时序（上料那一刻还没有核对状态 → 走"未纳管"必然放行），上料那半边**已撤销**。
- **换料要保留门禁**：卡的是「**核对存在异常时，不允许换已经正常的料（正常换正常），必须先处理异常的站位**」。异常站位本身放行（修复通道）。

**已执行**：

| 库 | 上料 `PDA_SMTCheckMLotInput` | 换料 `PDA_SMTCheckMLotInput2` |
|---|---|---|
| 测试库 | ⛔ 已还原（不含门禁） | ✅ 已恢复（`proc/patched/PDA_SMTCheckMLotInput2.sql`） |
| 正式库 | 本来没插 | ❌ **未发布**（待补影子模式后发） |

- `config/verify.py` 的 Gate 检查项：上料=不得含门禁、换料=必须含门禁、判定过程必须在 → 两库 3/3 通过。
- `deploy.ps1` 的 Gate 分组只发换料一份；`rollback.ps1` 只回滚换料。
- 判定过程 `PDA_SMTKittingGateCheck`、3 张表、核对页面、报表全部保留。

**换料这套门禁的口径**（`PDA_SMTKittingGateCheck`，只读）：

| 序 | 条件 | 结果 |
|---|---|---|
| 1 | `SMTKittingGateEnabled` ≠ '1' | 放行（总开关，正式库=0） |
| 2 | 机台号归一化（空格/横线→下划线）、面别、站位转大写 | — |
| 3 | 传了工单号 → 按工单号重查 MOId | — |
| 4 | 站位为空 / 查不到工单 | 放行 |
| 5 | `SMTKittingRelease` 查不到（工单+机台+面别、未作废） | 放行（未纳管） |
| 6 | 状态行时间 < 本班次重置点（07:30/18:30） | 放行 |
| 7 | 状态行的贴片表 ≠ 当前贴站表 | 放行 |
| 8 | `ReleaseStatus=2`（品质已点 OK，无异常了） | 放行（随便换） |
| 9 | 当前站位在异常明细里（类型1/2、未作废） | 放行（**异常站位修复通道**） |
| 10 | 其余（正常站位 + 机台还有异常） | **拦截**：「该机台套料未通过（异常 N 处），仅允许处理异常站位。当前站位 [X] 不在异常清单内，请先完成套料核对。」 |
| 11 | 门禁自身报错 | 放行（fail-open，不锁产线） |

**已知冲突（待现场确认）**：换料过程本身有「扫描站位【错料】，请检查!」——**换不同料号会被拦死**。所以核对判出的类型2「料号不符」站位，我们的门禁放行但换料做不了（要改料号只能走卸料/人工）。若这块要闭环，得先明确"料号不符"类异常的处理路径。

**发布前必做**：影子模式 —— 已于 2026-11-27 补进 `PDA_SMTKittingGateCheck`：

- `SMTKittingGateShadowMode='1'`（正式库、测试库的值本来就是 1，但**之前没有任何过程读它**，等于空壳）：命中拦截时**只记录不拦**，往 `SMTKittingReleaseLog` 写一条 `ConfirmSource='SYS_SHADOW'` 的记录（记机台、面别、站位、异常数、应拦截原因），现场无感，事后可统计"如果真拦会拦多少次、拦在哪些站位"。
- `SMTKittingGateShadowMode='0'` → 真拦。
- 报表侧同步过滤：`PDA_SMTKittingLogQueryDoMethod` / `PDA_SMTKittingShiftSummaryQueryDoMethod` 的 `ConfirmSource` 条件改成 `NOT IN ('SYS_PUSH','SYS_SHADOW')`（影子记录不进核对流水报表，需要时直接查流水表）。
- 测试库已验证（造临时状态行：机台 TEST_01/A面/NG，异常站位 X1）：
  | 场景 | 结果 |
  |---|---|
  | 换异常站位 X1 | 放行（修复通道） ✔ |
  | 换正常站位 X2（影子模式开） | 放行 + 写 1 条 SYS_SHADOW ✔ |
  | 关影子模式再换 X2 | **真拦**，提示「该机台套料未通过（异常 3 处），仅允许处理异常站位。当前站位 [X2] 不在异常清单内，请先完成套料核对。」 ✔ |
- **正式库换料门禁暂不发布**（用户决定：先补代码、观察后再发）。发的时候要连新版 `PDA_SMTKittingGateCheck` 一起发（正式库那份还是旧的、没有影子模式分支）。

## 2026-11-27 交互改版：扫机台号即核对，不点按钮

用户要求：**机台号上挂核对动作，不用点「核对」按钮**。

**做法**（同插件已有套路 `MBO10000003H` 的 `MachineNumber → '[MachineScan]'`）：

| 对象 | 改动 |
|---|---|
| `MobileObjectParameter` | `MachineNumber.LinkToValueListParameter = '[KittingScan]'` → 输完/扫完机台号，客户端自动调 `KittingScan` |
| `MobileObjectMethod` | `KittingScan.IsHidden = 1` → 页面不再出「核对」按钮（方法本身留着给联动调用） |

结果：过程 `PDA_SMTKittingAudit` 不用改（`@I_Sender='KittingScan'` → Command=SCAN）。过程返回**结果集1 = 差异明细网格行**（`RefreshGridParameter='KittingList'` 刷网格）、**结果集2 = 统计字段行**（回填站位总数/正常数/异常数/数据问题/替代料/结论）—— 与联动方法「结果集1 刷网格、结果集2 回填」一致。

**代价**：每改一次机台号就落一条核对记录（同机台同面别的旧记录作废），原来点一次按钮落一条；机台号填错也会留记录。

已同步到正式库 `MBO100000195` 与测试库 `MBO10000018X`，`config/MobileObject.insert.sql.tpl` 也改了（参数段加 `Link` 列、`KittingScan` 改隐藏），`config/verify.py` 自检项改为「KittingScan 隐藏 + 机台号挂联动」，正式库 22/22 通过。

## 2026-11-27 界面改版：三个字段 + 回车清机台号 + 新消息 + 网格只读

用户要求（照旧「SMT 套料检查」`MBO1000000Y5` 的版面）：

| 要求 | 做法 |
|---|---|
| 新增三个字段 | 页面加 **产能/小时（Capacity，只读）**、**站位表名称（SMTMountName，只读）**；**机器编号（MachineNumber）本来就有**，位置对齐旧页面 |
| 字段大小一样 | `MobileObject` 布局改成 **三列 / 字段宽 76 / 间距 1**（跟 `MBO1000000Y5` 完全一致）；版面：工单号｜操作员｜产能/小时 → 站位表名称（`ControlLine=1` 独占一行）→ A/B面｜机器编号 → 只读统计 → 差异明细网格 |
| 机器编号回车完成后清空输入框 | 核对过程结果集 2 的 `MachineNumber` 回传**空串** → 客户端清框；真正的机台号另存隐藏参数 `KittingMachineNumber` |
| 比对完成消息 | `套料比对完成，全部正常（其中替代料 N 个），【料号】+【工单号】+【机器编码】，请确认后点 OK`（NG 时：`套料比对完成，异常 N 处，未通过：料号 + 工单号 + 机器编码。`；点 OK 后：`已点 OK，料号 + 工单号 + 机器编码，全部放行。`） |
| 网格只读 | `MobileObjectParameter.KittingList.IsReadOnly = 1` |

**机台号清空后怎么还能点 OK / 看异常清单**：三个方法（`KittingScan` / `KittingOK` / `AbnormalList`）的 `TxnParameter` 都加了 `KittingMachineNumber`，服务端优先用它定位机台；万一隐藏字段没回传，退回「本工单+面别最近一次核对记录上的机台号」兜底。

产能/小时口径跟旧页面一致：`SMTCapacity.StandardCapacity`，条件 = 产品 + 面别 + `LEFT(WorkCenterModel,2)=LEFT(机型,2)`。

**测试库实测**（工单 `001011242772` / 机台 `S37_01` / A 面，158 站位全正常、6 个替代料）：

```
结果集2: MOName=001011242772  MachineNumber=(空)  KittingMachineNumber=S37_01
         SMTMountName=PN515T600P9S13ABT  Capacity=351  SlotTotal=158  ReplaceCount=6  结论=通过
消息:    套料比对完成，全部正常（其中替代料 6 个），515T600P9S13 + 001011242772 + S37_01，请确认后点 OK。
点 OK:   已点 OK，515T600P9S13 + 001011242772 + S37_01，全部放行。（机台号框已空，靠隐藏字段定位成功）
```

正式库 `MBO100000195` 与测试库 `MBO10000018X` 均已发布，`config/verify.py` 加了 8 个新自检项，两库 UI **33/33 通过**。

## 验收标准进度（2026-11-25 测试库实测）

22 条里已验 **10 条**（#2 #3 #4 #5 #6 #7 #8 #19 #20 #22），9 条通过、#22 待决策。
逐条结果见 `TEST.md` 第 5.4 节。

## 已装到测试库的对象

- 表：`SMTKittingRelease`（状态，前缀 SKRE）、`SMTKittingReleaseItem`（异常明细，SKIT）、`SMTKittingReleaseLog`（流水，自增不登记）
- 过程：`PDA_SMTKittingAudit`（`@Command='SCAN'/'OK'`）、`PDA_SMTKittingAbnormalListDoMethod`、`PDA_SMTKittingGateCheck`
- 改造：`PDA_SMTCheckMLotInput`（第 123 行后插门禁）、`PDA_SMTCheckMLotInput2`（第 119 行后），回滚件 `proc/*.rollback.sql`
- 移动事务：`MBO10000018X` / `SMTKittingAudit` / 「（新）SMT套料检查」，3 方法 + 11 参数（4 输入 + 6 只读 + 1 网格）
- PDA 挂载：`OrDroid_MobileObject` → `OD0100000005` seq `25`
- PC 挂载：`SysParameter` `[MOBILETXN:上料缺漏查询PDA]` / `SMTKittingAudit` / ValueEx `8` / 「（新）SMT套料检查」
- 配置：`SMTKittingGateEnabled=1`（**正式库是 0**）、`SMTKittingGateShadowMode=1`、`SMTKittingGateResetTimes=07:30,18:30`、`SMTKittingGateAccessCode`（空）
- 报表过程：`PDA_SMTKittingLogQueryDoMethod`（核对流水）、`PDA_SMTKittingOpenNGQueryDoMethod`（未闭环NG）、`PDA_SMTKittingShiftSummaryQueryDoMethod`（按班汇总）
- 推送过程：`PDA_SMTKittingShiftPushDoMethod`（企业微信群机器人，复用 `API_SendWXGroupMsg`）
- 报表元对象：插件 `SKRP ` / `SysMetadata` `MTD1000002EY`（`SMTKittingAuditReport`）/ 3 个元字段组（核对流水 / 未闭环NG / 按班汇总）+ 12 个查询条件 + 4 个按钮（按班汇总组多一个「按班推送」）
- 推送配置：`SMTKittingPushEnabled=0`（关）、`SMTKittingPushWXKey`（空）、`SMTKittingPushWorkCodes`（空）

## 部署（按功能分）

```powershell
powershell -File deploy.ps1 -Env jiban-mes-test -All -Verify   # 装测试库 + 自检
powershell -File deploy.ps1 -Env jiban-mes-prod -All -DryRun   # 正式库演练
powershell -File deploy.ps1 -Env jiban-mes-test -List          # 看功能清单
powershell -File rollback.ps1 -Env jiban-mes-test -Feature Gate # 回滚门禁
```

功能分组（依赖自动补装）：`Table`（表+登记）→ `Core`（配置+5 个过程）→ `Gate`（改造 2 个上料过程）/ `UI`（界面挂载）/ `Report`（报表）/ `Push`（推送配置）。
执行顺序：`Table` → `Core` → `Gate`/`UI`/`Report`/`Push`。界面与报表的 ID 由 `config/gen_config.py` 按目标库实时算（见 `config/generated/`）。
`-Verify` 跑 `config/verify.py` 逐项自检（31 项）。

## 测试数据

工单 `001011222195` / `MOD10000JRGI`、机台 `S29_01`、面别 `B`、产品 `PRD10000LID8`、贴片表 `SMT100001N4K`（40 站位）、工号 `2009595`。异常站位 `112`/`131`/`132`…（39 个，全"未扫描"）；正常站位 `111`（会被拦）。当前状态 NG。

报表专用种子数据：`testdata/seed_report_testdata.sql`（已灌进测试库，可重跑，幂等）。覆盖 4 个班次 × 6 台机，含 NG/OK/待点OK/班次重置/跨班遗留未闭环 5 种结论。

## 状态语义

`ReleaseStatus`：无记录=未纳管(放行)；0=已扫描无异常待点OK(拦)；1=NG(异常站位放行，其余拦)；2=OK(放行)。
流水 `ResultStatus`：1=NG、2=OK、3=扫描无异常待确认、0=班次重置放行。
流水 `ClosureStatus`：1=未闭环、2=已闭环、0=不适用。
流水 `ConfirmSource`：`EMP`=品质人工、`SYS_RESET`=班次重置、`SYS_PUSH`=按班推送标记（报表里已过滤掉）。

## 八个坑（别再踩）

1. **PC 端挂载靠 `SysParameter` 的 `[MOBILETXN:...]` 参数组**，不是 `OrDroid_MobileObject`（那个只管 PDA）。顺序按 `ParameterValueEx` **字符串**排，"8" 才是末位。组名中文要逐字符对，`LIKE '[MOBILETXN:%]'` 因 `[` 是通配符而失效。
2. **元数据 ID 必须按目标库实时算**：正式库计数器比测试库大，硬编码会撞到别人的对象（`MBO10000018X` 在正式库=老化柜负载维保）。
3. **数据前提已确认**：正式库 `MOLotOnRecord` 每天 2~5 万行在写（历史方案说的"断档"只是测试库的现象，测试库数据停在 2026-11-05）。
4. **`SELECT TOP 1 @var = ...` 查不到行时变量不会被置空**，会拿上一轮的旧值继续用 → 更新到别的记录上。凡是"查一次再决定插还是改"的写法，前面必须先 `SET @var = ''`。这一条在 `testdata/seed_report_testdata.sql` 和 `config/ReportMetadata.insert.sql.tpl` 里都踩过。
5. **本库 SQL Server 不认 `DECLARE @c CURSOR`**（报 `Incorrect syntax near the keyword 'FOR'`），游标名不能带 `@`；另外 `AS Proc` 里的 `Proc` 是保留字，别拿来当列别名。
6. **`SUM()` 聚合空集返回 NULL**（`COUNT` 返回 0），拼字符串会整条变 NULL。汇总一律 `ISNULL(SUM(...), 0)`。
7. **上料过程的工单号写死拼 `'00'`**：`PDA_SMTCheckMLotInput` / `Input2` 里都是 `WHERE MOName = '00' + @MOName`，界面必须传 **10 位**工单号（`1011222195`）。传 12 位会拼成 14 位查不到，`@MOId` 退化成默认值 `'0'`，后面机台校验就误报「存在非当前工单上料记录」（报错末尾会带 `B0`，`0` 就是退化的 MOId）。
8. **上料是两步扫描**：第一扫站位条码（服务端回填站位），第二扫批号。门禁判在第二步，此时 `SLotNO` 才有值。第一步会被「该站位已有上料记录，只用换料程序」这类原有规则挡住，跟门禁无关。

## 本轮踩的坑 → 已经沉淀进技能

| 坑 | 沉淀到哪 |
|---|---|
| `SELECT TOP 1 @var` 查不到行不置空 → 拿旧值改错记录 | `stored-procedure-rules` 第 8.1 条 |
| `SUM()` 空集返 NULL → 拼串整条变 NULL | `stored-procedure-rules` 第 8.2 条 |
| `DECLARE @c CURSOR` 本库不认（游标名不能带 @） | `stored-procedure-rules` 第 8.3 条 |
| 别名用 `Proc` 等保留字 → 语法错误 | `stored-procedure-rules` 第 8.4 条 |
| 查询元对象（报表）怎么建、怎么挂 | **新技能** `.claude/skills/dev-report-metadata/SKILL.md` |
| 测试库 ≠ 快库，别拿重扫描当快速回归 | `sql-query-safety` 第三条第 7 点 + `.claude/rules/sql-query-safety.md` |

## 待办

- 客户给品质权限码 → 设移动事务 + 3 个方法的 `AccessCode`（正式库已发布，权限码还没填）
- 正式库发上料管控（Gate）：`deploy.ps1 -Env jiban-mes-prod -Feature Gate`（先 `-DryRun`）。**发之前必须先补影子模式**，否则一装就真拦
- 正式库发报表 + 推送：`deploy.ps1 -Env jiban-mes-prod -Feature Report,Push`（报表元对象建了也要挂 `SysMenu` 才看得见）
- 客户给企业微信群机器人 Key + 接收人工号 → 填 `SMTKittingPushWXKey` / `SMTKittingPushWorkCodes`，再把 `SMTKittingPushEnabled` 改 `1`
- 定报表挂在哪个用户组/菜单组 → 补 `SysMenu` 挂载（`config/ReportMenu.insert.sql.tpl` 待写）
- ⚠️ **影子模式已实现但正式库还没用上**：`SMTKittingGateShadowMode=1` 的分支在 2026-11-27 已补进 `PDA_SMTKittingGateCheck`（测试库验证过），但正式库那份过程还是旧的；发换料门禁时要连新版一起发
- 客户确认 PC 端与 PDA 端都要这个功能（原始确认稿说"PDA 上也会多出这个按钮"，现按两处都做）
