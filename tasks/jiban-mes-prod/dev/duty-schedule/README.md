# 值班 / 早班排班维护页 —— 交付说明

- 目标库：**基板 MES 正式 `jiban-mes-prod`**（172.16.9.111 / OrBitXIZC）
- 交付形态：MES 静态事务对象（PC 端）
- 插件命令：`SDTY`，插件名「值班早班排班」
- 事务对象：`DutySchedule`（`MESTxnObjectType='50'`）
- 状态：**2026-12-10 已发布基板正式库**
  - 首次发布 `3a93f12972a94d09b358f61064ffcb6f`（表 + 过程 + 页面件 + 首版脚本）
  - 客户端编译报错修正后二次发布 `22ed9b0f4492492fb7514deb3eef8705`（方法拆分 + 修正脚本）
  - 「未指定月份」弹 4 次修正后三次发布 `c22286bd873c446f9d77a6842b03c7bf`（月份解析 + 不回提示消息 + 只首次加载）
  - 「月份默认当月」后四次发布 `a84e322e333f47c3923c8bcf5dd00ac9`（月份参数改文本框 + 脚本写默认当月 + 日期解析放宽）
  - 「网格增删改由脚本控制」后五次发布 `941eb071545d446f8c075c1083b1d958`（网格开关 + 新增行/删除当前行两个按钮）
  - 「编辑列替代新增/删除」后六次发布 `a3c89bccd7f7494a9c95f819eabd29cb`（网格末尾「编辑」按钮列 + 行编辑弹窗，两个按钮隐藏）
  - 「单元格内直接选日期/人员」后七次发布 `3b58827f427b46a99b5e1b54f681f428`（日期列日历、人员列下拉、编辑列放开修改、删除列删行，去掉弹窗）
  - 现场四点反馈后八次发布 `c5430fa32aec472f8a0eb81008bb6e72`（唯一「编辑」列点开 新增/修改/删除 菜单、人员联动加固、清空按钮图标）
  - 「网格空白 + 月份值列表」后九次发布 `b77d3cec8bf74102b9745584fd9a4c30`（Load 无数据回一行空行、月份挂动态值列表、脚本绑表加保护）
  - 「网格依旧空白」后十次发布 `456702c4bdec491784fca5da872991e2`（两个查询方法改可见按钮 + 页签激活自动执行，页面不再依赖脚本出数据）
  - 「网格出列头但无编辑列、无法编辑」后十一次发布 `23eeb0f69c0d4792bb43d45c531de90f`（脚本找网格四层兜底、数据源退回读参数 DataSet、月份标签改回「月份」）
  - 仍无编辑列后十二次发布 `165308920a76450f99583d5e2f65f589`（脚本加 `ShowDiagnostic`，把面板控件结构打到客户端日志，停止猜测）
  - **根因定位后十三次发布 `8939bee6deac4968aad8b239f20374dc`**（ObjectScript 换行改 CRLF —— 此前是 LF-only，客户端静默不执行脚本）
  - CRLF 后仍无日志 → 十四次发布 `4ef812bad027402f8517596a77a916cb`（补 `ScriptImportDll` + 换最小验证脚本定位），released
  - **最小脚本验证通过**（日志四条：`ScriptLoad 已执行 OK` / `ButtonClick=LoadSaturdayDuty` / `ButtonClick=LoadEarlyShift` / `TabActive 已执行 OK`）
  - 换回完整脚本 → 十五次发布 `45d380a5b1bb4f60a68966e6214c410a`，released

### 根因（2026-12-14 定论）

**`MESTxnObject.ScriptImportDll` 为空 → 客户端脚本编译失败且静默不执行。**
与同库已上线 `ToolingPrepCheck` 逐列比对 23 列，唯一差异就是这一列。
补成 `C:\OrBit Systems MOM\OrBit-Browser+\OrBitScript.dll` 后脚本立即执行。

### 第二个根因：`ScriptImportDll` 要含 Infragistics

最小脚本能跑、完整脚本（`using Infragistics.Win.UltraWinGrid`）一行日志都没有 → 客户端编译期找不到该程序集、静默失败。
`ScriptImportDll` 由 `...\OrBitScript.dll` 改为：

```
Infragistics4.Win.UltraWinGrid.v16.2.dll,Infragistics4.Win.v16.2.dll,Infragistics4.Shared.v16.2.dll
```

格式照库里既有写法：dll **文件名逗号分隔**，客户端在自己目录下找。
（客户端目录里 UltraGrid 只有 16.2 版，没有 v9.1 的 UltraWinGrid。）

补完 dll 后完整脚本**仍然没有日志**（2026-12-14 第三次反馈），于是改发**探测脚本**二分：

- `ObjectScript.probe.cs`（4624 字符）：只 `using Infragistics.Win.UltraWinGrid` + 打印 `MESTxnPanel` 子控件数、直接/递归找到的 `UltraGrid` 名字、第一个网格的列数与 `DataSource` 类型。
**探测一轮结果（2026-12-14）**：

```
[DutySchedule探测 ScriptLoad] 子控件=18 直接网格=2[SaturdayDutyGrid,EarlyShiftGrid] 递归网格=2[...] 第一网格列数=0 DataSource=null
[DutySchedule探测 TabActive] 子控件=18 直接网格=2[SaturdayDutyGrid,EarlyShiftGrid] 递归网格=2[...] 第一网格列数=4 DataSource=DataSet
```

结论：**Infragistics 引用可用、网格是面板直接子控件、名字就是 `SaturdayDutyGrid` / `EarlyShiftGrid`、`TabActive` 时数据已到（DataSet、4 列）**。
所以找网格/取数据的代码本来就对，完整脚本失败在**某个具体 API**（客户端目录同时有 v9.1 和 v16.2，客户端可能解析到 v9.1）。

本地用最小引用集（不含 `System.Core.dll`）编译完整脚本**成功**，所以不是引用集太窄。

**探测二轮**：`ObjectScript.probe.cs` 改成能力反射探测，运行时打印
`UltraGrid` 所属程序集名/版本、`ColumnStyle` 全部枚举值、`UltraGridColumn.Header`/`Caption` 属性类型、
`UltraGridOverride` 的 `AllowAddNew`/`AllowUpdate`/`AllowDelete`/`RowSelectors`/`CellClickAction` 是否存在、
`UltraGridAction` 是否有 `EnterEditModeAndDropdown`、`ValueList` 与 `ValueListItems.Add`。

