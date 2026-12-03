# SMT 套料检查放行门禁 —— 交付说明

> 目标库：`jiban-mes-prod`（基板 MES 正式）　开发与验证库：`jiban-mes-test`
> 计划：[plan.md](plan.md)　需求来源：客户工作台计划模式最终确认稿（2026-11-24）
> 测试步骤：[TEST.md](TEST.md)　当前状态：[STATUS.md](STATUS.md)

---

## 一、当前进度

| 阶段 | 内容 | 状态 |
|---|---|---|
| 1 | 三张表 + 元对象登记 | ✅ 已在测试库建好并验收 |
| 2 | 只读比对过程 + 落库 + OK + 清单 + 门禁判定 | ✅ 已在测试库部署并跑通端到端 |
| 3 | 把门禁插进 `PDA_SMTCheckMLotInput` / `Input2` | ✅ 已在测试库改造并实测拦截生效（正式库待授权） |
| 4 | 移动对象与 ABNOR 界面配置 | ✅ 两处挂载都已在测试库装好 |
| 5 | MES 报表 + 企业微信推送 | ✅ 报表三层 + 推送过程已装测试库（推送开关默认关，等群 Key） |
| 6 | 新插件 `SMTK`（核对 + 撤销核对两个页签） | ✅ 测试库已验证并发正式库（2026-12-01）；普通插件 + OrDroid 插件都已装 |

## 一键部署（按功能分）

```powershell
# 看每个功能包含哪些步骤，不执行
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -List

# 全装 + 装完自检
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -All -Verify

# 只装某个功能（依赖会自动补装）
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature UI

# 正式库演练，不落库
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -All -DryRun
```

### 功能分组

| 功能 | 内容 | 依赖 |
|---|---|---|
| `Table` | 3 张业务表 + `SysObject` 元对象登记 | — |
| `Core` | 门禁配置项 + 5 个新过程（核对/OK/清单/门禁/推送） | `Table` |
| `Gate` | **改造 2 个上料过程**（插入门禁块）—— 改的是在线过程，最敏感 | `Core` |
| `UI` | 移动事务对象 + PDA/PC 两处挂载（ID 按目标库实时生成） | `Core` |
| `Plugin` | 新插件 `SMTK` + 撤销核对页面（移动事务 `SMTKittingCancel`） | `Core` `UI` |
| `Report` | 3 个报表取数过程 + 查询元对象（3 个页签） | `Table` |
| `Push` | **已撤**：2026-12-03 客户决定不做企微推送 | — |

`Core` 里的推送过程跟核对过程是绑的（核对结束会调它推上一班），所以归在 `Core` 而不是 `Push`。

`-Verify` 装完跑 `config/verify.py`，逐项检查表/过程/参数/挂载/按钮文案是否真的装上，输出 PASS/FAIL。

### 回滚

```powershell
# 把两个上料过程还原成改造前（门禁失效，其它对象仍在）
powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-test -Feature Gate

# 演练
powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-prod -Feature Gate -DryRun

# 回滚新插件 SMTK + 撤销核对页面（核对页签放回旧组「上料缺漏查询PDA」）
powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-test -Feature Plugin
```

回滚件是 `proc/PDA_SMTCheckMLotInput.rollback.sql`、`proc/PDA_SMTCheckMLotInput2.rollback.sql`（改造前的原始定义，已加 DROP 头，可重复执行）。

> 不回滚门禁时的应急手段：把 `SysParameter` 的 `SMTKittingGateEnabled` 改成 `0`，门禁立即完全放行，不用动过程。

---

## 一·补、新插件 `SMTK` 与「撤销核对」（2026-12-01）

**需求**：把 SMT 套料核对（新）从「上料缺漏查询PDA」插件里独立出来，发到**新插件**（普通插件 + OrDroid 插件），并加一个**撤销功能**。

### PC 端：普通插件 `SMTK`

| 项 | 值（正式库） |
|---|---|
| 插件 | `SysPlugIn` `SPI10000034L`，命令 `SMTK`，名称「（新）SMT套料核对」 |
| 类型 | `PluginType='5'`（移动事务），`PluginFileName='PluginMESMobile.dll'` |
| 绑定 | `PluginParameter='[MOBILETXN:SMT套料核对]'`（页签组名） |
| 页签 1 | `SMTKittingAudit`（核对，seq `1`）—— 由旧组 `[MOBILETXN:上料缺漏查询PDA]` **迁过来**，旧行已删 |
| 页签 2 | `SMTKittingCancel`（撤销核对，seq `2`）—— 本次新增 |

