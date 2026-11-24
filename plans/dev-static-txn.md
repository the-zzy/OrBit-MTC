# 计划：新建开发技能 `dev-static-txn`

> 状态：**已执行**（2026-11-24）。技能已建：`.claude/skills/dev-static-txn/`（SKILL.md + references/columns.md、templates.md、proc-interface.md），已接线到 `dev/SKILL.md`、`CLAUDE.md`、`dev-flow.js`、`super-agent/skill-workflow.md`。
> 记录：2026-11-24（计划）→ 2026-11-24（执行，第五节开放问题已在基板正式库逐条核实）
> 触发来源：2026-11-23 给「SMT 料站表 vs 产品 BOM 对比」页面加「替代料使用情况」新网格时，dev 技能表里没有任何一份能指导「新增页面件（网格参数 / 按钮方法 / 表头文案）」的开发规范，只能临场摸索并踩了 NULL 列的坑。

---

## 一、目标

新建一份开发技能 `.claude/skills/dev-static-txn/SKILL.md`，覆盖 **MES 静态事务对象（`MESTxnObject`）的全部开发内容**：

| 能力 | 现状 | 本技能要补的 |
|---|---|---|
| 只读查架构表 | `mes-meta-query` 有 | 不重复造，只引用 |
| 只读梳理已有事务怎么用 | `ops-static-txn-survey` 有 | 不重复造，只引用 |
| **新建静态事务对象**（对象体 + 字段 + 按钮 + 插件挂载 + 菜单） | ❌ 无 | ✅ |
| **扩展已有静态事务**（加网格 / 加输入框 / 加隐藏方法 / 改表头文案） | ❌ 无 | ✅ |
| 配套只读存储过程 | `stored-procedure-rules` 有通用规则 | 补静态事务场景的接口约定 |
| 客户端 `ObjectScript` 脚本 | ❌ 无 | ✅ |
| 值列表 `ViewList` 过程 | ❌ 无 | ✅ |

## 二、边界（明确写进技能，避免和别的技能打架）

- `mes-meta-query` = **只读查**，本技能只在「查完要写」时接手。
- `ops-static-txn-survey` = **只读梳理 + 画流程图**，本技能不重复。
- `dev-create-table` = **建物理表 + `SysObject` 登记**，本技能不碰物理表。
- `stored-procedure-rules` = **所有存储过程的通用红线**（禁显式事务、TRY/CATCH、返回值），本技能引用它，只补静态事务特有的接口约定。
- 移动事务（PDA，`MobileObject*`）**不在本技能范围**，另说。

## 三、位置与接线

| 动作 | 路径 | 改动 | 状态 |
|---|---|---|---|
| 新建 | `.claude/skills/dev-static-txn/SKILL.md` | 技能本体（12 节：边界、体系架构、Step 1～5、验收表、坑速查、待确认） | ✅ |
| 新建 | `.claude/skills/dev-static-txn/references/columns.md` | 全列清单（参数 33 / 方法 27 / 对象 25）+ 标准 SaveData 过程签名 | ✅ |
| 新建 | `.claude/skills/dev-static-txn/references/templates.md` | SQL 模板：加网格、加方法、建对象、建插件、查 NULL、回退 | ✅ |
| 新建 | `.claude/skills/dev-static-txn/references/proc-interface.md` | 过程接口约定：`@I_*` 块、`@I_Sender`、清空分支、结果集与网格对应 | ✅ |
| 改 | `.claude/skills/dev/SKILL.md` | 「按意图点名」表加一行；「还没有的开发技能」里划掉「新建 MES 事务（静态）」 | ✅ |
| 改 | `CLAUDE.md` | 技能索引表加一行 | ✅ |
| 改 | `.claude/workflows/dev-flow.js` | `DISPATCH.skills` 枚举 + `KNOWN` 白名单加 `dev-static-txn` | ✅ |
| 改 | `super-agent/skill-workflow.md` | 依赖图加 `dev-static-txn` 一行 | ✅ |
| 改 | `.claude/skills/claude-code-config/SKILL.md` | 技能目录约定没变，不用改 | — |

⚠️ 技能名 `dev-static-txn` 与工作流 `dev-flow` 不重名，符合「工作流带 `-flow` 后缀」的约定。

## 四、正文骨架（每章写什么 + 实证来源）

> 以下是写技能时的骨架提纲。**正式内容以 `.claude/skills/dev-static-txn/SKILL.md` 与 `references/` 为准**，本节保留作决策记录。

