---
name: dev-static-txn
description: >-
  开发 MES 静态事务对象（MESTxnObject / PluginMESStaticTxn.dll，PC 端采集扫描页）：
  新建事务对象、加网格、加输入框、加按钮/隐藏方法、改表头文案、写配套只读存储过程与客户端 ObjectScript 脚本。
  用户说「静态事务」「工位端事务页」「PC 采集页」「加网格」「加按钮」「改事务对象」「MESTxnObject」时用。
  只梳理已有事务怎么用、不改对象的走 ops-static-txn-survey；只读查架构表走 mes-meta-query。
---

# 静态事务对象开发

> **调用契约（Agent）**：凡要**改**静态事务对象（新增/修改 `MESTxnObject`、`MESTxnObjectParameter`、`MESTxnObjectMethod`、`SysText`、配套存储过程、`ObjectScript`），**必须先完整 Read 本文件**，按 Step 1～5 的顺序做，写完跑 §9 的验收表。禁止没走 Step 1 就手写 INSERT。

## 0. 边界

| 活 | 走哪份 |
|---|---|
| 查架构表（对象/参数/方法/插件） | `mes-meta-query`（本技能只引用） |
| 梳理已有事务**怎么用**、画流程图 | `ops-static-txn-survey`（只读，不重复造） |
| 新建/改**物理表** + `SysObject` 登记 | `dev-create-table`（本技能不碰物理表） |
| 存储过程通用红线（禁显式事务、TRY/CATCH、返回值） | `stored-procedure-rules`（引用；本技能只补静态事务接口约定，见 `references/proc-interface.md`） |
| 移动事务（PDA，`MobileObject*` / `PluginMESMobile.dll`） | `dev-mobile-txn`。网格 `ControlLine`、`TxnParameter`、`SysText` 两边相同；`ObjectScript` 和「全部列禁止 NULL」不要搬过去 |
| 标准元 / 查询元 | `dev-standard-metadata` / `dev-report-metadata`。不是事务页 |
| 插件行 `SysPlugIn`、命令、`PluginParameter` | `dev-plugin`。绑定串仍是本节的 `[MESTXN:对象名]`，对象体仍在本技能 |
| 菜单挂载与权限分配 | **脚本造不出来**，交业务侧在客户端手工分配（`SysMenu.AccessList` 是 varbinary 加密签名）。`dev-plugin` 也不为静态事务插 `SysMenu` |

交付目录：`tasks/{MCP名}/dev/{功能英文名}/`（`output-path-convention`）。

查库先读 `mes-db` 定唯一一套库；执行任何 SELECT 前读 `sql-query-safety` 与全局红线 `.claude/rules/sql-query-safety.md`。

## 1. 体系结构（基板正式库 2026-11-24 核实）

| 表 | 作用 | 主键 | 备注 |
|---|---|---|---|
| `MESTxnObject` | 事务对象本体（25 列） | `MESTxnObjectId` char(12)，前缀 `MTO1` | `ObjectScript` 存 C# 源码；`UIStyle` 存页面底色/尺寸 |
| `MESTxnObjectParameter` | 字段 / 网格（33 列） | `MESTxnObjectParameterId` char(12)，前缀 `MTP1` | `IsGrid=1` 是网格，`=0` 是输入框 |
| `MESTxnObjectMethod` | 按钮 / 隐藏方法（27 列） | `MESTxnObjectMethodId` char(12)，前缀 `MOM1` | `IsHidden=1` 是页面不出的隐藏方法 |
| `SysText` | 中文文案 | — | `TextOwner='[Public Text]'`，`TextModule` = 参数名/方法名/网格名，`Text2` = 简体中文 |
| `SysPlugIn` | 插件入口（1397 行） | `PluginId` char(12) | `PluginCommand` char(5) 全库唯一，`PluginFileName='PluginMESStaticTxn.dll'` |
| `SysParameter` | 插件参数映射 | `ParameterId` char(12) | `ParameterName='[MESTXN:对象名][N]'`，`ParameterValue` = 对象名 |
| `SysMenu` / `SysMenuGroup` | 菜单挂载 | `MenuId` | `AccessList` varbinary(5000) 加密，脚本造不出 |