> 旧插件 `SMTML`「上料缺漏查询PDA」保留（它还有 17 个别的页面），只是把核对页签移走。

### PDA 端：OrDroid 插件由脚本调平台过程生成

`config/Plugin.insert.sql.tpl` 的 H 段**直接调平台过程** `CreateOrDriodPluginDoMethod`（客户端「Create OrDriod Plugin」按钮背后的同一个过程），传 `@I_PKid = 新插件的 PluginId`：

- 过程自己从 `SysPlugIn` 取命令/名称/页签组 → 插 `OrDroidPlugin`（命令原样抄 `SMTK`）→ 按页签组顺序插 `OrDroid_MobileObject` 页面映射 → 插一条 `SysText`；
- 脚本侧用 `NOT EXISTS (OrDroidPlugin WHERE Command='SMTK')` 兜底，已存在就跳过（过程本身也会拒绝重复生成）；
- **不用手写 `INSERT INTO dbo.OrDroidPlugin`**，也不需要现场点按钮。

正式库结果：`OD0100000039` / `SMTK` / 「（新）SMT套料核对」，页面 seq `01`=核对、`02`=撤销核对。

### 撤销核对（新的移动事务对象）

| 项 | 值（正式库） |
|---|---|
| 移动事务 | `MBO100000197` / `SMTKittingCancel` / 「（新）SMT套料核对撤销」 |
| 方法 | `MBOM000001QI` / `KittingCancel` / `IsHidden=0` |
| 过程 | `PDA_SMTKittingCancel`（新） |
| 页面字段 | 工单号 `MOName`、操作员 `Operator`、面别 `Side`、机器编号 `MachineNumber`、撤销原因 `CancelReason`、撤销结果 `CancelResult`（只读） |

**口径**：作废当前「工单 + 机台 + 面别」这条**未作废**的核对状态行（`SMTKittingRelease.IsCancel=1`）及其异常明细（`SMTKittingReleaseItem.IsCancel=1`），历史行不删；同时：

- 写一条流水：`ConfirmSource='EMP_CANCEL'`、`ResultStatus=4`（已撤销）、`ConfirmOperator=操作员`、`Remark=撤销本次核对：<原因>（原结论 NG/OK/待点OK）`；
- 同班次未闭环的 NG 行置为已闭环（报表里不再挂着）；
- 撤销后门禁查不到有效状态行 → 按「未纳管」放行，品质可以重新扫一次核对；
- 没有可撤销的记录时直接报错，不做任何写入。

### 实测（测试库 2026-12-01）

| 场景 | 结果 |
|---|---|
| 造 NG 状态行 + 2 条异常明细 → 撤销 | 状态行 `IsCancel=1`、明细未作废行 0、流水 `EMP_CANCEL/4` ✔ |
| 重复撤销 | 报「没有可撤销的核对记录」✔ |
| 撤销前换正常站位 X2 | **拦截**「该机台套料未通过（异常 1 处）…当前站位 [X2] 不在异常清单内」✔ |
| 撤销后换正常站位 X2 | **放行**（未纳管）✔ |

正式库同套脚本已发，`verify.py` 两库均 **65/65 通过**（含 OrDroid 插件 4 项）。

> ⚠️ 撤销没有单独的权限码，走的是移动事务/方法的 `AccessCode`（与核对页面同一个，品质权限码仍待客户提供）。

---

## 二、测试环境已就绪的对象

**表**（`SMTKittingRelease` / `SMTKittingReleaseItem` / `SMTKittingReleaseLog`，主键前缀 `SKRE` / `SKIT`，日志表自增不登记）

**存储过程**

| 过程 | 作用 |
|---|---|
| `PDA_SMTKittingAudit` | 扫描比对（`@Command='SCAN'`）→ 落库状态 + 异常明细 + 流水；点 OK（`@Command='OK'`）→ 放行 |
| `PDA_SMTKittingAbnormalListDoMethod` | 异常明细清单（五列，结果集绑 `SLotNOList`） |
| `PDA_SMTKittingGateCheck` | 门禁判定（只读，返回 `@IsBlocked` / `@BlockMessage`） |