**探测二轮结果（2026-12-14）**：

```
GridAsm=Infragistics4.Win.UltraWinGrid.v16.2 / v16.2.20162.2040
ColumnStyle(42)=含 EditButton / DropDownList / DropDownCalendar / Date / DateTime ...
Col.Header=ColumnHeader;  Col.Caption=null          ← 只能用 Header.Caption
Ov.AllowAddNew=AllowAddNew; AllowUpdate/AllowDelete/RowSelectors/CellClickAction=ok
Action.EnterEditMode=y; EnterEditModeAndDropdown=y
ValueList=Infragistics.Win.ValueList;  v9.1=null
```

结论：**客户端就是 16.2（与本地同一个 dll）**，用到的 API 全部存在，语法也是老写法（无 `?.`/`var`/lambda）。
v3 紧凑版（17210 字符）**仍然没有日志**，说明不是体积问题。
唯一异常信号是探测里的 `VLI.Add=err`：`ValueListItemsCollection` 在客户端**加载失败**，而 v3 直接调了 `vl.ValueListItems.Add(...)` → 编译期缺类型。
于是 v4 **彻底去掉 ValueList / 下拉**（人员列改为普通文本，服务端仍按工号或姓名反查四人），其余保留。

同时修了截图里的按钮重叠：【保存】【推送】被两个「读取」按钮盖住，四个按钮位置改为 1200 / 1310 / 1420 / 1530。

另一个同轮修正：`ButtonClick` 不再处理 `LoadSaturdayDuty` / `LoadEarlyShift` ——
日志实证客户端点这两个按钮会回调 `ButtonClick("方法名")`，脚本里再 `RunMethod` 会递归。
改成只补 `MakeEditable`；`TabActive` 也不再 `Reload`（两个 Load 方法已设 `IsAutoRunWhenTabActive=1`）。

### 脚本不执行的排查（2026-12-14）

与同库已上线且脚本正常工作的 `ToolingPrepCheck` **逐列比对 23 列**，唯一差异是 `ScriptImportDll`：

| 列 | ToolingPrepCheck | DutySchedule（修前） |
|---|---|---|
| `ScriptImportDll` | `C:\OrBit Systems MOM\OrBit-Browser+\Microsoft.Office.Interop.Excel.dll` | 空 |

`ScriptImportDll` 已补成 `...\OrBitScript.dll`。同时换最小验证脚本（`ObjectScript.min.cs`）用于二分定位：

1. 重启客户端后底部出现 `[DutySchedule最小脚本]` → 执行链路已通，换回 `ObjectScript.cs` 完整脚本；
2. 仍无任何日志 → 问题在客户端加载/缓存层（需彻底关闭客户端进程，不只是重新登入），要现场协助查客户端日志文件。

### ⚠️ ObjectScript 必须 CRLF

库里**所有**既有 `MESTxnObject.ObjectScript` 都是 CRLF；本对象一开始写的是 LF-only，
客户端按 Windows 换行解析脚本 → **脚本静默不执行**（底部一行日志都没有、脚本加的「编辑」列不出现）。

- 源码 `ObjectScript.cs` 保持 CRLF；`scripts/object_script_tool.ps1` 生成 SQL 时也会规范化成 CRLF。
- **但 `publish_sql` 走文件传输会吃掉 `\r`**，只发 `ObjectScript.apply.sql` 写进去仍是 LF。
  发布后必须再跑 `DutySchedule_fix_crlf.sql`（纯 SQL `REPLACE`，不依赖文件换行），并回查：
  ```sql
  SELECT LEN(ObjectScript) AS TotalLen, LEN(REPLACE(ObjectScript, NCHAR(13), N'')) AS NoCR_Len,
         CASE WHEN ObjectScript LIKE N'%' + NCHAR(13) + N'%' THEN N'CRLF' ELSE N'LF_only' END AS LineEnding
  FROM dbo.MESTxnObject WHERE MESTxnObjectName = N'DutySchedule';
  ```
  `TotalLen - NoCR_Len` = 换行个数，大于 0 且 `LineEnding=CRLF` 才算对。

## 一、口径

| 项 | 内容 |
|---|---|
| 页面 | 一个页面两个网格：上方「周六值班排班」，下方「每月早班排班」 |
| 人员 | 固定四人：卓镇宇 1003439、熊思思 1003153、杨欣雨 1003076、饶友明 2061399 |
| 周六值班网格列 | 值班日期 / 工号 / 姓名 / 备注（一行 = 一个周六日期） |
| 早班网格列 | 早班日期 / 班次 / 工号 / 姓名 / 备注（一行 = 一个早班日期，班次默认「早班」） |
| 存储 | 两张物理表：`SaturdayDutySchedule`、`MonthlyEarlyShiftSchedule` |
| 编辑 | 单元格内直接选：日期列点开**日历**、工号/姓名列点开**下拉**（四人，两列联动），不手输。整张表始终可编辑。行尾唯一一列**「编辑」**，点开弹出 **新增 / 修改 / 删除** 三项菜单（这一版 Infragistics 的 `col.Editor` 只接受 `EmbeddableEditorBase`，没有容器型编辑器，单元格里嵌不进三个并排按钮）。按钮只显示文字，无图标 |
| 月份 | 页面左上角月份**下拉**，值列表 `DutyMonth_ViewList` 按 `GETDATE()` 动态给 **上个月 / 这个月 / 下个月**（格式 `yyyy-MM`）；服务端解析不出就按当月兜底 |
| 保存 | 「保存」按钮。按**当月全量覆盖**语义：网格里有的行写入，网格里没有的当月行作废（`IsCancel=1`，不物理删） |
| 推送 | 「推送」按钮，把当月两张表推企业微信群（周六值班一条、每月早班一条） |

## 二、文件

