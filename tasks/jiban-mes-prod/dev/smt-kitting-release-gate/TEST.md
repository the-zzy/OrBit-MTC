# SMT 套料检查放行门禁 —— 完整测试步骤

> 库：`jiban-mes-test`（测试）　正式库 `jiban-mes-prod` **本轮不动**
> 交付目录：`tasks/jiban-mes-prod/dev/smt-kitting-release-gate/`
> 配套：`README.md`（怎么装）　`STATUS.md`（当前状态 / 待办）

---

## 0. 前提与约定

| 项 | 值 |
|---|---|
| 工单 | `001011222195` / `MOD10000JRGI` |
| 机台 | `S29_01`（真实样例）；`S29_02`~`S29_06` 为报表种子数据用 |
| 面别 | `B` / `A` |
| 产品 | `PRD10000LID8` |
| 贴片表 | `SMT100001N4K`（40 站位，正常站位 `111`，异常站位 `112`/`131`/`132`… 共 39 个"未扫描"） |
| 工号 | `2009595` |
| 班次 | D 班 07:30~18:30，N 班 18:30~次日 07:30；报表一律按**班次日期**过滤 |

**执行命令统一在交付目录下跑**（`deploy.ps1` 用的相对路径）。

> ⚠️ **不要拿 `PDA_SMTKittingAudit` 的 SCAN 当快速回归**：它在测试库要跑 5 分钟以上（`MOLotOnRecord` 全量比对）。
> 门禁回归用第 5 节的轻量路径（直接调 `PDA_SMTKittingGateCheck`）。

---

## 1. 部署（幂等，可反复重跑）

```powershell
cd tasks/jiban-mes-prod/dev/smt-kitting-release-gate

# 看功能清单（各功能包含哪些步骤）
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -List

# 演练，不落库
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -All -DryRun

# 正式装 + 装完自检
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -All -Verify
```

**期望**：每步输出 `committed`，最后 `=== done`；`config/generated/jiban-mes-test.*.sql` 两份都生成成功（ID 按测试库实时算）。
`-Verify` 输出 `=== 31/31 通过`。

**只装单个功能**（依赖会自动补装）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature UI -Verify
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature Gate
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature Report
```

**回滚门禁**（把两个上料过程还原成改造前）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-test -Feature Gate -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-test -Feature Gate
```

> 不回滚时的应急开关：把 `SysParameter` 的 `SMTKittingGateEnabled` 改成 `0`，门禁立即完全放行，不用动过程。

**装完核对**（应该都有行）：

```sql
SELECT OBJECT_NAME(object_id) FROM sys.objects
WHERE type='P' AND name LIKE 'PDA_SMTKitting%';
-- 期望 7 个：Audit / AbnormalListDoMethod / GateCheck / LogQueryDoMethod /
--            OpenNGQueryDoMethod / ShiftSummaryQueryDoMethod / ShiftPushDoMethod
SELECT COUNT(*) FROM SysMetadata WHERE MetadataName='SMTKittingAuditReport';   -- 1
SELECT COUNT(*) FROM SysMetadataFieldGroup g JOIN SysMetadata m
  ON RTRIM(g.MetadataId)=RTRIM(m.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport';   -- 3 个页签
SELECT ParameterName, ParameterValue FROM SysParameter WHERE ParameterName LIKE 'SMTKittingPush%';
```

---

## 2. 造数（报表专用种子数据，幂等）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ..\..\..\..\scripts\proc_sql.ps1 `
  -Env jiban-mes-test -Action put -File testdata\seed_report_testdata.sql