**配置**（`SysParameter`）：`SMTKittingGateEnabled=1`、`SMTKittingGateShadowMode=1`、`SMTKittingGateResetTimes=07:30,18:30`、`SMTKittingGateAccessCode`（空，待客户给权限码）

---

## 三、状态语义（先看懂这四个值）

| ReleaseStatus | 含义 | 门禁行为 |
|---|---|---|
| 无记录 | 未纳管（没扫过 / 班次已过 / 贴片表换了） | 放行 |
| 0 | 已扫描、无异常，**等品质点 OK** | 拦截（全部站位），提示等待品质点 OK |
| 1 | NG，有异常 | 异常站位放行（修复通道），其余拦截 |
| 2 | OK，已放行 | 放行 |

流水 `ResultStatus`：`1`=NG、`2`=OK、`3`=扫描无异常待确认、`0`=班次重置放行。

---

## 四、怎么在测试库验证

测试库 `MOLotOnRecord` 数据停在 2026-11-05，可用样例：

| 参数 | 值 |
|---|---|
| 工单 | `MOD10000JRGI`（工单号 `001011222195`） |
| 机台 | `S29_01` |
| 面别 | `B` |
| 产品 | `PRD10000LID8` |

> 报表专用种子数据：`testdata/seed_report_testdata.sql`（已灌进测试库，幂等可重跑）。
> 覆盖 4 个班次 × 6 台机，含 NG / NG后已闭环 / 待点OK / 已点OK / 班次重置 / 跨班遗留未闭环 六种情形，
> 用来验三层报表的每个分支。

```sql
-- 1) 扫描比对：返回表头 + 异常清单，并落库 NG 状态
EXEC dbo.PDA_SMTKittingAudit
    @MOName = '', @MOId = 'MOD10000JRGI', @ProductId = 'PRD10000LID8',
    @Side = 'B', @MachineNumber = 'S29_01', @Operator = '2009595', @Command = 'SCAN';

-- 2) 看落库结果
SELECT * FROM dbo.SMTKittingRelease WHERE MOId = 'MOD10000JRGI';
SELECT * FROM dbo.SMTKittingReleaseItem;
SELECT * FROM dbo.SMTKittingReleaseLog ORDER BY ConfirmTime DESC;

-- 3) 门禁判定：正常站位拦、异常站位放行
DECLARE @b BIT = 0, @m NVARCHAR(500);
EXEC dbo.PDA_SMTKittingGateCheck
    @MOId = 'MOD10000JRGI', @MachineNumber = 'S29_01', @Side = 'B',
    @SMTMountId = 'SMT100001N4K', @SLotNO = '111',        -- 正常站位 → 应拦
    @IsBlocked = @b OUTPUT, @BlockMessage = @m OUTPUT;
SELECT @b AS IsBlocked, @m AS BlockMessage;

-- 4) 点 OK（异常未清零会被拒绝）
EXEC dbo.PDA_SMTKittingAudit
    @MOId = 'MOD10000JRGI', @MachineNumber = 'S29_01', @Side = 'B',
    @Operator = '2009595', @Command = 'OK';

-- 5) 异常清零（模拟修复完成）后再点 OK
UPDATE TOP (1) dbo.SMTKittingRelease
SET AbnormalCount = 0, ReleaseStatus = 0, ModifyDate = GETDATE()
WHERE MOId = 'MOD10000JRGI' AND MachineNumber = 'S29_01' AND Side = 'B' AND IsCancel = 0;

EXEC dbo.PDA_SMTKittingAudit
    @MOId = 'MOD10000JRGI', @MachineNumber = 'S29_01', @Side = 'B',
    @Operator = '2009595', @Command = 'OK';

-- 6) 异常清单
EXEC dbo.PDA_SMTKittingAbnormalListDoMethod
    @MOId = 'MOD10000JRGI', @MachineNumber = 'S29_01', @Side = 'B';
```

### 已跑通的结果（2026-11-24）