| 文件 | 内容 |
|---|---|
| `plan.md` | 需求口径与实施方案 |
| `SaturdayDutySchedule_MTable.sql` | 周六值班排班表 + `SysObject` 登记（前缀 `SDS1`） |
| `MonthlyEarlyShiftSchedule_MTable.sql` | 每月早班排班表 + `SysObject` 登记（前缀 `MES1`） |
| `proc/DutyEmployee_ViewList.sql` | 四人值列表 |
| `proc/DutyMonth_ViewList.sql` | 月份值列表：按 `GETDATE()` 动态返回 上个月 / 这个月 / 下个月 |
| `proc/Txn_SaturdayDutyLoad.sql` | 读周六值班网格（按月份） |
| `proc/Txn_EarlyShiftLoad.sql` | 读早班网格（按月份） |
| `proc/Txn_DutyScheduleSave.sql` | 保存两个网格（JSON 入参，全量覆盖语义） |
| `proc/Txn_DutySchedulePush.sql` | 推企微群 |
| `DutySchedule_page.sql` | 插件 + 事务对象 + 5 个参数 + 4 个方法 + 文案（幂等） |
| `DutySchedule_page.methods.sql` | 方法拆分：可见按钮 SaveSchedule/PushSchedule 置空 SQLDoTxn，新增隐藏方法 SaveScheduleData/PushScheduleData 走服务端过程 |
| `DutySchedule_page.month.sql` | 月份参数 DutyMonth 由日期控件（D）改成文本框（C，格式 yyyy-MM），提示文案写清格式 |
| `DutySchedule_page.gridops.sql` | 新增两个按钮 AddScheduleRow / DeleteScheduleRow（后被编辑列替代，已隐藏） |
| `DutySchedule_page.editcol.sql` | 隐藏 AddScheduleRow / DeleteScheduleRow（改由网格「编辑」列替代） |
| `DutySchedule_page.icons.sql` | 清空所有方法的 `ButtonPicture`（客户端图标库里没有对应 ico，按钮只显示文字） |
| `DutySchedule_page.monthlist.sql` | 月份参数 `DutyMonth` 挂动态值列表 `DutyMonth_ViewList`（依赖该过程先在库） |
| `DutySchedule_page.loadbtn.sql` | 两个查询方法改为可见按钮「查周六值班」「查每月早班」+ `IsAutoRunWhenTabActive=1`（页面不再依赖脚本出数据） |
| `DutySchedule_page.label.sql` | 月份提示文案直接 UPDATE 成「月份」（`SysTextSaveModuleValue` 已有行时不覆盖 Text2） |
| `DutySchedule_fix_crlf.sql` | **每次发布 `ObjectScript.apply.sql` 之后必须跑**：把 `ObjectScript` 换行转成 CRLF（`publish_sql` 会吃掉 `\r`） |
| `DutySchedule_fix_importdll.sql` | 设置 `MESTxnObject.ScriptImportDll` 为 Infragistics 16.2 三个 dll（逗号分隔；缺了客户端编译脚本失败且静默不执行） |
| `ObjectScript.min.cs` / `ObjectScript.min.apply.sql` | 最小验证脚本（只打日志，已验证可执行） |
| `ObjectScript.probe.cs` / `ObjectScript.probe.apply.sql` | 探测脚本：验证 Infragistics 引用 + 打印网格真实名字/列数；**当前库里就是它** |
| `ObjectScript.v4.cs` / `ObjectScript.v4.apply.sql` | **当前库里就是它（15347 字符）**：编辑列 + 日历 + 三项菜单（**无下拉**，去掉了 ValueList） |
| `ObjectScript.v3.cs` / `ObjectScript.v3.apply.sql` | 紧凑版（含下拉，17210 字符，编译不过，保留备查） |
| `ObjectScript.cs` / `ObjectScript.apply.sql` | 早期带诊断的完整脚本（36669 字符，编译不过，保留备查） |
| `DutySchedule_page.rollback.sql` | 回退：只删本次新增的页面件行 |
| `ObjectScript.cs` | 客户端脚本：加载、网格编辑、保存回传、推送触发 |
| `ObjectScript.apply.sql` | ObjectScript 入库 SQL（由 `scripts/object_script_tool.ps1` 生成，勿手改） |
| `ObjectScript.publish.sql` | 手工入库模板（贴源码用，日常走上面的 apply.sql） |

## 二之一、客户端脚本本地校验（必做）

`scripts/object_script_tool.ps1` 是新写的工具：**编译校验 + 生成入库 SQL**。旧脚本
`scripts/compile_object_script.ps1` 默认客户端目录指向不存在的 `OrBit Systems Inc/OrBit-Browser Pro`，
也没引用 Infragistics，用了 UltraGrid 的脚本在本地一律编不过，只能等客户端报错。

```powershell
# 编译校验 + 生成入库 SQL（一步）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/object_script_tool.ps1 `
    -Action all -Source tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.cs `
    -ObjectName DutySchedule -OutFile tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.apply.sql
```

- 客户端目录自动探测：`C:\OrBit Systems MOM\OrBit-Browser+` → `%ProgramFiles(x86)%` → `%ProgramFiles%`，可用 `-ClientDir` 或环境变量 `ORBIT_CLIENT_DIR` 覆盖。
- 自动引用 `OrBitScript.dll` + `Infragistics4.Win.UltraWinGrid.v16.2.dll` 等 4 个 Infragistics 程序集。
- 源码含单引号时直接报错（嵌进 `N'...'` 会让客户端 C# 报 CS1011）。

### 本次客户端报错的三条根因（都已修）

| 报错 | 根因 | 修法 |
|---|---|---|
| 17 处「当前上下文中不存在名称 Scripter」 | `Scripter` 不是 `OrBitAPI` 的成员，必须由脚本类自己声明 | 加 `public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();`（照 `sn-batch-query-excel` 那份） |
| 「UltraGrid 不包含 AllowAddRows/AllowDeleteRows 的定义」 | 这两个属性不存在，是猜的 | 反射查到的真实开关在 `DisplayLayout.Override` 上：`AllowAddNew`（`AllowAddNew.TemplateOnBottom`）、`AllowDelete`、`AllowUpdate`、`RowSelectors`、`CellClickAction`。`RowsCollection` 没有 `Add` 方法，新增行只能走数据源（DataTable） |
| 表头变英文 | v16.2 的 `UltraGridColumn.Caption` 是对象 | 改用 `col.Header.Caption` |

### 现场反馈修正记录