```

**造出来的数据**（重跑会先删 `SEED:` 开头的流水再插）：

| 班次日期 | 班次 | 机台 | 面别 | 结论 | 异常 | 闭环 | 备注 |
|---|---|---|---|---|---|---|---|
| 11-23 | D | S29_06 | B | NG | 8 | 未闭环 | 老遗留，跨班没人管 |
| 11-24 | D | S29_01 | B | NG | 39 | 未闭环 | 真实跑出来的数据（保留） |
| 11-24 | D | S29_02 | A | NG | 3 | 已闭环 | NG 之后又点了 OK |
| 11-24 | D | S29_03 | A | 待点OK | 0 | — | 扫描无异常等品质点 OK |
| 11-24 | D | S29_04 | B | OK | 0 | — | 已点 OK 放行 |
| 11-24 | N | S29_01 | B | NG | 12 | 未闭环 | 夜班又扫出 NG |
| 11-24 | N | S29_01 | B | 班次重置 | 0 | — | 重置标记（让 11-24 D 那行显示"班次已重置=是"） |
| 11-25 | D | S29_05 | A | NG | 5 | 未闭环 | 今天的 NG |

同时补了 5 条 `SMTKittingRelease` 当前状态（S29_01 保留原有的 NG）。

---

## 3. 报表三层验收（直接 EXEC）

```sql
-- L1 核对流水：期望 8 行
EXEC dbo.PDA_SMTKittingLogQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25';

-- L2 未闭环 NG：期望 4 行（S29_05 / S29_01-N / S29_01-D / S29_06）
EXEC dbo.PDA_SMTKittingOpenNGQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25';

-- L3 按班汇总：期望 4 行（11-25 D / 11-24 N / 11-24 D / 11-23 D）
EXEC dbo.PDA_SMTKittingShiftSummaryQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25';
```

### 3.1 L1 核对流水 —— 逐列看

| 列 | 期望 |
|---|---|
| 班次日期 / 班次 | `2026-11-24` / `D班(07:30-18:30)`；`2026-11-24` / `N班(18:30-次日07:30)` |
| 核对来源 | `品质核对` / `班次重置` |
| 确认人 | 人工显示工号 `2009595`；系统行显示 `系统自动刷新` |
| 核对结论 | `NG-不通过` / `OK-已放行` / `待点OK` / `班次重置放行` |
| 异常数 | 39 / 3 / 0 / 12 / 5 / 8 对应各行 |
| 闭环状态 | `未闭环` / `已闭环` / `不适用` |
| 备注 | 保留原始 Remark |

### 3.2 L2 未闭环 NG

| 列 | 期望 |
|---|---|
| 行数 | 4（只有 NG 且未闭环的行；OK / 待点OK / 已闭环的不出现） |
| 门禁当前状态 | `仍拦截(NG)` / `待点OK`（当前 `SMTKittingRelease` 里的状态） |
| 班次已重置 | 11-24 D 的 S29_01 = `是`（后面有 18:31 的重置行）；其余 `否` |
| 已等待分钟 | 随当前时间递增 |

### 3.3 L3 按班汇总

| 班次 | 扫描机台数 | 扫描台次 | NG次数 | 未闭环数 | 异常总数 | 闭环率 |
|---|---|---|---|---|---|---|
| 11-25 D | 1 | 1 | 1 | 1 | 5 | 0.00 |
| 11-24 N | 1 | 1 | 1 | 1 | 12 | 0.00 |
| 11-24 D | 4 | 4 | 2 | 1 | 42 | 50.00 |
| 11-23 D | 1 | 1 | 1 | 1 | 8 | 0.00 |

### 3.4 过滤条件逐个试

```sql
-- 只看 D 班
EXEC dbo.PDA_SMTKittingLogQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25', @ShiftCode='D';   -- 期望 6 行
-- 只看某台机
EXEC dbo.PDA_SMTKittingOpenNGQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25', @MachineNumber='S29_01';  -- 期望 2 行
-- 只看某个工单
EXEC dbo.PDA_SMTKittingLogQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25', @MOName='001011222195';  -- 期望 8 行
-- 只看 NG
EXEC dbo.PDA_SMTKittingLogQueryDoMethod @BeginDate='2026-11-23', @EndDate='2026-11-25', @ResultStatus='1';  -- 期望 5 行
-- 日期倒置 → 应报错
EXEC dbo.PDA_SMTKittingLogQueryDoMethod @BeginDate='2026-11-25', @EndDate='2026-11-23';
-- 期望无结果集，@I_ReturnMessage = 'ServerMessage:开始日期不能晚于结束日期!'
-- 不传日期 → 默认近 7 天
EXEC dbo.PDA_SMTKittingLogQueryDoMethod;   -- 期望 8 行（种子数据全在近 7 天内）
```

---

## 4. 报表界面验收（挂菜单之后）

菜单**还没挂**（等客户定用户组）。挂上之后：

1. 打开「SMT套料检查报表」，应有 **3 个页签**：核对流水 / 未闭环NG / 按班汇总。
2. 三个页签各自的查询条件框：`核对流水` 6 个（起止日期、班次、机台、工单号、结论）、`未闭环NG` 3 个（起止日期、机台）、`按班汇总` 3 个（起止日期、班次）。
3. 点查询 → 网格列名 = 第 3 节 SQL 返回的列名，列序一致。
4. `按班汇总` 页签应有 **两个按钮**：「按班汇总」「按班推送」。

> 挂载方法见 `config/ReportMenu.insert.sql.tpl`：`{{PLUG_ID}}` 要从 `config/generated/jiban-mes-test.ReportMetadata.insert.sql` 里把 `SPI_ID` 抄过来（同一个插件，不能另生成）。

---

## 5. 门禁回归（轻量路径）

> 这一节验证的是**改过的** `PDA_SMTKittingAudit`（末尾加了按班推送钩子）和两个上料过程的门禁块。

```sql
-- 5.0 先把状态行的时间挪到当前班次（模拟"本班刚扫过"）
--     不挪的话门禁会按"班次已过"直接放行（这是设计行为，验收标准 #10/#12），
--     种子数据里的 NG 是 2026-11-24 的，已经过班次了
UPDATE dbo.SMTKittingRelease
SET     ModifyDate = GETDATE(),
        ScanTime = GETDATE(),
        ReleaseStatus = 1,
        AbnormalCount = 39