### 0. 调用契约与边界
写清：什么场景读这份、什么场景不读、与 `mes-meta-query` / `ops-static-txn-survey` / `dev-create-table` / `stored-procedure-rules` 的分工。

### 1. 静态事务对象长什么样（体系结构）

已核实的结构（基板正式库，2026-11-24）：

| 表 | 作用 | 主键前缀 | 关键列 |
|---|---|---|---|
| `SysPlugIn` | 插件入口 | — | `PluginCommand`(char 5) `PluginFileName` `PluginParameter` `MetadataId` |
| `MESTxnObject` | 事务对象本体 | `MTO1` | `MESTxnObjectName` `MESTxnObjectType` `ColumnCount` `FieldWidth` `FieldSpace` `IsUserUI` `IsRunObjectScript` `IsStaticRun` `ObjectScript` `UIStyle` `DTxnSubmitTxn` |
| `MESTxnObjectParameter` | 字段 / 网格 | `MTP1` | 32 列，见第 3 章 |
| `MESTxnObjectMethod` | 按钮 / 隐藏方法 | `MOM1` | 26 列，见第 4 章 |
| `SysText` | 中文文案 | `STX1` | `TextOwner='[Public Text]'` `TextModule` `Text2` |
| `SysMenu` / `SysMenuGroup` | 菜单挂载 | — | 手工分配，脚本造不出来 |

要点：
- 插件 → 对象的绑定靠 `SysPlugIn.PluginParameter` 里的 `[MESTXN:对象名]`，例：`[MESTXN:SMTStationBomCompare][N]`。
- `MESTxnObjectType` 库内取值：`'50'` 419 个（最多）、`'00'` 10 个、`'80'` 11 个等，**取值含义未确认**，在技能里标注为待确认，不要瞎写含义。
- `MESTxnObject.ObjectScript` 是 C# 源码（`namespace ScriptProj` / `class OrBitClass`），长度可达几万字符。

### 2. 先摸清现状（强制第一步）

必须先查同对象的既有行再动手，模板见第 3、4 章。

```sql
SELECT MESTxnObjectId, MESTxnObjectName FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'{对象名}';   -- 0 行或多行都要停
```

同对象的既有 `MESTxnObjectParameter` / `MESTxnObjectMethod` 全列查一遍 —— **新行每一列填什么，答案全在这里**。

### 3. 字段 / 网格（`MESTxnObjectParameter`，32 列）

**全列清单**（照抄 `describe_table` 结果，别自己回忆）：
`MESTxnObjectParameterId` `MESTxnObjectId` `TxnParameterName` `DataType` `ParameterSequence` `IsValueListUsage` `ControlLine` `ValueList` `LinkToValueListParameter` `IsReadOnly` `IsHidden` `HiddenCondition` `IsPicture` `IsSplitLine` `IsGrid` `IsShowTime` `IsOpenFile` `IsSaveValueToLocal` `IsMustInput` `IsMustBeUpper` `IsValidation` `MustValueMoreThan` `MustValueLessThan` `MustLengthMoreThan` `MustLengthLessThan` `MustIncludedChar` `RegularExpression` `AccessCode` `UIStyleLabel` `UIStyleControl` `DefaultValue` `DefaultChart` `CreateDate`

**关键取值**：
- `DataType`：`C` 文本 / `D` 日期 / `B` 勾选 / `I` 整数。
- `IsGrid=1` ⇒ 这是网格；`IsGrid=0` ⇒ 输入框。
- `ParameterSequence` 是 `char(2)`，取同对象最大值 +1。
- `LinkToValueListParameter` 两种写法：方括号 `[GetProductInfo]` = 联动方法；裸串 `ProductId` = 联动字段。
- `ValueList` 填值列表过程名（例 `SMTStationBomModel_ViewList`）。
- `ControlLine`：网格用（例 `QtyDiffList` = 10）。

### 4. 按钮 / 隐藏方法（`MESTxnObjectMethod`，26 列）

**全列清单**：
`MESTxnObjectMethodId` `MESTxnObjectId` `MESTxnObjectMethodName` `MethodSequence` `SQLDoTxn` `TxnParameter` `IsReadOnly`…（实际：`IsHidden` `RefreshGridParameter` `IsBeforeRunningConfirm` `IsResetWhenDone` `IsAutoRunWhenTabActive` `IsPlaySound` `PromptMessage` `AccessCode` `LabelCopies` `LabelLeftMargin` `LabelTopMargin` `LabelFileSP` `LabelFileName` `IsWriteToPort` `PortNumber` `UIStyle` `IsPreview` `IsShowDataSetWindow` `ButtonPicture` `CreateDate` `UDialogParameter`）