**绑定链**（缺一环客户端就找不到页面）：

```text
SysPlugIn.PluginCommand ──► SysPlugIn.PluginParameter = '[MESTXN:对象名][N]'
                                             │
                                             ▼
                          SysParameter.ParameterName = 同一串，ParameterValue = 对象名
                                             │
                                             ▼
                                   MESTxnObject.MESTxnObjectName
```

`SysPlugIn.PluginParameter` 常见后缀：`[N]`、`[NoToolBar]`、`[NoLotScan]`、`[NoSpecCheck]`。原样抄，不解释。

**`MESTxnObjectType` = MES 事件类型**，值域来自 `SysParameter` 里 `ParameterName='[MES Events]'`（库内实证）：

| 值 | 含义 | 库内个数 |
|---|---|---|
| `00` | Normal Event（常规事件） | 10 |
| `10` | Before Show Event（显示前校验事件） | 1 |
| `20` | Show Event（显示事件） | 4 |
| `30` | Assembly Event（显示后必须处理的装配事件） | 2 |
| `40` | Data Collect Event（显示后必须处理的数据采集事件） | 8 |
| `50` | After Show Option Event（显示后其它可选处理事件） | 419（主流） |
| `60` | Move Event（传送事件） | 2 |
| `70` | Print Event（打印标签事件） | 7 |
| `80` | POSTCODE（测试提交事件） | 11 |

新建对象默认取 `50`（历史交付脚本即如此）。取值决定事务页在 MES 事件链的哪个环节弹。

## 2. Step 1：先摸清现状（强制）

不查就动手 = 猜。对象名查不到、或查到多行，**停下问用户**，不要自己挑。

```sql
SELECT RTRIM(MESTxnObjectId) AS ObjectId, RTRIM(MESTxnObjectName) AS ObjectName,
       MESTxnObjectType, ColumnCount, FieldWidth, FieldSpace,
       IsActivity, IsDefaultMESTxn, IsStaticRun, IsUserUI, IsRunObjectScript,
       IsThirdDllUsage, RTRIM(ISNULL(DTxnSubmitTxn,'')) AS DTxnSubmitTxn,
       LEN(ISNULL(ObjectScript,'')) AS ScriptLen, RTRIM(ISNULL(UIStyle,'')) AS UIStyle
FROM   dbo.MESTxnObject WITH(NOLOCK)
WHERE  MESTxnObjectName = N'{对象名}';
```

同对象的既有参数、方法**全列**查一遍（模板见 `references/columns.md` §1、§2 的 SELECT）。**新行每一列填什么，答案全在既有行里。**

## 3. Step 2：加字段 / 加网格（`MESTxnObjectParameter`，33 列）

关键列：

| 列 | 取值 |
|---|---|
| `DataType` | `C` 文本 / `D` 日期（配 `IsShowTime` 才带时间）/ `B` 勾选 / `I` 整数 |
| `IsGrid` | `1` 网格，`0` 输入框 |
| `ControlLine` | **必填**。网格实测 `10`、普通控件 `0`；其他对象有 `4/5/6/12/13/15`。语义未确认，**取同对象既有网格的值**，别自己发明，也别留 NULL |
| `ParameterSequence` | char(2)，同对象最大值 +1（可留 `ZZ`，库内有先例） |
| `ValueList` | 值列表过程名，例 `SMTStationBomModel_ViewList` |
| `LinkToValueListParameter` | 两种写法：方括号 `[GetProductInfo]` = 联动**方法**；裸串 `ProductId` = 联动**字段** |
| `IsValueListUsage` | 用 `ValueList` 时置 1 |
| `UIStyleLabel` / `UIStyleControl` | 页面布局串，见 §6 |
| `IsHidden` | 隐藏字段置 1（如回填用中间字段） |

## 4. Step 3：加按钮 / 隐藏方法（`MESTxnObjectMethod`，27 列）

