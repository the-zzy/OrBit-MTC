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
  - 现场四点反馈后八次发布 `c5430fa32aec472f8a0eb81008bb6e72`（唯一「编辑」列点开 新增/修改/删除 菜单、人员联动加固、清空按钮图标），均 released

## 一、口径

| 项 | 内容 |
|---|---|
| 页面 | 一个页面两个网格：上方「周六值班排班」，下方「每月早班排班」 |
| 人员 | 固定四人：卓镇宇 1003439、熊思思 1003153、杨欣雨 1003076、饶友明 2061399 |
| 周六值班网格列 | 值班日期 / 工号 / 姓名 / 备注（一行 = 一个周六日期） |
| 早班网格列 | 早班日期 / 班次 / 工号 / 姓名 / 备注（一行 = 一个早班日期，班次默认「早班」） |
| 存储 | 两张物理表：`SaturdayDutySchedule`、`MonthlyEarlyShiftSchedule` |
| 编辑 | 单元格内直接选：日期列点开**日历**、工号/姓名列点开**下拉**（四人，两列联动），不手输。整张表始终可编辑。行尾唯一一列**「编辑」**，点开弹出 **新增 / 修改 / 删除** 三项菜单（这一版 Infragistics 的 `col.Editor` 只接受 `EmbeddableEditorBase`，没有容器型编辑器，单元格里嵌不进三个并排按钮）。按钮只显示文字，无图标 |
| 月份 | 页面左上角月份文本框，格式 `yyyy-MM`（如 2026-12），**默认当前月**；回车刷新两个网格 |
| 保存 | 「保存」按钮。按**当月全量覆盖**语义：网格里有的行写入，网格里没有的当月行作废（`IsCancel=1`，不物理删） |
| 推送 | 「推送」按钮，把当月两张表推企业微信群（周六值班一条、每月早班一条） |

## 二、文件

| 文件 | 内容 |
|---|---|
| `plan.md` | 需求口径与实施方案 |
| `SaturdayDutySchedule_MTable.sql` | 周六值班排班表 + `SysObject` 登记（前缀 `SDS1`） |
| `MonthlyEarlyShiftSchedule_MTable.sql` | 每月早班排班表 + `SysObject` 登记（前缀 `MES1`） |
| `proc/DutyEmployee_ViewList.sql` | 四人值列表 |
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
14. `ObjectScript.apply.sql`（先用 `scripts/object_script_tool.ps1` 重新生成）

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