**关键取值**：
- `SQLDoTxn` 空 ⇒ 逻辑在客户端 `ObjectScript` 里，方法只是脚本触发的把手。
- `TxnParameter` = 传参名，逗号分隔，按过程签名顺序（例 `MOName,MachineModel,OnlyA,OnlyB`）。
- `RefreshGridParameter` = 结果集刷到哪个网格参数。
- `IsHidden=1` = 页面上不出按钮，由脚本 `Scripter.RunMethod("方法名")` 触发。
- `MethodSequence` 是 `char(2)`。

### 5. ⭐ 红线：新增行必须写全列（本次实踩的坑）

**只写常用列会留一批 NULL，与同对象既有行不一致**，客户端按固定结构读，可能导致网格列头 / 按钮渲染异常。

- 参数表无默认值会变 NULL 的列（13 列）：`IsShowTime` `IsSaveValueToLocal` `IsMustBeUpper` `IsValidation` `MustValueMoreThan` `MustValueLessThan` `MustLengthMoreThan` `MustLengthLessThan` `MustIncludedChar` `RegularExpression` `AccessCode` `DefaultChart` `HiddenCondition`
- 方法表无默认值会变 NULL 的列（10 列）：`IsBeforeRunningConfirm` `IsResetWhenDone` `IsAutoRunWhenTabActive` `IsPlaySound` `PromptMessage` `AccessCode` `LabelFileSP` `LabelFileName` `IsPreview` `IsShowDataSetWindow`

**处置**：按同对象既有行取 `0` 或 `''`；插完逐列查 NULL，发现就补 UPDATE 脚本，**不要留着**。

验收 SQL 模板（可直接抄改表名）：
```sql
SELECT p.TxnParameterName,
       CASE WHEN p.IsShowTime IS NULL OR p.IsSaveValueToLocal IS NULL OR p.IsMustBeUpper IS NULL
                 OR p.IsValidation IS NULL OR p.MustValueMoreThan IS NULL OR p.MustValueLessThan IS NULL
                 OR p.MustLengthMoreThan IS NULL OR p.MustLengthLessThan IS NULL
                 OR p.MustIncludedChar IS NULL OR p.RegularExpression IS NULL
                 OR p.AccessCode IS NULL OR p.DefaultChart IS NULL OR p.HiddenCondition IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS 参数列
FROM   dbo.MESTxnObjectParameter p WITH(NOLOCK)
WHERE  p.MESTxnObjectId = @ObjId
  AND  p.TxnParameterName IN (N'{新参数名}', N'{参照的既有参数名}');
```

### 6. 中文文案（`SysText`）

- `TextModule` = 参数名 / 方法名 / 网格名；`Text2` = 简体中文；`TextOwner = '[Public Text]'`。
- 用 `dbo.SysTextSaveModuleValue` 保存，**该过程内部把空串转成 NULL**，所以 `Text3`–`Text8` 存 NULL 是**正常既有惯例**（`POSNR`、`SummaryPanel` 都这样），**不要去"补 NULL"**。
- 已有 `TextModule` 走 UPDATE 分支，会保留原来有值的字段。
- 网格结果集列名要**全英文**（`SubNeedQty` 这类），表头由客户端按 `SysText` 翻译。

### 7. 配套只读存储过程

- 通用红线引 `stored-procedure-rules`（禁显式事务、TRY/CATCH 写 `SqlProcedureIssueLog`、返回 `0`/`-1`、消息带 `ServerMessage:`）。
- 静态事务标准接口参数块（照抄同对象既有过程，签名不可改）：
  `@I_Sender` `@I_ReturnMessage` `@I_ExceptionFieldName` `@I_LanguageId` `@I_PlugInCommand` `@I_OrBitUserId` `@I_OrBitUserName` `@I_ResourceId` `@I_ResourceName` `@I_PKId` `@I_SourcePKId` `@I_ParentPKId` `@I_Parameter`，业务参数在后。