| 列 | 取值 |
|---|---|
| `SQLDoTxn` | 过程名；**空** ⇒ 逻辑在客户端 `ObjectScript`，方法只是脚本触发的把手 |
| `TxnParameter` | 传参名，逗号分隔，**按过程签名顺序**（例 `MOName,MachineModel,OnlyA,OnlyB`） |
| `RefreshGridParameter` | 结果集刷到哪个网格参数名 |
| `IsHidden` | `1` = 页面不出按钮，由脚本 `Scripter.RunMethod("方法名")` 触发 |
| `MethodSequence` | char(2) |
| `ButtonPicture` | 按钮图标文件名（例 `Select.ico`） |
| `UIStyle` | 按钮位置/尺寸 |

## 5. ⭐ Step 4：红线 —— 新增行必须写全列

**只写常用列会留一批 NULL。客户端按固定结构读这些列，NULL 会让控件初始化崩，整页只画出一个框**（历史实证：2026-10-26 该页整页空白，根因就是新增参数行留 NULL）。

无默认值的列（INSERT 不写就是 NULL）：

- **参数表 24 列**（无默认值，INSERT 不写就是 NULL）：`IsValueListUsage` `ControlLine` `ValueList` `LinkToValueListParameter` `IsReadOnly` `IsHidden` `HiddenCondition` `IsGrid` `IsShowTime` `IsSaveValueToLocal` `IsMustInput` `IsMustBeUpper` `IsValidation` `MustValueMoreThan` `MustValueLessThan` `MustLengthMoreThan` `MustLengthLessThan` `MustIncludedChar` `RegularExpression` `AccessCode` `UIStyleLabel` `UIStyleControl` `DefaultValue` `DefaultChart`
- **方法表 16 列**（无默认值）：`SQLDoTxn` `TxnParameter` `IsHidden` `RefreshGridParameter` `IsBeforeRunningConfirm` `IsResetWhenDone` `IsAutoRunWhenTabActive` `IsPlaySound` `PromptMessage` `AccessCode` `LabelFileSP` `LabelFileName` `UIStyle` `IsPreview` `IsShowDataSetWindow` `ButtonPicture`

处置（两条路，选一条）：

1. **直接 INSERT 时**：按同对象既有行逐列取值，数值给 `0`、字符串给 `N''`，**不允许 NULL**。模板见 `references/templates.md` §2。
2. **调标准 SaveData 过程时**（推荐）：库内自带 `dbo.MESTxnObjectParameterSaveData` / `dbo.MESTxnObjectMethodSaveData` / `dbo.MESTxnObjectSaveData`，它们按固定接口参数写全列并做重名/接口校验，天然无 NULL。签名见 `references/columns.md` §4。

**插完必须逐列查 NULL**，发现问题立刻 UPDATE 补齐，**不要留着**。检查 SQL 见 `references/templates.md` §5。

## 6. Step 5：文案、脚本、布局、值列表

### 6.1 SysText

- `TextModule` = 参数名 / 方法名 / 网格名；`Text2` = 简体中文；`TextOwner='[Public Text]'`。
- 用 `dbo.SysTextSaveModuleValue` 保存。**该过程内部把空串转成 NULL**，所以 `Text3`–`Text8` 是 NULL 属**正常既有惯例**，不要去"补 NULL"。
- 已有 `TextModule` 走 UPDATE 分支，会保留原来有值的字段 → **不要覆盖已有翻译**。
- 网格结果集列名要**全英文**（`SubNeedQty` 这类），表头由客户端按 `SysText` 翻译。

### 6.2 客户端脚本（`MESTxnObject.ObjectScript`）

C# 形态 `namespace ScriptProj { public class OrBitClass { ... } }`。常用事件：

| 事件 | 用途 |
|---|---|
| `ButtonClickBefore(string ButtonName)` | 按钮前置校验，返回 `false` 退回 |
| `ButtonClick(string ButtonName)` | **主入口**，在这里 `Scripter.RunMethod("方法名")` 串多个网格 |
| `ButtonClickAfter(string ButtonName, bool SPResult, string SPMessage)` | 按钮后置（清空逻辑常放这里） |
| `RowSelected(string ParameterName, string CellA, string CellB)` | 网格选中行 |
| `ParameterEnter` / `EnterPressed` | 输入框焦点 / 回车 |
| `LotSNScanned(string LotSN)` | 批号扫描成功 |
| `TabActive()` | 页签选中 |