WHERE   MOId = 'MOD10000JRGI' AND MachineNumber = 'S29_01' AND Side = 'B' AND IsCancel = 0;
-- 期望 1 行受影响

-- 5.1 门禁判定：正常站位 111 → 拦；异常站位 112 → 放行
DECLARE @b BIT = 0, @m NVARCHAR(500);
EXEC dbo.PDA_SMTKittingGateCheck @MOId='MOD10000JRGI', @MachineNumber='S29_01', @Side='B',
     @SMTMountId='SMT100001N4K', @SLotNO='111', @IsBlocked=@b OUTPUT, @BlockMessage=@m OUTPUT;
SELECT @b AS IsBlocked, @m AS BlockMessage;
-- 期望 IsBlocked=1，提示"该机台套料未通过（异常 39 处），仅允许处理异常站位。当前站位 [111] 不在异常清单内，请先完成套料核对。"

DECLARE @b2 BIT = 0, @m2 NVARCHAR(500);
EXEC dbo.PDA_SMTKittingGateCheck @MOId='MOD10000JRGI', @MachineNumber='S29_01', @Side='B',
     @SMTMountId='SMT100001N4K', @SLotNO='112', @IsBlocked=@b2 OUTPUT, @BlockMessage=@m2 OUTPUT;
SELECT @b2 AS IsBlocked;    -- 期望 0（放行，异常站位是修复通道）

-- 5.2 总开关关掉 → 完全放行
UPDATE SysParameter SET ParameterValue='0' WHERE ParameterName='SMTKittingGateEnabled';
-- 再跑 5.1 的 111 → 期望 IsBlocked=0
UPDATE SysParameter SET ParameterValue='1' WHERE ParameterName='SMTKittingGateEnabled';   -- 改回来

