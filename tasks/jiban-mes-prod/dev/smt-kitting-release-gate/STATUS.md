# SMT 套料检查放行门禁 —— 当前状态（压缩交接）

> 2026-11-25　目标库 `jiban-mes-prod`（基板正式）　开发库 `jiban-mes-test`
> 交付目录 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/`　详细说明见 `README.md`，设计见 `plan.md`，**测试步骤见 `TEST.md`**

## 需求一句话

品质扫一次机台号 → 系统拿 `MOLotOnRecord`（在机）跟料站表 `SMTMountItem` 全量比对 → 一次列出全部异常；有异常即 NG，NG 期间只有异常站位能上料；每班 07:30/18:30 自动清空状态。

## 进度

| 步 | 内容 | 状态 |
|---|---|---|
| 1 | 3 张表 + 元对象登记 | ✅ 测试库已建并验收，**正式库已装** |
| 2 | 3 个新过程（扫描落库 / 点OK / 清单 / 门禁判定） | ✅ 测试库已跑通，**正式库已装** |
| 3 | 门禁接入 `PDA_SMTCheckMLotInput` / `Input2` | ✅ 测试库实测拦截生效（上料 + 换料两个入口都验过）；**正式库未装**（按要求先不发管控） |
| 4 | 界面挂载（移动事务 + PDA/PDA系统参数两处） | ✅ 测试库已装并验过；**正式库已装**（`MBO100000195`，PDA seq 25 / PC ValueEx 8，两处都末位） |
| 5 | MES 报表 + 企业微信推送 | ✅ 报表三层已建并跑通（测试库）；推送已建，**群 Key 待客户**，开关默认关。**正式库未装** |
| 5b | 报表菜单挂载 | ⬜ **待定用户组**（元对象已建，没挂 `SysMenu`，挂不上就看不见） |
| 6 | 正式库部署 | 🟡 **已发布核对功能**（Table+Core+UI，2026-11-25）；门禁改造与报表待发 |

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
- ⚠️ **影子模式没实现**：`SMTKittingGateShadowMode` 写进了库但**没有任何过程读它**，门禁现在是真拦。plan 的 P3 影子模式（原意先只记录不拦、跑 1~2 周）等于跳过了 —— 要不要补由用户定
- 客户确认 PC 端与 PDA 端都要这个功能（原始确认稿说"PDA 上也会多出这个按钮"，现按两处都做）