写法要点：按钮名比较用 `ButtonName.ToUpper() == "COMPARE".ToUpper()`。脚本改不了就让用户在客户端改，**交付件里写明要加哪几行**。

⚠️ **写 `MESTxnObject.ObjectScript` 时不要转义单引号**：用 `UPDATE ... SET ObjectScript = '<源码>'` 或参数化写入时，若把源码里的 `'` 写成 `''`，客户端读到的是 `''0''` → C# 编译器报 **CS1011「空字符」**（2026-12-04 实例：14 处报错，全在 `PadLeft(2, '0')`、`Split(' ')` 附近）。
**用参数化写入、原样存**，不要做 `Replace("'", "''")`。（客户端本身不转义单引号 —— 双写是我们自己的部署脚本干的，转义一次就够，不要套两层。）

另注：`.NET Framework` **没有** `string.PadLeft(int, string)` 重载，只有 `PadLeft(int, char)` —— 要补位就用 `PadLeft(2, (char)48)`。

⚠️ **客户端编译器比本地旧**：本地 `csc`（.NET 4.0）编译通过 ≠ 客户端能编译。用 `scripts/compile_object_script.ps1` 校验时 `-ClientDir` 要指**客户端真实安装目录**（`C:\OrBit Systems MOM\OrBit-Browser+\`，不是 `Program Files (x86)` 那份副本）。

修改 `ObjectScript` 后，在生成或提交入库 SQL 前，从仓库根目录运行本地编译检查。例如，`ToolingPrepCheck` 引用了 Excel Interop：

```powershell
.\scripts\compile_object_script.ps1 `
    -Source .\tasks\jiban-mes-prod\dev\tooling-auto-replenish\ObjectScript.cs `
    -ImportDll Microsoft.Office.Interop.Excel.dll