- **`@I_Sender` 传的是「被调方法名」，不是按钮名**（实测 2026-10-30）。清空方法名带 `Clear` 后缀 ⇒ 命中 `%CLEAR%` 分支，回一行空值让网格清掉。
- 数值列清空分支也要给类型：`CAST(0 AS DECIMAL(18,4))`，不要 `NULL`。
- 结果集列名与网格列名一一对应、顺序一致。

### 8. 客户端脚本（`MESTxnObject.ObjectScript`）

C# 模板 `namespace ScriptProj { public class OrBitClass { ... } }`，事件：

| 事件 | 用途 |
|---|---|
| `ScriptLoad()` / `ScriptUnLoad()` | 载入 / 卸载 |
| `ButtonClickBefore(string ButtonName)` | 按钮前置校验，返回 `false` 退回 |
| `ButtonClick(string ButtonName)` | **主入口**，在这里 `Scripter.RunMethod("方法名")` 串多个网格 |
| `ButtonClickAfter(string ButtonName, bool SPResult, string SPMessage)` | 按钮后置 |
| `RowSelected(string ParameterName, string CellA, string CellB)` | 网格选中行 |
| `ParameterEnter` / `EnterPressed` | 输入框焦点 / 回车 |
| `LotSNScanned(string LotSN)` | 批号扫描成功 |
| `TabActive()` | 页签选中 |

实际写法（库内实证）：按钮名比较用 `ButtonName.ToUpper() == "COMPARE".ToUpper()`；清空逻辑放 `ButtonClickAfter` 里判 `"PAGECLEAR"`。

⚠️ 脚本改不了就让用户在客户端改，交付件里写明要加哪几行。

### 9. 布局（`UIStyleLabel` / `UIStyleControl` / `MESTxnObject.UIStyle`）

格式 `[属性|值]` 串：
`[Anchor|Top,Left][Font|微软雅黑, 9pt][LocationX|1510][LocationY|156][SizeHeight|435][SizeWidth|470][ForeColor|ControlText]`

属性：`LocationX` `LocationY` `SizeWidth` `SizeHeight` `Font` `ForeColor` `BackColor` `Anchor`。

- `UIStyleLabel` 放标题（绿色加粗），`UIStyleControl` 放控件本体。
- 新网格摆空白区：查同对象既有网格坐标，最右网格右边界 + 一点。
- 页面件改完**客户端要重新登入**才看到。

### 10. 值列表过程（`ViewList`）

签名（库内实证 `SMTStationBomModel_ViewList`）：
```sql
CREATE PROCEDURE [dbo].[Xxx_ViewList]
    @QueryParameter NVARCHAR(100) = '',
    @I_OrBitUserId  CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SELECT v AS {列名} FROM (VALUES (N'...'), ...) t(v);
END
```
`ValueList` 填过程名；联动字段写 `LinkToValueListParameter`。

### 11. 新建整个静态事务对象（新增能力，本技能独有）

覆盖：`SysPlugIn` 建插件行（`PluginCommand` 5 位含空格、`PluginParameter` 写 `[MESTXN:对象名][N]`）→ `MESTxnObject` 建对象体 → `MESTxnObjectParameter` 建字段 → `MESTxnObjectMethod` 建按钮 → `SysText` 建文案 → `SysPlugIn`/`SysMenu` 挂菜单。

⚠️ `SysMenu` 的 `AccessList` 每菜单独立加密签名，**脚本造不出来**，菜单与权限由业务侧在客户端手工分配。
⚠️ `MESTxnObjectType` 取值含义、`PluginCommand` 唯一性规则、`IsUserUI` / `IsStaticRun` / `IsDefaultMESTxn` 该怎么配 —— **待核实**，技能里先标注为待确认并给排查步骤，不编。

### 12. 部署与回退

```bash
# 解析不执行
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/validate_sql_parse.ps1 \
    -SqlFile <脚本> -EnvName jiban-mes-prod
# dry-run → 提交
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 \
    -Env jiban-mes-prod -Action put -File <脚本> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 \
    -Env jiban-mes-prod -Action put -File <脚本>
```
`proc_sql.ps1` 按 `GO` 切批，整段一个事务，`-DryRun` 回滚。

⚠️ **正式库与测试库页面件不同源**，页面件不要在测试库试跑。

### 13. 交付物

按 `output-path-convention`：`tasks/{MCP名}/{类别}/{功能英文名}/`