| 现象 | 根因 | 修法 |
|---|---|---|
| 页面刚打开就弹 4 次「未指定月份」 | ①客户端打开页签时自动执行带 `RefreshGridParameter` 的方法，两个 Load 各一次；②脚本 `TabActive()` 又各跑一次 = 2×2；③两个 Load 在月份为空时回 `ServerMessage:未指定月份`，客户端把 `ServerMessage` 弹成消息框 | Load/Push/Save 四个过程的月份解析改宽松格式（`yyyy-MM` / `yyyy-MM-dd` / `yyyy/MM/dd` / 完整时间戳，解析不出当月）；Load 成功不再回消息、月份为空不再报错；脚本加 `_loaded` 标志，`TabActive` 只首次加载 |
| 用户要求「脚本自定义网格，允许修改删除」 | 之前只换了可写 DataTable，增删行依赖网格默认行为，没实测 | 脚本 `EnableGridOps` 显式打开 `Override.AllowAddNew=TemplateOnBottom` / `AllowDelete` / `AllowUpdate` / `RowSelectors` / `CellClickAction=Edit`；新增【新增行】【删除当前行】两个按钮（纯客户端入口），删除按网格当前激活行从数据源移除，兜底 `UltraGridRow.Delete()`；`CurrentGridName` 按焦点网格决定操作哪个网格 |
| 用户要求「添加编辑列，替代新增和删除」 | 两个按钮要判断当前操作哪个网格，容易删错 | 第一版做成行内「编辑」按钮 + 弹窗（已废弃）。用户澄清：**编辑列 = 允许修改这一行，删除列 = 删这一行**，不是弹窗 |
| 用户要求「点击值班日期是日期选择而不是手输，点击人员也是选择」 | 上一版把日历和下拉做在弹窗里，网格单元格仍是文本框 | 日期列 `Style = DropDownCalendar`（列类型由字符串转 `DateTime`）；工号列、姓名列 `Style = DropDownList` + 四人 `ValueList`，`AfterCellUpdate` 事件让两边联动；末尾两列 `EditAction`「编辑」（点一下把该行数据单元格 `Activation` 放开，再点变「完成」锁定）与 `DeleteAction`「删除」（`MessageBox` 确认后 `table.Rows.Remove`）；默认 `LockAllRows` 整表只读，底部新增行可直接填 |
| 现场反馈四点：①人员两列是联系在一起的，要改 ②「编辑」无法生效、客户端一直允许编辑 ③图标都没有 ④要的是一列「编辑」里放新增/删除/修改三个按钮，不是三列 | ①联动只挂了一个事件，客户端不触发就断 ②脚本设的单元格级 `Activation` 客户端不认 ③客户端图标库没有对应 ico ④做成了两列 | ①`AfterCellUpdate`/`CellChange`/`CellListSelect` 三个事件都挂联动，保存前再用 `ResolvePerson` 兜底补齐另一列（不依赖事件） ②去掉锁行逻辑，整表保持可编辑 ③`DutySchedule_page.icons.sql` 清空 `ButtonPicture` ④唯一一列「编辑」（`Style = EditButton`），点开 `ContextMenuStrip` 三项菜单；先试过 `UltraControlContainerEditor` 内嵌三个按钮，编译证实 `col.Editor` 只接受 `EmbeddableEditorBase`，该类不可赋值，这条路不通 |
| 2026-12-11 现场截图：月份框空、两个网格整块空白（连列头都没有）、日志无报错 | 两张表里还没有数据，Load 过程在 0 行时只回空结果集，客户端不建列；第三版我把「回一行空值」的分支删掉了 | 两个 Load 过程改成：**当月有数据回数据，没有也回一行带类型的空行**（列头一定在，空行可直接填）；脚本 `MakeEditable` 加保护：表没有列不绑、任何一步失败把 `DataSource` 还原成服务端数据 |
| 用户要求「月份选择写值列表，动态的，上个月/这个月/下个月，`GETDATE()` 控制」 | 月份原来是文本框，靠脚本写默认值 | 新增 `DutyMonth_ViewList` 过程按 `GETDATE()` 动态返回三个 `yyyy-MM`；参数 `DutyMonth` 设 `IsValueListUsage=1`、`ValueList='DutyMonth_ViewList'` |
| 2026-12-11 二次反馈：月份下拉成功，**网格依旧空白、无法编辑** | 月份下拉生效说明页面配置在读；网格空白说明客户端没把 Load 的结果集刷进网格，之前全靠脚本 `RunMethod` 撑着 | 两个查询方法改为**可见按钮**「查周六值班」「查每月早班」（客户端原生按钮 → 跑过程 → 按 `RefreshGridParameter` 刷网格），并开 `IsAutoRunWhenTabActive=1`；脚本绑完表再检查网格有没有列，没有就还原服务端数据。**脚本编不过也不影响出数据** |
| 2026-12-14 截图：网格已出列头（值班日期/工号/姓名/备注、早班日期/班次/工号/姓名/备注），但**没有「编辑」列、单元格无法编辑**；月份下拉可用，标签仍是「月份(格式 2026-12)」 | 列头是客户端按 `SysText` 翻的，说明服务端数据到了；没有「编辑」列说明脚本 `MakeEditable` 没生效 —— 脚本只在 `MESTxnPanel` 的**直接子控件**里按名字找网格，网格若嵌在容器里就找不到；`grid.DataSource` 为空时也直接放弃 | `FindGrid` 改四层兜底：直接子控件按名 → 递归全部子控件按名 → 递归找全部 `UltraGrid` 按从上到下排序（第一个算周六值班、第二个算每月早班）；`GetWritableTable` 在 `grid.DataSource` 为空时退回 `Scripter.GetParameterDataSet(网格参数名)`；月份标签直接 `UPDATE SysText` |
| 2026-12-14 二次截图：列头依旧、**仍无「编辑」列**，月份标签仍是旧文案 | 查库确认对象配置与已上线的 `ToolingPrepCheck` 一致（`IsRunObjectScript=1`、类型 50），脚本该跑；问题在运行时找不到网格，两次兜底都没命中 | 不再猜：脚本加 `ShowDiagnostic(stage)`，`ScriptLoad` / `TabActive` 各打一次到客户端日志 —— `MESTxnPanel` 是否为空、直接子控件数量与前 12 个「类型:名字」、递归找到的 `UltraGrid` 数量与每个的 Name / DataSource 类型、网格参数 DataSet 读取结果。**拿到这条日志再定改法** |
| 2026-12-14 反馈「底部无日志」 | 诊断都没打出来 = **脚本根本没执行**。查库对比：库里数百个既有 `ObjectScript` 全部是 CRLF，本对象是 LF-only；客户端按 Windows 换行解析脚本，LF 版静默不执行 | `ObjectScript.cs` 与生成工具都规范化成 CRLF；**`publish_sql` 会吃掉 `\r`**，所以发布后再跑 `DutySchedule_fix_crlf.sql` 用纯 SQL `REPLACE` 转 CRLF。现网已核实：36222 字符 / 1116 个 CR / `LineEnding=CRLF` |