```

- 工具使用 Windows .NET Framework 编译器和 OrBit 客户端的 `OrBitScript.dll`。客户端装在其他位置时传入 `-ClientDir`，并通过 `-ImportDll` 传入目标对象 `MESTxnObject.ScriptImportDll` 配置的额外程序集。
- 编译失败时按输出的行号和错误码定位。遇到 `CS0136`，检查同一方法的内外层作用域是否声明了同名变量，例如日期文本 `dateText` 与计划数据集 `dsPlan`。
- `MESTxnObjectScriptDoMethod` 用于导出元数据。脚本入库后，重新登录目标客户端，验证页面加载、按钮事件及参数绑定。脚本中的参数名应与 `MESTxnObjectParameter.TxnParameterName` 一致。

### 6.3 布局（`UIStyleLabel` / `UIStyleControl` / `MESTxnObject.UIStyle`）

格式 `[属性|值]` 串：

```
[Anchor|Top,Left][Font|微软雅黑, 9pt][LocationX|1510][LocationY|156][SizeHeight|435][SizeWidth|470][ForeColor|ControlText]
```

可用属性：`LocationX` `LocationY` `SizeWidth` `SizeHeight` `Font` `ForeColor` `BackColor` `Anchor`（按钮还可 `ImageSizeWidth` / `ImageSizeHeight`）。

- `UIStyleLabel` 放标题（绿色加粗），`UIStyleControl` 放控件本体。
- 新网格摆空白区：查同对象既有网格坐标，取最右网格右边界 + 一点。
- 页面件改完**客户端要重新登入**才看到。

### 6.4 值列表过程（`*_ViewList`）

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

`ValueList` 填过程名；联动字段写 `LinkToValueListParameter`。要按上下文过滤时，在过程里读 `@I_OrBitUserId` / `@QueryParameter`。

## 7. 配套只读存储过程

通用红线引 `stored-procedure-rules`（禁显式事务、TRY/CATCH 写 `SqlProcedureIssueLog`、返回 `0`/`-1`、消息带 `ServerMessage:`）。

静态事务场景的接口约定见 **`references/proc-interface.md`**（14 个固定接口参数、`@I_Sender` 传方法名、清空分支要回一行空值等），写过程前先读。

## 8. 新建整个静态事务对象（插件 → 对象 → 参数 → 方法 → 文案）

顺序与模板见 `references/templates.md` §4。要点：

1. `SysParameter` 建参数映射行（`ParameterName='[MESTXN:对象名][N]'`，`ParameterValue=对象名`）。
2. `SysPlugIn` 建插件行（`PluginCommand` 5 位大写、全库唯一、不重复；`PluginFileName='PluginMESStaticTxn.dll'`；`PluginType='1'`；`PluginParameter` 指向第 1 步那串）。
3. `MESTxnObject` 建对象体（`MESTxnObjectType='50'`、`ColumnCount` / `FieldWidth` / `FieldSpace` 参照同类型既有对象、默认 `4 / 200 / 20`）。
4. `MESTxnObjectParameter` 建字段与网格（写全列）。
5. `MESTxnObjectMethod` 建按钮与隐藏方法（写全列）。
6. `SysText` 建文案。**必须有 `TextModule = SysPlugIn.PluginId`（插件主键 `SPI100000xxx`）那一行**，
   `Text1` 英文 / `Text2` 简体 / `Text3` 繁体三个都要填 —— 客户端插件管理页底部的「插件多语言翻译」区读的就是它，
   缺了整片空白。口径来自 `dbo.SysPluginMainView` 源码（`LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule`），
   **不是 `PluginName`、不是 `PluginDescription`、不是对象名**。
   2026-12-04 连错三版：按 `PluginName` 插 → 空；按 `PluginDescription` 插 → 还是空（反查老插件时
   `SysText` 里碰巧有同名行，那是给元对象界面用的，拿巧合当证据）；按 `PluginId` 插 → 才对。
   **拿不准就 `procedure_pull` 把 `SysPluginMainView` 拉到 var/procs/{MCP名}/ 再读文件确认，别猜。**
   完整约定、插入模板和验证 SQL 见 `dev-plugin` §3.1。
   > `dev-mobile-txn` 同理（两边结构同一套），`dev-standard-metadata` 新建插件时也一样。
7. `ObjectScript` / `UIStyle` 单独 UPDATE（`MESTxnObjectSaveData` 不写这两列）。

⚠️ 库内虽有 `AutoGeneratePlugInDoMethod` / `SysPluginSaveData`，但它们写的是 `SysPlugin` 表 —— **基板库没有这张表**，直接调会失败。基板库建插件走手工 INSERT `SysPlugIn` + `SysParameter`（模板见 `references/templates.md` §4.1）。

⚠️ `SysMenu` 挂不了脚本，菜单与权限由业务侧在客户端手工分配。

## 9. 部署、交付与验收

部署（脚本见 `scripts/proc_sql.ps1`）：

```bash
# 解析不执行
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/validate_sql_parse.ps1 -SqlFile <脚本> -EnvName jiban-mes-prod
# dry-run → 提交
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <脚本> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <脚本>
```

`proc_sql.ps1` 按 `GO` 切批，整段一个事务，`-DryRun` 回滚。

⚠️ **正式库与测试库页面件不同源**，页面件不要在测试库试跑。

交付物（`tasks/{MCP名}/dev/{功能英文名}/`）：

| 文件 | 内容 |
|---|---|
| `{过程名}.sql` | 存储过程（空壳 + ALTER，见 `stored-procedure-rules`） |
| `{功能名}_page.sql` | 参数行 + 方法行 + SysText，**幂等可重跑**（先查在不在，在则 UPDATE 对齐） |
| `{功能名}_page.rollback.sql` | 反向 DELETE，**只删自己新增的行** |
| `README.md` | 口径、前置依赖、客户端要手工改的步骤（脚本 / 菜单 / 权限） |

**验收表（逐条过，不过不算完）**：

| 检查 | 判据 |
|---|---|
| 参数行落地 | 新行存在，`IsGrid` / `IsHidden` / `ControlLine` / 样式符合预期 |
| **无 NULL 列** | 参数表逐列查 NULL，与同对象既有行一致 |
| 方法行落地 | `SQLDoTxn` / `RefreshGridParameter` / `TxnParameter` 指向对的过程和网格 |
| **无 NULL 列** | 方法表逐列查 NULL，与同对象既有行一致 |
| SysText | 新翻译各一行，`Text2` 非空；已有翻译没被覆盖 |
| **插件名翻译** | `TextModule = SysPlugIn.PluginId`（插件主键）那一行存在，`Text1`/`Text2`/`Text3` 三列都非空（§8 第 6 步）。发布后必查（**照 `SysPluginMainView` 的关联方式**）：<br>`SELECT p.PluginCommand, p.PluginName, RTRIM(p.PluginId) AS PluginId, t.Text1, t.Text2, t.Text3 FROM dbo.SysPlugIn p LEFT OUTER JOIN dbo.SysText t ON p.PluginId = t.TextModule WHERE RTRIM(p.PluginCommand)=N'你的命令'` |
| 过程跑通 | 真实单号执行有预期行；清空分支回一行空值 |
| 客户端 | **重新登入**后网格/表头/按钮正常，页面无空白控件 |

## 10. 坑速查

1. **漏写列留 NULL** → 客户端控件初始化崩，整页空白。写全列 + 逐列查 NULL（§5）。
2. `ControlLine` 留 NULL → 网格不显示或布局乱。取同对象既有网格的值。
3. `@I_Sender` 传的是**被调方法名**，不是按钮名。
4. 结果集列名要**全英文**，表头走 `SysText`。
5. `SysTextSaveModuleValue` 把空串转 NULL，属正常，别补。
6. `ParameterSequence` / `MethodSequence` 是 char(2)。
7. `SysPlugIn.PluginCommand` 全库唯一，重复会 `NamingConflicts`。
8. 正式库与测试库页面件**不同源**，页面件别在测试库试跑。
9. 页面件改完客户端要**重新登入**。
10. `SysMenu` 挂不了脚本，菜单与权限交业务侧。
11. 对象名查不到 / 查到多行 → 停，别猜。
12. `MESTxnObjectSaveData` 不写 `ObjectScript` 和 `UIStyle`，这两列要单独 UPDATE。

## 11. 还没确认的（现场核实用，别当成结论）

| # | 问题 | 怎么查 |
|---|---|---|
| 1 | `ColumnCount` / `FieldWidth` / `FieldSpace` 的确切含义（推测是每行列数、控件宽、间距；`FieldWidth=200 + FieldSpace=20` 与既有 X 坐标间距 240 吻合） | 对比不同 `ColumnCount` 对象的界面表现，问现场 |
| 2 | `IsUserUI` / `IsStaticRun` 的确切含义 | 同样对比界面表现。`IsDefaultMESTxn=1` 已确认：会被 `Specification_AutoCreateMESTxnObjectDoMethod` 加到所有 Spec 上 |
| 3 | `ControlLine` 取值语义（`4/5/6/10/12/13/15` 各代表什么） | 对比同对象多网格的 `ControlLine` 与界面表现 |
| 4 | `ParameterSequence` 用 `ZZ` 是否与数字排序等价 | 客户端页签/字段顺序验证 |
| 5 | 客户端「自动生成插件」在本库是否可用（`AutoGeneratePlugInDoMethod` 写的是 `SysPlugin` 表，基板库无此表） | 现场让客户端生成一次，看落到哪张表 |

## 12. 参考

| 内容 | 路径 |
|---|---|
| 全列清单 + 标准 SaveData 过程签名 | `references/columns.md` |
| SQL 模板（加网格/加按钮/建对象/建插件/查 NULL） | `references/templates.md` |
| 存储过程接口约定（`@I_*`、`@I_Sender`、清空分支） | `references/proc-interface.md` |
| 真实案例（新建对象 + 加网格的全过程与坑） | `tasks/jiban-mes-prod/dev/smt-station-bom-compare/README.md` |
| 存储过程通用红线 | `.claude/skills/stored-procedure-rules/SKILL.md` |
| 已有静态事务只读梳理 | `.claude/skills/ops-static-txn-survey/SKILL.md` |