-- 5.3 异常清单
EXEC dbo.PDA_SMTKittingAbnormalListDoMethod @MOId='MOD10000JRGI', @MachineNumber='S29_01', @Side='B';
-- 期望 39 行，五列：机台编号 / 站位 / 工单号 / 正确料号 / 当前料号
```

**PDA 端实机验证**（需要 PDA）：

| 场景 | 期望 |
|---|---|
| 上料 · 正常站位 111 | **拦截**，提示同上 |
| 上料 · 异常站位 112 | 放行，继续走原批号校验 |
| 换料入口（`Input2`）· 111 | **同样拦截**，绕不过 |
| 门禁自身出错 | fail-open 放行，不锁产线 |

---

## 5.4 验收标准逐条实测结果（2026-11-25 测试库）

> 结论：**22 条里已验 10 条**，其中 9 条通过、1 条待决策（#22 影子模式代码未实现）。
> 数据：工单 `001011222195` / `MOD10000JRGI`，机台 `S29_01`，面别 `B`，贴片表 `SMT100001N4K`（40 站位），工号 `2009595`。

| # | 验收项 | 怎么测的 | 结果 |
|---|---|---|---|
| 2 | NG 后正常站位上料被拦 | PDA 上料扫站位 111 → 扫条码 | ✅ 拦，提示「该机台套料未通过（异常 39 处），仅允许处理异常站位。当前站位 [111] 不在异常清单内，请先完成套料核对。」 |
| 3 | NG 后异常站位上料放行 | 复扫后 111 进异常清单 → 上料 111 → 成功 | ✅ 放行，写入 `MOLotOnRecord` |
| 5 | 异常未清零强行点 OK 被拒 | 异常 39 时点「OK放行」 | ✅ 拒绝，状态仍为 NG |
| 6 | 换料入口在 NG 期间同样被拦 | SMT 换料（`SMT PutMaterial2`）扫站位 111 → 扫条码 | ✅ 拦，报错文案与上料一致 |
| 4 | 异常清零后点 OK → 状态 2、全部放行 | 补齐 39 个站位在机记录 → 复扫 → 点 OK放行 | ✅ 流水 RoundNo 21 = 待点OK（站位 40/正常 40/异常 0），RoundNo 22 = OK；状态行 `ReleaseStatus=2`、`AbnormalCount=0` |
| 7 | 贴片表更换后绿灯失效 | `PDA_SMTKittingGateCheck` 传不同 `SMTMountId` | ✅ 放行（视为未纳管） |
| 8 | 换工单后状态不继承 | 传不同 `MOId` | ✅ 放行 |
| 19 | 重扫同一机台结果一致 | 同一组入参连续调两次 | ✅ 两次判定与文案完全相同 |
| 20 | 同一机台连扫两次不重复 | 查 `SMTKittingRelease` | ✅ 19 条历史行全部 `IsCancel=1`，有效行始终 1 条 |
| 22 | 影子模式命中时只记日志不拦 | — | ⚠️ **未实现**：`SMTKittingGateShadowMode` 写进了库但没有任何过程读它，门禁现在是真拦 |

### 5.4.0 替代料口径（2026-11-25 修正，正式库数据验证）

新核对要替代旧的「SMT 套料检查」，判定必须和旧过程一致。旧过程 `PDA_SMTOnLineVerify` 对替代表（`SMTMountItemReplace`）里登记过的料是**放行**的，只提示「下一站有替代料，请核对料站表」。新核对原先把它判成异常 3，会把好机台判成 NG。

改后：`AbnormalType=3` 只做标记，**计入正常数**、不写异常明细、不进 `AbnormalCount`；页面上单列「替代料」计数。

正式库复核（工单 `001011268968` / `MOD10000KC1Q`，机台 `S23_01`，A 面，贴片表 `SMT100001QNU` 143 站位）：

| 项 | 值 |
|---|---|
| 站位总数 | 143 |
| 正常（料号完全一致） | 115 |
| 替代料 | 28 |
| 未扫描 | 0 |
| 料号不符 | 0 |

改前 → 异常 28 处不通过；改后 → 异常 0、正常 143、替代料 28，通过。

### 5.4.1 界面上已验证的按钮

「（新）SMT套料检查」（PC 端 `ABNOR` 插件末位 / PDA `SMT 上料` 明细末位）：

| 按钮 | 行为 | 验证 |
|---|---|---|
| 核对 | 扫机台 + 工单号 → 全量比对 → 刷「差异明细」网格 + 回填 5 个只读统计 | ✅ 异常 39 → 网格 39 行 |
| 异常清单 | 只刷网格，不重新比对 | ✅ 39 行，五列 |
| OK放行 | 异常清零 → 状态 2；异常未清零 → 拒绝 | ✅ 两个分支都验过 |

### 5.4.2 界面上被原有规则挡住、不是门禁的问题

| 报错 | 出处 | 说明 |
|---|---|---|
| `资源 [A4012873N] 未在系统中维护` | `PDA_SMTCheckMLotInput` 资源校验 | 客户端没解析出 `ResourceId`。测试库已补 `Resource` 行（`RES1000002OQ`），但 PDA 本地资源清单要重登才刷新 |
| `机台编号 [S29_01] 存在非当前工单 [001011222195] 上料记录` | 同上，机台校验 | **工单号位数不对**：过程写死 `MOName = '00' + @MOName`，界面要传 **10 位** `1011222195`。传 12 位会拼成 14 位查不到，`@MOId` 退化成 `'0'` |
| `工位：[111],已有上料记录，只用换料程序进行换料扫描!` | 同上，换料校验 | 站位已有上料记录。要重新上料先走卸料 |
| `say{Erorr.wav}钢网没有进行清洗扫描,请做清洁再上料!` | `SMT_OffLineToolCheck` | S29 线 60 分钟内没有钢网清洗扫描记录（`ToolClear`）。测试库已补一条 |

### 5.4.3 本轮造的数据（测试库，可重跑）

| 数据 | 位置 | 说明 |
|---|---|---|
| `A4012873N` 资源 | `Resource` | `RES1000002OQ` |
| S29 钢网清洗扫描 | `ToolClear` | `TCL00000L5RA`，60 分钟内有效（会过期） |
| 39 个站位的在机上料记录 | `MOLotOnRecord` | 批号 `SEED-KIT-<站位号>`，`LotProductId` = BOM 料号 |
| 卸掉 111 的上料记录 | `LotOnSMT` / `MOLotOnRecord` | 走业务过程 `PDA_SMTUnloadMaterial` |

---

## 6. 推送验收

### 6.1 演练（不真发，看文案）

```sql
EXEC dbo.PDA_SMTKittingShiftPushDoMethod @BeginDate='2026-11-24', @EndDate='2026-11-24', @ShiftCode='D', @DryRun=1;
```

**期望**：返回 1 行，`推送结果=演练`，`推送内容` 形如：

```
【SMT套料检查】2026-11-24 D班(07:30-18:30) 汇总
扫描机台 4 台，NG 2 次，未闭环 1 项，异常合计 42 处
未闭环明细：
1. S29_01 B面 工单001011222195 异常39处 首次NG 2026-11-24 17:37 已等待963分钟
```

### 6.2 默认关着（不会误发）

```sql
EXEC dbo.PDA_SMTKittingShiftPushDoMethod @BeginDate='2026-11-24', @EndDate='2026-11-24', @ShiftCode='D';
-- 期望：无结果集，@I_ReturnMessage = "按班推送未启用（SMTKittingPushEnabled<>1）。"
```

### 6.3 真发（**需要客户给群机器人 Key**）

```sql
UPDATE SysParameter SET ParameterValue='<群机器人Key>' WHERE ParameterName='SMTKittingPushWXKey';
UPDATE SysParameter SET ParameterValue='<要@的工号,逗号分隔>' WHERE ParameterName='SMTKittingPushWorkCodes';
UPDATE SysParameter SET ParameterValue='1' WHERE ParameterName='SMTKittingPushEnabled';
```

再跑 6.1 的语句（去掉 `@DryRun=1`）→ **期望群里收到一条消息**，返回 `推送结果=已推送`。
库里会多一条 `ConfirmSource='SYS_PUSH'` 的流水（防重复推送用，报表已过滤掉）。

**再点一次同一班次** → 期望 `推送结果=已推送过`，不重复发。

### 6.4 自动推送（新班次第一次作业时推上一班）

`PDA_SMTKittingAudit` 的 SCAN 分支末尾会检查：当前班次是第一次作业、且上一班还没推过 → 自动推上一班。

验证方式：**改系统时间**跨过 07:30 或 18:30 → 做一次扫描 → 看上一班有没有被推。测试库不方便改时间的话，
直接调过程模拟：

```sql
EXEC dbo.PDA_SMTKittingShiftPushDoMethod;    -- 不传日期 = 自动推"刚刚结束的上一班"
-- 当前时间 09:xx → 推 11-24 的 N 班；20:xx → 推当天的 D 班；03:xx → 推前一天的 D 班
```

---

## 7. 正式库部署前检查清单

正式库目前**零改动**（已核对：prod 里 `SMTKitting*` 表 0 张、`PDA_SMTKitting%` 过程 0 个）。

| # | 检查项 | 状态 |
|---|---|---|
| 1 | 客户授权执行正式库部署 | ⬜ 待客户 |
| 2 | 品质权限码（`SMTKittingGateAccessCode` + 移动事务/方法 `AccessCode`） | ⬜ 待客户 |
| 3 | 企业微信群 Key + 接收人 | ⬜ 待客户 |
| 4 | 报表挂哪个用户组 / 菜单组 | ⬜ 待客户 |
| 5 | **影子模式要不要补**（`SMTKittingGateShadowMode` 写进库但没人读，门禁现在是真拦） | ⬜ 待用户决定 |
| 6 | 正式库 `MOLotOnRecord` 上第一次跑全量比对的耗时 | ⬜ 待实测 |

演练 → 正式：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -All -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -All
```