| 场景 | 结果 |
|---|---|
| SCAN | 40 站位 / 正常 1 / 未扫 39 / 异常 39 → 落库 `ReleaseStatus=1`，明细 39 条，流水 1 行（`EMP`/`ResultStatus=1`/`ClosureStatus=1`/`ShiftCode=D`/`RoundNo=1`） |
| 门禁 · 异常站位 112 | `IsBlocked=0`（放行，修复通道） |
| 门禁 · 正常站位 111 | `IsBlocked=1`，提示"该机台套料未通过（异常 39 处），仅允许处理异常站位。当前站位 [111] 不在异常清单内，请先完成套料核对。" |
| 点 OK（异常未清零） | 拒绝："仍有 39 处异常，不能点 OK。请重新核对。" |
| 清零后点 OK | 状态 → 2，写 OK 流水，之前那条 NG 行 `ClosureStatus` → 2（已闭环） |
| 点 OK 后门禁 | 放行 |
| 清单过程 | 39 行，五列（机台编号 / 站位 / 工单号 / 正确料号 / 当前料号） |

### 门禁接入实测（走真实上料过程，2026-11-24）

门禁块插在两个过程的**参数归一化之后**（`PDA_SMTCheckMLotInput` 第 123 行后、`PDA_SMTCheckMLotInput2` 第 119 行后），护栏只有一条：`@SLotNO` 非空（即界面已进入上料动作）。扫机台、扫批号等前置动作一律放行，不会打断正常扫码流程。

| 场景 | 结果 |
|---|---|
| `PDA_SMTCheckMLotInput` 上料 · 正常站位 111 | **拦截**，"该机台套料未通过（异常 39 处），仅允许处理异常站位。当前站位 [111] 不在异常清单内，请先完成套料核对。"（`@I_ExceptionFieldName='SLotNO'`） |
| `PDA_SMTCheckMLotInput` 上料 · 异常站位 112 | 门禁放行，继续走原有批号校验 |
| `PDA_SMTCheckMLotInput2` 换料 · 正常站位 111 | **拦截**，提示同上（换料入口同样绕不过） |
| 门禁总开关关闭 | 完全回到现状，不再拦截 |
| 门禁自身出错 | fail-open 放行，不锁产线 |

---

## 五、下一步要做的事

### 第 3 步：把门禁插进两个上料过程（改的是正式库在线过程）✅ 测试库已完成

| 过程 | 插入位置 | 插入内容 |
|---|---|---|
| `PDA_SMTCheckMLotInput`（首上料） | 参数归一化之后（第 123 行后） | 调 `PDA_SMTKittingGateCheck`，`@IsBlocked=1` 时 `RETURN -1` 并回填 `@I_ReturnMessage` |
| `PDA_SMTCheckMLotInput2`（换料） | 参数归一化之后（第 119 行后） | 同上 |

产物：`proc/patched/*.sql`（改造后）、`proc/*.rollback.sql`（改造前原始定义）。生成脚本 `var/patch_gate.py` 按锚点文本插入，不依赖行号。

约束：门禁块只读、不取号、不写库、不加事务；门禁自身出错必须放行（fail-open）；改前备份成 `*.rollback.sql`，改完 `put --dry-run` → `put` → 查 `OBJECT_DEFINITION` 确认。

**正式库执行**：`powershell -File deploy.ps1 -Env jiban-mes-prod -Feature Gate -DryRun` 先演练，确认无误后去掉 `-DryRun` 正式执行。

### 第 4 步：移动对象与 ABNOR 界面 ✅ 测试库已完成

**两处挂载**（`config/MobileObject.insert.sql`，可重复执行）：

**A. PDA 端 —— 移动事务对象**

| 表 | 内容 |
|---|---|
| `MobileObject` | `MBO10000018X` / `SMTKittingAudit` / 「（新）SMT套料检查」/ ColumnCount 3、FieldWidth 76、FieldSpace 1、MsgCount 5 |
| `MobileObjectMethod` | `MBOM000001PU` KittingScan(01)、`MBOM000001PV` KittingOK(02)、`MBOM000001PW` AbnormalList(03，`RefreshGridParameter='SLotNOList'`) |
| `MobileObjectParameter` | 12 个（MOName/MOId/ProductId/ProductName/Side/MachineNumber/MachineModel/Operator/SMTMountId/SMTMountName/AbnormalCount/SLotNOList），按新过程实际入参定义 |
| `OrDroid_MobileObject` | `OMO10000007D` → `OD0100000005`、`MBO10000018X`、`MobileObjectSequence='25'`（该组末位） |