## 三、部署顺序（正式库）

```powershell
# 1. 解析校验
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName jiban-mes-prod
# 2. dry-run → 正式
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <文件> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <文件>
```

顺序：

1. `SaturdayDutySchedule_MTable.sql`
2. `MonthlyEarlyShiftSchedule_MTable.sql`
3. `proc/Txn_SaturdayDutyLoad.sql`
4. `proc/Txn_EarlyShiftLoad.sql`
5. `proc/Txn_DutyScheduleSave.sql`
6. `proc/Txn_DutySchedulePush.sql`
7. `proc/DutyEmployee_ViewList.sql`
8. `DutySchedule_page.sql`
9. `DutySchedule_page.methods.sql`（方法拆分；已发过则可跳过）
10. `DutySchedule_page.month.sql`（月份参数改文本框；已发过则可跳过）
11. `DutySchedule_page.gridops.sql`（新增行/删除当前行按钮；已发过则可跳过）
12. `DutySchedule_page.editcol.sql`（隐藏上述两个按钮，改用编辑列；已发过则可跳过）
13. `DutySchedule_page.icons.sql`（清空按钮图标；已发过则可跳过）
14. `proc/DutyMonth_ViewList.sql`（月份值列表；已发过则可跳过）
15. `DutySchedule_page.monthlist.sql`（月份挂值列表；**必须在 14 之后**，脚本里有前置校验）
16. `DutySchedule_page.loadbtn.sql`（查询方法改可见按钮 + 自动执行；已发过则可跳过）
17. `ObjectScript.apply.sql`（先用 `scripts/object_script_tool.ps1` 重新生成）
18. `DutySchedule_fix_crlf.sql`（**必须在 17 之后**：发布管道会吃掉 `\r`，用纯 SQL 转 CRLF 并回查）

⚠️ 正式库与测试库页面件不同源，页面件不要在测试库试跑。
⚠️ 同一批次内不能创建后立刻调用（编译期对象尚不存在），自检要分开跑。

## 四、客户端要手工做的（脚本做不了）

| # | 事项 | 说明 |
|---|---|---|
| 1 | 挂菜单、分权限 | 静态事务的 `SysMenu.AccessList` 是加密签名，脚本造不出。由业务侧在客户端把 `SDTY` 挂到指定菜单组并授权 |
| 2 | 填企微群 Key | `SysParameter` 新增 `DutyScheduleWXKey` = 群机器人 Key；不填则推送按钮提示「未配置企业微信群机器人 Key」 |
| 3 | 可选参数 | `DutySchedulePushEnabled`（1=启用，默认启用）、`DutyScheduleWXMentions`（@ 的工号，默认四人） |
| 4 | 重新登入 | 页面件改完必须重新登入才看到新插件 |
| 5 | 按钮图标 | 已按现场反馈清空（`DutySchedule_page.icons.sql`），按钮只显示文字 |

## 五、验收

| 检查 | 判据 |
|---|---|
| 表 | 两张表存在，`SysObject` 里有这两行（前缀 `SDS1` / `MES1`） |
| 过程 | 五个过程存在；用真实月份跑 Load 返回当月数据 |
| 参数行 | 5 行，`IsGrid`：两个网格为 1，其余为 0；**逐列无 NULL** |
| 方法行 | 8 行：`LoadSaturdayDuty`/`LoadEarlyShift`/`SaveScheduleData`/`PushScheduleData` 隐藏且 `SQLDoTxn` 指向对应过程；`SaveSchedule`/`PushSchedule` 可见、`SQLDoTxn` 为空（逻辑在客户端脚本）；`AddScheduleRow`/`DeleteScheduleRow` 已隐藏；`ButtonPicture` 全为空；**逐列无 NULL** |
| 插件 | `SysPlugIn` 有 `SDTY` 一行，`PluginFileName='PluginMESStaticTxn.dll'`；`SysParameter` 有 `[MESTXN:DutySchedule][N]` 映射行 |
| 插件多语言 | `SELECT p.PluginCommand, t.Text1, t.Text2, t.Text3 FROM dbo.SysPlugIn p LEFT JOIN dbo.SysText t ON p.PluginId=t.TextModule WHERE RTRIM(p.PluginCommand)='SDTY'` 三列都非空 |
| 保存 | 网格改一行 → 保存 → 重查库值已变；删一行 → 保存 → 该行 `IsCancel=1` |
| 推送 | 填了 Key 后点推送，群里收到当月两张排班 |
| 客户端 | 重新登入后页面能打开；整表可编辑，日期单元格点开日历、工号/姓名单元格点开下拉且两边联动；点行尾「编辑」弹出 新增/修改/删除 菜单：新增加一行、修改定位到该行日期单元格、删除弹确认后该行消失；页面上不再出现【新增行】【删除当前行】按钮，按钮无图标 |

## 六、已知限制

| # | 限制 |
|---|---|
| 1 | 工号/姓名列是**下拉**（四人，名单查 `SysUser`，查不到用固定四人兜底），选一边另一边自动联动；服务端仍会再校验一次名单，认不出会报错并提示第几行。 |
| 2 | 「每月早班」按日期存，同一日期同一班次只能一行（重复会报错）。 |
| 3 | 保存是当月全量覆盖：库里当月有的、网格里没有的行会被作废。跨月行不受影响。 |
| 4 | 推送只推当月两张表；没有配置 Key 时不推送。 |
| 5 | `ObjectScript.cs` 里网格控件名与参数名一致（`SaturdayDutyGrid` / `EarlyShiftGrid`）；若客户端控件名不同，脚本会退到页面上第一个 UltraGrid，落地时需现场确认。 |
| 6 | 未做：定时自动推送、OA 对接、历史版本留痕、菜单脚本化。 |
| 7 | 「编辑」列是**行内按钮**（`Style = EditButton`），默认要点一下单元格、按钮才出现；想一直显示需设 `ButtonDisplayStyle`，未设。脚本已过本地编译，但下拉/日历/行内按钮/弹出菜单**全部未经客户端实测**。 |
| 8 | 单元格里**嵌不进三个并排按钮**：这个版本 `col.Editor` 只接受 `EmbeddableEditorBase`，`UltraControlContainerEditor` 不可赋值（编译实证）。所以「编辑」列是一个按钮 + 三项弹出菜单。 |
| 9 | 人员联动已加固：三个事件都挂，且保存前 `ResolvePerson` 兜底补齐另一列，不依赖事件是否触发。 |
| 10 | 日期列类型被脚本由字符串改成 `DateTime`（服务端返回 `yyyy-MM-dd` 字符串），保存时再格式化回字符串；异常日期值会留空。 |