**正式库上线后建议按 plan 的灰度走**：P2 移动对象只挂 1~2 条线 → P3 影子模式跑 1~2 周 → P4 才开真拦截。
当前 `SMTKittingGateEnabled=1` 一装就是真拦截，**如果影子模式不补，等于跳过了 P3**。

---

## 8. 出问题怎么查

| 症状 | 查哪 |
|---|---|
| 报表界面打不开 | `SysPlugIn.PluginCommand='SKRP '` 有没有 → `SysMetadata.MetadataId` 对不对 → `SysMetadataMethod.SQLDoMethod` 的过程存在吗 |
| 报表列名不对 | 取数过程的结果集别名；网格列**不由** `SysMetadataQuery` 决定 |
| 查询条件传不进去 | `MainViewParameter` 和过程参数名不一致 |
| 报表点查询报"对象名无效" | `SQLDoMethod` 的过程没装（先看第 1 节核对） |
| 推送没发出去 | `SMTKittingPushEnabled`=1？`SMTKittingPushWXKey` 非空？先跑 6.1 演练看文案 |
| 推送发了两遍 | 检查有没有别的班次也有 `SYS_PUSH` 标记；标记行是防重的唯一依据 |
| 门禁不拦 | `SMTKittingGateEnabled`=1？`SMTKittingGateShadowMode` 当前**不起作用** |
| 门禁拦了正常站位 | 看 `SMTKittingRelease` 里该机的 `ReleaseStatus` 和 `AbnormalCount` 是否是预期值 |
| 过程报"对象名无效" | 该过程没装或没 ALTER 成功；看 `deploy.ps1` 的步骤输出 |