**B. PC 端 —— 移动事务 + 系统参数挂载**

PC 端 ABNOR 那一排页签**不是** `OrDroid_MobileObject` 挂的，是 `SysParameter` 的 `[MOBILETXN:xxx]` 参数控制的：

| 列 | 含义 | 本次取值 |
|---|---|---|
| `ParameterName` | 组名 | `[MOBILETXN:上料缺漏查询PDA]`（注意是 **PDA**，不是 PAD） |
| `ParameterValue` | 移动事务名（`MobileObjectName`） | `SMTKittingAudit` |
| `ParameterValueEx` | 顺序号，**按字符串排序** | `8`（`"8" > "7"`，所以排在末位） |
| `ParameterDescription` | 页签文字 | `（新）SMT套料检查` |

该组现有 17 项，排序实测为 `ParameterValueEx` 字符串升序：空 → 1 → 10 → 11 → … → 16 → 17 → 2 → 3 → 31 → … → 34 → 5 → 7。所以新增 `"8"` 落在末位。

> PC 端不需要新建普通插件（`SysPlugIn` + `SysMenu` 那条路是错的，已删除）。

**待补**：移动对象与三个方法的 `AccessCode` 待客户给品质权限码（PC 端由系统参数控制显示，不走 `SysMenu.AccessList`）。

### 第 5 步：报表与推送 ✅ 测试库已装

**报表**（查询元对象 `Plugin Query.dll`）：插件命令 `SKRP `，元对象 `SMTKittingAuditReport`，三个页签。

| 页签 | 取数过程 | 查询条件 | 结果列 |
|---|---|---|---|
| 01 核对流水 | `PDA_SMTKittingLogQueryDoMethod` | 起止班次日期、班次、机台、工单号、结论 | 20 列（班次/机台/工单/来源/确认人/时间/结论/异常数/站位统计/闭环/轮次/耗时/备注） |
| 02 未闭环NG | `PDA_SMTKittingOpenNGQueryDoMethod` | 起止班次日期、机台 | 12 列（含「门禁当前状态」「班次已重置」「已等待分钟」） |
| 03 按班汇总 | `PDA_SMTKittingShiftSummaryQueryDoMethod` | 起止班次日期、班次 | 10 列（扫描台数/NG次数/未闭环数/异常总数/闭环率/平均等待） |

口径全部按**班次日期**（`ShiftDate`）过滤：D 班 07:30~18:30，N 班 18:30~次日 07:30。

**推送**：`PDA_SMTKittingShiftPushDoMethod`，复用 `dbo.API_SendWXGroupMsg`（企业微信群机器人）。

- 触发：① `PDA_SMTKittingAudit` 在新班次第一次作业时自动推上一班（`SMTKittingPushEnabled=1` 才生效）；② 报表「按班汇总」页签上的「按班推送」按钮手动推。
- 防重复：推成功后在流水表写一条 `ConfirmSource='SYS_PUSH'` 标记行，报表已过滤掉这行。
- 配置（`SysParameter`，只插不覆盖）：`SMTKittingPushEnabled`（默认 0）、`SMTKittingPushWXKey`（群 Key，空）、`SMTKittingPushWorkCodes`（@的工号，空）。
- 客户给到 Key 后：`SMTKittingPushWXKey` 填 Key、`SMTKittingPushEnabled` 改 `1` 即可；没给 Key 时推送过程直接返回"未配置 Key"，不真发。

**菜单挂载待定**：元对象已建但**没挂 `SysMenu`**，所以现在 MES 里还看不到入口。等定用户组后用 `config/ReportMenu.insert.sql.tpl` 补挂（`{{PLUG_ID}}` 从 `config/generated/{env}.ReportMetadata.insert.sql` 里抄 `SPI_ID`）。

---

## 六、待确认

| # | 事项 | 找谁 |
|---|---|---|
| 1 | 品质权限码具体值（`SMTKittingGateAccessCode` + 移动对象 `AccessCode`） | 客户 |
| 2 | MES 端是否按 `AccessCode` 过滤按钮 | IT |
| 3 | 企业微信推送通道与接收人 | 客户 |
| 4 | 正式库建表与改过程的执行授权 | 客户 |