| 文件 | 内容 |
|---|---|
| `{过程名}.sql` | 存储过程（空壳 + ALTER，见 `stored-procedure-rules` §6.3） |
| `{功能名}_page.sql` | 参数行 + 方法行 + SysText，幂等可重跑 |
| `{功能名}_page.rollback.sql` | 反向 DELETE，**只删自己新增的行** |

### 14. 验收 gates

| 检查 | 判据 |
|---|---|
| 参数行落地 | 新行存在，`IsGrid` / `IsHidden` / 样式符合预期 |
| **无 NULL 列** | 逐列查 NULL，与同对象既有行一致 |
| 方法行落地 | `SQLDoTxn` / `RefreshGridParameter` 指向对的过程和网格 |
| **无 NULL 列** | 方法表 10 列同样检查 |
| SysText | 新翻译各一行，`Text2` 非空 |
| 过程跑通 | 真实单号执行有预期行；清空分支回一行空值 |
| 客户端 | 重新登入后网格/表头正常 |

### 15. 坑速查

1. 漏写列留 NULL（最常见）
2. `@I_Sender` 传方法名不是按钮名
3. 结果集列名要全英文
4. `SysTextSaveModuleValue` 把空串转 NULL，属正常
5. `ParameterSequence` / `MethodSequence` 是 `char(2)`，上限 99
6. 正式库与测试库页面不同源
7. 页面件改完客户端要重新登入
8. `SysMenu` 挂不了，脚本造不出
9. 对象名查不到 / 查到多行就停

## 五、开放问题核实结果（2026-11-24，基板正式库 OrBitXIZC）