## 七、2026-12-14 本轮排查（脚本仍不出日志 + 保存/推送按钮看不到）

现场截图（11:46:52）：两个网格有列头（周六 4 列、早班 5 列）、**无「编辑」列**、底部只有
`11:46:52 - 请按照屏幕提示扫描批号或采集数据.`，**没有任何脚本日志**；页面上只看得见
【读取周六值班】【读取每月早班】两个按钮。

### 已核实的事实

| 项 | 结论 |
|---|---|
| 库里 `MESTxnObject.DutySchedule` | `ObjectScript` = v4（15347 字符、CRLF、不含 ValueList）、`ScriptImportDll` = Infragistics 16.2 三个 dll、`IsRunObjectScript=1`、类型 50 —— 发布内容确实在库里 |
| 八个方法行 | 两个「读取」可见 + `IsAutoRunWhenTabActive=1` + 刷新网格；`SaveSchedule`/`PushSchedule` 可见但 `SQLDoTxn` 为空（逻辑在脚本）；`SaveScheduleData`/`PushScheduleData` 隐藏走服务端过程 |
| v4 编译 | 用客户端目录里的真实 dll（`csc` v4.0.30319 + `OrBitScript.dll` + Infragistics 16.2）**本地编译通过** → 不是引用集/语法问题 |
| `OrBitScript.dll` 的 `OrBitAPI` | `MESTxnPanel` / `ShowMessage` / `GetParameterDataSet` / `GetParameterValue` / `SetParameterValue` / `RunMethod` **全部存在**，签名对得上 |
| 客户端进程 | `Browser.exe` 自 **2026-12-11 10:46:08** 起一直没重启，页面标题仍是 `SDTY[MESTXN:DutySchedule][N]-SDTY`。探针(10:20) / v3(10:22) / v4(10:35) 三次发布全在这个进程存活期内 |
| `%TEMP%\t_full.dll` | 10:19:26 生成，内容是**早期带诊断的完整脚本**（`[DutySchedule诊断]` / `EditAction` / `SaturdayPayload`），此后**没有新的编译产物** → 10:19 之后的脚本版本客户端没再编译过 |

### 结论（两条，按可能性排序）

1. **客户端缓存了旧的编译脚本 / 页面实例，v4 从未被本进程加载。**
   探针那次能出日志，说明页面重新打开时代码确实会重新取；
   但 10:19 之后没有任何新编译产物，进程又三天没重启 → 需要**彻底退出客户端进程再重开**（不是只关页面）。
2. **【保存】【推送】按钮是「被挤出面板」，不是「被盖住」。**
   库里 `LocationX` 是 1200/1310/1420/1530，后两个超出面板可视宽度（屏幕上根本看不到）。
   修法见 `DutySchedule_fix_btnpos2.sql`：改成 900 / 1010 / 1120 / 1230。

### 本轮新增交付物

| 文件 | 用途 |
|---|---|
| `DutySchedule_fix_btnpos2.sql` | 四个按钮移进面板可视区（幂等，替代 `DutySchedule_fix_btnpos.sql`） |

### 待确认 / 未完成

- [ ] **必须现场做一次**：彻底退出 `Browser.exe`（任务管理器确认进程没了）→ 重开 → 重新登入 → 再开「值班早班排班」页，看底部有没有 `[排班脚本 v4] ScriptLoad`。
      有日志 = 脚本已生效，继续核对「编辑」列；没日志 = 客户端确实不取新脚本，需要客户端侧日志/换台机器复现。
- [ ] `DutySchedule_fix_btnpos2.sql` **尚未发布到正式库**（等用户确认后再走 `publish_sql`）。
- [ ] 两张表 `SaturdayDutySchedule` / `MonthlyEarlyShiftSchedule` 里 2026-12 的实际数据行数未核（本轮没查），网格空行是「无数据回空行」还是「有数据没刷新」待定。
- [ ] 客户端把脚本编译错误写到哪儿（无 log 文件、临时目录只有一次编译产物）—— 仍未定位到客户端的错误输出位置。
- [ ] 若重启后仍无日志：下一步做「探针+功能合并」二分脚本（探针侧已验证可跑），逐段加 `MakeEditable` / `Style` / `Hook`。

## 八、第二轮排查（14:06 截图：按钮出来了，脚本仍不执行）

现场 14:06:53 截图：四个按钮【读取周六值班】【读取每月早班】【保存】【推送】**已全部可见**（按钮位置修复生效），
但底部**仍只有** `请按照屏幕提示扫描批号或采集数据.`，**没有任何脚本日志**，网格也**没有「编辑」列**。
→ 按钮（`MESTxnObjectMethod` 行）会随页面重新打开而刷新，**脚本（`MESTxnObject.ObjectScript`）没跟上**。

### 已排除的原因

| 猜想 | 结论 |
|---|---|
| 脚本编译不过 | **排除**。从 `OrBitScript.dll` 字符串复原出客户端的编译引用集：System.dll / System.Core / System.Configuration / System.Data / System.Data.DataSetExtensions / System.Runtime.Serialization / System.ServiceModel / System.Windows.Forms / System.Xml / System.Xml.Linq / System.Web.Services / System.Web / System.Drawing / System.ServiceProcess / OrBitScript.dll / NETRONIC.XGantt.dll / `Infragistics4.*.dll`（通配）+ `ScriptImportDll` 追加项；用**同样的 81 个引用**在本地 `csc` 编译 v4 **成功**（0 错 0 警）。客户端本来就默认引用全部 Infragistics4 16.2 程序集，`ScriptImportDll` 里那三个 Infragistics dll 是多余的 |
| 类/命名结构不对（"Couldn't load class."） | **排除**。min / probe / v3 / v4 / 完整版都是 `namespace ScriptProj { public class OrBitClass }`，完全一致 |
| `OrBitAPI` 缺方法 | **本机 dll 上不缺**（`MESTxnPanel` / `ShowMessage` / `GetParameterValue` / `SetParameterValue` / `GetParameterDataSet` / `RunMethod` 全在），但**客户端实际用的那份还没验证过** → 见 step1 |
| CRLF | 库里已是 CRLF（15347 字符 / 497 个 CR），排除 |
| 客户端缓存旧脚本 | **未排除**。客户端 `Browser.exe` 进程自 12-11 10:46 起一直没重启；`%TEMP%` 里最后一次脚本编译产物停在 10:19（内容是早期带诊断那版） |

### 服务器端新线索

- 客户端取对象定义走 `dbo.MESTxnObjectMainView`（`sys.sql_modules` 查到），**它的返回列里没有 `ObjectScript`** ——
  脚本是另一条路发的（`dbo.MESTxnObjectScriptDoMethod`，8825 字符，**正文本轮没读**）。
  → 如果这条过程对脚本长度/内容有截断或加工，就能解释「小脚本能跑、大脚本不能」。**下一步先读这个过程。**

### 本轮新增交付物

| 文件 | 用途 |
|---|---|
| `ObjectScript.step1.cs` / `ObjectScript.step1.apply.sql` | **二分定位脚本**（3036 字符，形态=已验证可跑的 probe）：底部会打印 ①`[排班 step1] ScriptLoad 到达`（= 客户端这次真的取到了新脚本）②`OrBitAPI` 四个方法在客户端到底有没有 ③网格 `DataSource` 类型。已用 `scripts/object_script_tool.ps1` 本地编译通过 |

### step1 用法

```powershell
# 1) 先跑一次证明客户端会取新脚本（发完必须彻底重启客户端）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/object_script_tool.ps1 -Action sql `
    -Source tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.step1.cs `
    -ObjectName DutySchedule -OutFile tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.step1.apply.sql
# 2) 发布 + 跑 DutySchedule_fix_crlf.sql（发布管道会吃掉 \r）
# 3) 彻底退出 Browser.exe → 重开 → 重新登入 → 开「值班早班排班」页 → 看底部日志
```

- 底部**有** `[排班 step1]`：脚本通道正常，问题在 v4 的某段逻辑 → 按 step1 打印的 API 存在性改 v4。
- 底部**没有**：客户端根本没取新脚本 → 去读 `MESTxnObjectScriptDoMethod`，或换客户端版本/换机器复现。

## 九、第三轮（用户提示："最最最开始单元格可编辑，现在无法编辑"）

### 这一条把范围缩到了根因上

「可编辑」从来不是数据库给的：

- 网格参数 `SaturdayDutyGrid` / `EarlyShiftGrid` 的 `IsReadOnly = 0`，和 `ToolingPrepCheck` 一样 → **不是配置只读**；
- 真正开编辑的是脚本里的 `ov.AllowUpdate = DefaultableBoolean.True` / `AllowAddNew` / `AllowDelete`
  （git 里 12-10 首版 `ObjectScript.cs` 第 235 行就有）→ **可编辑 = 脚本在跑**。
- 12-10/12-11 时脚本**确实在跑**（"页面刚打开就弹 4 次未指定月份"就是脚本逻辑产生的），那时能编辑；
  12-11 中午**客户端整包被更新**（`Browser.exe` / `OrBitScript.dll` 等文件时间戳 12-11 10:45~11:16，
  进程 12-11 10:46 启动）之后，脚本开始静默失效 → 表现成"不能编辑、也没有编辑列"。

### 现在最可疑的一条：脚本在**方法签名**里直接引用 Infragistics 类型

| 脚本 | 是否在签名/字段里出现 Infragistics 类型 | 客户端表现 |
|---|---|---|
| `ObjectScript.min.cs` | 否（只 `ShowMessage`） | ✅ 有日志 |
| `ObjectScript.probe.cs` | 否（`using` 只用于别名，网格靠 `Type.GetType` 反射拿） | ✅ 有日志 |
| `ObjectScript.cs`（完整版） | 是（`UltraGrid GetGrid(...)`、`ContextMenuStrip` 等） | ❌ 一行日志都没有 |
| `ObjectScript.v3.cs` / `ObjectScript.v4.cs` | 是 | ❌ 一行日志都没有 |

即：**只要脚本在签名里出现 `UltraGrid` 这类 16.2 类型，客户端就把整个类加载失败 → 零日志**。
本地 csc 能编过（我们工具还多引了 `Infragistics4.Win.UltraWinEditors.v16.2.dll`），但客户端加载
编译产物时解析 16.2 类型失败 → 类起不来 → 连 `ScriptLoad` 都进不去。
这解释了"大小脚本通吃与否"之外的**全部**现象。

### 由此定出的规避路线

**脚本里一个字都不出现 Infragistics 类型，全部走反射。** `ObjectScript.step1.cs` 就是按这个规则写的
（只 `using System / Collections / Reflection / Text / Windows.Forms`，无 Infragistics），
先用它确认通道，再把功能用反射实现。

另外补一条程序集：`ScriptImportDll` 之前只有 UltraWinGrid / Win / Shared，**少了列编辑器所在的
`Infragistics4.Win.UltraWinEditors.v16.2.dll`**（日历 `DropDownCalendar`、下拉 `DropDownList` 都在它里面），
修法见 `DutySchedule_fix_importdll2.sql`。

### 本轮新增交付物

| 文件 | 用途 |
|---|---|
| `DutySchedule_fix_importdll2.sql` | `ScriptImportDll` 补 `Infragistics4.Win.UltraWinEditors.v16.2.dll`（幂等，**待发布**） |
| `ObjectScript.step1.cs` / `.apply.sql` | 不含 Infragistics 引用的二分脚本（上一轮已生成，本轮作为正式验证入口） |

### 下一步判定树

1. 发 `step1` + 彻底重启客户端 → 底部出现 `[排班 step1] ScriptLoad 到达`？
   - **出现** → 通道通，根因坐实 = "签名里引用 Infragistics 类型导致类加载失败"。
     → 正式脚本改写成**全反射**（找网格、设 `AllowUpdate/AllowAddNew/AllowDelete`、加「编辑」列、
     日历/下拉列样式、菜单、保存回传），发布后即可用。
   - **不出现** → 与 Infragistics 无关，转去查脚本下发链路（`ObjectScript` 不在 `MESTxnObjectMainView`
     的返回列里；`MESTxnObjectScriptDoMethod` 是建模用的生成脚本过程，不是下发路径）。

## 十、v5 全反射版已发布（2026-12-14）

用户说"发布，发布" → 已发布到基板正式库 `jiban-mes-prod`，共 4 个文件（顺序执行）：