| # | 问题 | 结论 |
|---|---|---|
| 1 | `MESTxnObjectType` 各取值含义 | **已确认**：值域来自 `SysParameter` 里 `ParameterName='[MES Events]'`，= MES 事件类型。`00` 常规 / `10` 显示前校验 / `20` 显示 / `30` 装配事件 / `40` 数据采集事件 / `50` 显示后其它可选处理（419 个，主流）/ `60` 传送 / `70` 打印标签 / `80` POSTCODE 测试提交。已写进技能 §1 |
| 2 | 新建对象时 `MESTxnObject` 必填列与推荐值 | **已确认**：库内自带 `dbo.MESTxnObjectSaveData`（固定接口参数 + 21 个业务参数，写全列并做重名校验）。但它**不写 `ObjectScript` 和 `UIStyle`**，这两列要单独 UPDATE。默认值：`ColumnCount=3`（历史脚本用 4）、`FieldWidth=200`、`FieldSpace=20`、`MESTxnObjectType='50'` |
| 3 | `SysPlugIn.PluginCommand` 唯一性与分配 | **已确认**：1397 行 1397 个不同值，全库唯一；char(5)，大写，无自动分配，人工选未占用的（库里多为 4 位短码，历史交付用 `SBOM`） |
| 4 | `IsUserUI` / `IsStaticRun` / `IsDefaultMESTxn` / `ColumnCount` / `FieldWidth` / `FieldSpace` 的影响 | **部分确认**：`IsDefaultMESTxn=1` 会被 `Specification_AutoCreateMESTxnObjectDoMethod` 加到所有 Spec 上（已读源码）。其余含义未确认，`FieldWidth=200 + FieldSpace=20` 与既有控件 X 坐标间距 240 吻合（推测是控件宽与间距）。技能里列为「待现场确认」，附排查方法 |
| 5 | `ControlLine` 取值语义 | **部分确认**：**必填**，网格行实测 `10`、普通控件 `0`（历史交付 `18MESTxn_FixControlLine.sql` 的口径）；其他对象有 `4/5/6/12/13/15`，含义未确认。技能定死「取同对象既有网格的值，不留 NULL」 |
| 6 | `ObjectScript` 有无编译 / 校验流程 | **已确认没有服务端编译流程**：`MESTxnObjectScriptDoMethod` 是导出元数据+过程到 `C:\OrBitExport\` 的工具，不是编译器；脚本由客户端编译，改完要客户端重新登入才生效 |
| 7 | 移动事务是否一起做 | **不做**：`dev-mobile-txn` 另开。技能 §0 明确写了不在范围 |

## 五之二、执行中新查到的两件事（原计划没写）

1. **库内有标准 SaveData 过程**：`MESTxnObjectSaveData` / `MESTxnObjectParameterSaveData` / `MESTxnObjectMethodSaveData`。走它们天然无 NULL 列（每列都有默认值），比手写 INSERT 安全。`MESTxnObjectMethodSaveData` 还会校验 `SQLDoTxn` 的接口参数，**过程没建好就先建方法会失败**。
2. **插件注册在基板库不能走 `AutoGeneratePlugInDoMethod`**：该过程（及 `SysPluginSaveData`）写的是 `SysPlugin` 表，**基板库没有这张表**，直接调会失败。基板库建插件要手工 INSERT `SysParameter`（`ParameterName='[MESTXN:对象名][N]'` → `ParameterValue=对象名`）+ `SysPlugIn`（`PluginParameter` 指同一串）。

## 六、验收标准（这份技能算不算做完了）

1. `.claude/skills/dev-static-txn/SKILL.md` 存在，frontmatter 只有 `name` + `description`，description 写清触发场景。 —— ✅
2. 第 5 章的 NULL 红线和逐列检查 SQL 在文里。 —— ✅（§5 + `references/templates.md` §5）
3. `dev/SKILL.md` 表里有它；`CLAUDE.md` 索引表里有它；`dev-flow.js` 的枚举和 `KNOWN` 里都有它。 —— ✅（另加 `super-agent/skill-workflow.md` 依赖图）
4. 第五节 7 个开放问题，逐条要么查到了结论写进技能，要么明确标「待确认 + 排查步骤」，**不许编**。 —— ✅（见上节）
5. 拿这次的真实案例回归：`tasks/jiban-mes-prod/dev/smt-station-bom-compare/` 的三个交付件（`Txn_SMTStationBomCompare_Substitute.sql` / `SubstituteList_page.sql` / `SubstituteList_nullfix.sql`）按新技能重走一遍，能得到同样结果 —— 特别是不留 NULL。 —— ✅（回查发现并修掉两处，见下）
6. 新会话里 `/dev-static-txn` 能调到；描述改过的话确认自动触发对不对。 —— ✅（已出现在技能列表）

### 回归发现的两个遗留问题（已修）

按新技能回查 2026-11-23 那批交付件，发现两处与新红线不符：

1. **`SubstituteList` 网格行的 `ControlLine` 留了 NULL**。同对象其余 5 个网格都是 `ControlLine=10`，本次 `SubstituteList_page.sql` 的 INSERT 没写这一列，`SubstituteList_nullfix.sql` 也没补（补的 13 列不含 `ControlLine`）。按新技能这行不合格。
2. **NULL 检查清单覆盖不全**：`SubstituteList_nullfix.sql` 只查了参数 13 列 + 方法 10 列，与新技能的完整清单（参数 24 列 / 方法 16 列）不一致。

处置（2026-11-24 已完成）：

- `SubstituteList_page.sql`：INSERT 补 `ControlLine = 10`，UPDATE 分支同步补。
- `SubstituteList_nullfix.sql`：UPDATE 补 `ControlLine = 10`；两段检查 SQL 扩到参数 24 列 / 方法 16 列。
- 两份脚本 `validate_sql_parse.ps1` 解析通过。
- 正式库已执行（用户授权后一次性直连脚本，脚本已删）：`SubstituteList.ControlLine` 现为 `10`，与 `QtyDiffList` / `BomOnlyList` / `StOnlyList` / `MOBomDiffList` / `SummaryPanel` 一致；参数/方法逐列检查全部 `ok`。

## 七、参考资料（新窗口直接读，不用重查）

| 内容 | 路径 |
|---|---|
| 新技能本体 | `.claude/skills/dev-static-txn/SKILL.md` + `references/{columns,templates,proc-interface}.md` |
| 本次真实案例 | `tasks/jiban-mes-prod/dev/smt-station-bom-compare/`（README 有全过程与坑） |
| 存储过程通用红线 | `.claude/skills/stored-procedure-rules/SKILL.md` |
| 架构表只读查询工具 | `.claude/skills/mes-meta-query/SKILL.md` + `scripts/query_meta.ps1` |
| 已有静态事务只读梳理 | `.claude/skills/ops-static-txn-survey/SKILL.md` |
| 交付目录约定 | `.claude/skills/output-path-convention/SKILL.md` |
| 历史交付件（页面件怎么写的） | `e:/work/10-Projects/szmtc-jb/deliverables/20261022_station_bom_compare/` |
| 库内实证脚本 | `MTO1000001B2`（SMTStationBomCompare）的 `ObjectScript`、`MESTxnObjectParameter`、`MESTxnObjectMethod`、`SysText` |