| # | 文件 | 作用 |
|---|---|---|
| 1 | `ObjectScript.v5.apply.sql` | 新脚本入库（18117 字符，本地 csc 编译通过，0 错） |
| 2 | `DutySchedule_fix_crlf.sql` | `ObjectScript` 换行归一到 CRLF（发布管道会吃掉 `\r`，必须补跑） |
| 3 | `DutySchedule_fix_importdll2.sql` | `ScriptImportDll` 补 `Infragistics4.Win.UltraWinEditors.v16.2.dll` |
| 4 | `DutySchedule_fix_btnpos3.sql` | 六个按钮排布 + 打开【新增行】【删除当前行】 |

### v5 的写法（与 v4 的根本区别）

- **一个 Infragistics 类型都不出现**：`using` 只有 System / Collections / Data / Reflection / Reflection.Emit / Text / Windows.Forms；
  网格一律当 `Control` 拿，靠反射取 `DataSource` / `DisplayLayout` / `Bands` / `Override` / `Columns` / `ActiveRow` / `ClickCellButton`。
- **不挂网格事件委托**：改用客户端按钮回调 `ButtonClick(方法名)`，动作放在
  【新增行】【删除当前行】【保存】【推送】四个按钮上；「编辑」列的弹出菜单用 `DynamicMethod` 动态生成委托，
  绑定到 `ClickCellButton`（运行时才知道委托类型），失败也不影响其它功能。
- 保存：脚本把两个网格拼成 `Txn_DutyScheduleSave` 约定的 JSON（周六 `d/n/m/k`，早班 `d/s/n/m/k`），
  写进隐藏参数 `SaturdayPayload` / `EarlyPayload`，再 `RunMethod("SaveScheduleData")`（方法参数已绑 `DutyMonth,SaturdayPayload,EarlyPayload`）。

### 现网复核（发布后回查 `MESTxnObject` / `MESTxnObjectMethod`）

| 项 | 值 |
|---|---|
| `ObjectScript` | 18117 字符 / `LineEnding=CRLF` / 含 v5 标记 |
| `ScriptImportDll` | `Infragistics4.Win.UltraWinGrid.v16.2.dll,Infragistics4.Win.UltraWinEditors.v16.2.dll,Infragistics4.Win.v16.2.dll,Infragistics4.Shared.v16.2.dll` |
| 六个按钮 | 780 / 890 / 1000 / 1110 / 1220 / 1330，`AddScheduleRow` / `DeleteScheduleRow` 已改为可见 |

### 现场要做（未验证项）

1. **彻底退出 `Browser.exe` → 重开 → 重新登入**（客户端自 12-11 10:46 起一直没重启过）。
2. 打开「值班早班排班」页，底部应出现 `[排班 v5] ScriptLoad 到达` + API 清单 + 两个网格的数据源类型。
3. 有日志 → 网格应出现「编辑」列、单元格可编辑、日期列点开是日历；六个按钮都能点。
   - 日历/下拉依赖 `UltraWinEditors` 已在引用里；
   - 人员列 v5 里是**普通文本**（ValueList 在客户端加载失败，上一版已弃用），工号/姓名由服务端反查四人。
4. 没有日志 → 脚本整类没加载起来，只能回到"客户端不取新脚本"这条线（换客户端版本/换机器复现）。

## 十一、2026-12-15 脚本重写（v7，未发布）

`ObjectScript.cs` 重写为 v7（旧版留在 git 历史，v5 保留为 `ObjectScript.v5.cs`），
`ObjectScript.apply.sql` 已重新生成并本地编译通过；`DutySchedule_page.editmode.sql` 已生成并 parse 通过。
仍是全反射、源码不出现 Infragistics 类型、无单引号、CRLF。

交互：
- 打开页面默认**只读**（`AllowUpdate=False / AllowAddNew=No / AllowDelete=False / CellActivation=ActivateOnly`）
- 点【编辑】（新方法 `EditSchedule`）切到编辑模式：整表可直接改单元格、底部模板行新增、`DeleteScheduleRow` 删当前行（弹确认）
- 点【保存】服务端返回成功后自动锁回只读
- 日期列转 DateTime + 日历下拉；工号/姓名列反射建 `Infragistics.Win.ValueList` 四人下拉并两列联动（建失败则退回文本列）
- 去掉「编辑」列及弹出菜单；新增行只走模板行（`AddScheduleRow` 隐藏）

顺带修掉的 v5 问题：`CreateDelegate` 绑 target 导致事件挂不上、`_hooked` 单 bool 第二网格不挂、删除按 Index 错行、
当前网格靠猜、保存/推送无条件报成功、缺日期行被静默丢弃、探针日志刷屏。

发布顺序：`DutySchedule_page.editmode.sql` → `ObjectScript.apply.sql` → `DutySchedule_fix_crlf.sql` → 彻底重启客户端。

### 脚本不执行的真正根因（2026-12-15 反编译确认）

`OrBitScript.OrBitAPI.ScriptExecute` 编译脚本后，取脚本类型用的是
`foreach (Type t in compiledAssembly.GetTypes()) typeName = t.ToString();`
—— 拿到的是**编译结果里的最后一个类型**，不是按名字找 `OrBitClass`！

v4/v5 里有捕获外部变量的匿名委托（编辑列菜单的 `Click += delegate {...}`），C# 编译器会生成
`OrBitClass+<>c__DisplayClassN`，它排在 `OrBitClass` 后面 → 客户端实例化成这个闭包类 →
`InvokeMember("ScriptLoad")` 抛 MissingMethodException 被吞掉 → `ScriptExecute` 仍返回 true →
**没有日志、没有报错、页面正常打开但脚本什么都没做**。min/probe/step1 没有捕获变量的匿名方法，
编译结果只有 `OrBitClass` 一个类型，所以能跑。反编译 `ScriptExecute` 的 IL 也证实：编译报错才会
返回 false 并弹框；`ScriptLoad` 的异常一律吞掉。

v7 规则：**源码里不能有 lambda / 捕获变量的匿名方法 / 嵌套类 / 其它顶层类**，编译结果只能有
`ScriptProj.OrBitClass` 一个类型。已用真实 `OrBitScript.dll` 调 `ScriptExecute` 验证返回
`ScriptProj.OrBitClass`，并用真实 Infragistics 16.2 `UltraGrid` 控件跑了功能测试：
只读开关、日期日历、两网格四人下拉、工号→姓名联动、保存 JSON 与成功后锁回只读均通过。
