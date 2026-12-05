# 静态事务页 `ToolingPrepCheck` —— 已部署到基板正式库（2026-12-04）

## 客户端调试记录（2026-12-04）

| 轮次 | 现象 | 处理 | 状态 |
|---|---|---|---|
| 1 | `命名空间 "Microsoft" 中不存在 "Office"` | `ScriptImportDll` 补 `Microsoft.Office.Interop.Excel.dll` | 已修 |
| 2 | 编译错误 `CS0136`（`ds` 变量遮蔽） | 改名 `dateText` / `dsPlan` / `dsImport` / `dsCheck` | 已修 |
| 3 | **导入卡死** | Excel 逐格读（6.3 万次 COM 调用）→ 整块/分块读；XML 315KB 从页面参数移到客户端静态字段 | 已修 |
| 4 | 解析了全部 36 天 | 按页面「计划日期」过滤，只解析那一天；XML 315KB → 几 KB | 已修 |
| 5 | `未能找到元数据文件 OrBitScript.dll / NETRONIC.XGantt.dll / Microsoft.Office.Interop.Excel.dll` | 改用 `System.Data.OleDb` 读 Excel（不依赖 Office 程序集），`ScriptImportDll` 置空 | 部分修（Interop 不再报，剩 2 个） |
| 6 | 仍报 `OrBitScript.dll` / `NETRONIC.XGantt.dll` | 按总装 SNBQ 对齐：脚本首行改 `using System;`（注释挪进 namespace）、`ScriptImportDll` 填回 Interop | 仍报 3 个 |
| 7 | — | 发现客户端**真实运行路径**是 `C:\OrBit Systems MOM\OrBit-Browser+\`（此前编译用的是 `Program Files (x86)\...\OrBit-Browser Pro` 副本）；用真实目录编译 **exit 0**；三个 dll 在真实目录里都在；`ScriptImportDll` 改填**绝对路径** | 待客户端复验 |

**已排除**：脚本自身编译错误、客户端缺 dll、脚本引入 NETRONIC（库里无任何对象引用它）。
**下一步**：客户端重新登入复验；若仍失败，用现成带脚本功能（如 `Import SMTTool`）做对照，判定是否客户端环境问题。
**备选**：改为服务端 `OPENROWSET` 读共享目录的 Excel，彻底不依赖客户端脚本编译。

| 8 | 「空字符」× 14（行 439/440/538/539/645/651/652） | 客户端编译前会把脚本里的**单引号转义**（`'` → `''`），字符字面量 `'0'` 变成 `''0''` → 编译器报「空字符」。全部改成字符串形式：`PadLeft(2, (char)48)`、`s.IndexOf(" ")` + `Substring`（`.NET Framework` 无 `PadLeft(int,string)` 重载；声明语句不能放在 `if` 单语句位置）。全文扫描 `grep -o "'[^']'"` = 0 | 已修，编译 exit 0 |
| 9 | 核对表结构不符用户口径 | 主网格改**一天一行**（日期/品号线体组合数/工装类型数/需求/缺口/是否满足/备注）；点主网格某天行 → `RowSelected` 再调过程带该日期 → 副网格出当天「日期+品号+线体+工装类型」明细 | 已上线 |
| 10 | 出现 `1908-11-11` 脏日期 | **OleDb 读 xlsx 会省略空列**（正表 T 列为空）→ 按固定列号取整体错位，把某行数字 3240 当成日期序列号。改成：表头**按文字**定位（含「品号/线别/工单号」的行）+ 取值**按列名**（`F5`/`F6`…）+ 日期列**按「星期X」行**定位 + 只认 2000~2100 年 | 已修，清理脏数据 5 条 |

| 11 | 「读 Excel 失败：从索引 **133** 处开始，初始化字符串的格式不符合规范」 | `System.Data.OleDb` 的连接串按 **ANSI** 解析，`Data Source=` 后直接跟路径时，路径含**中文**就崩（`DIP-2车间生产计划表….xlsx`）。改法：① 读之前先 `File.Copy` 到纯 ASCII 临时目录（`%TEMP%\orbit_xls_<guid>.xlsx`），读完删掉 ② 路径加引号 | 已修 |
| 12 | 「读 Excel 失败：从索引 **33** 处开始」（临时文件已生效，路径变短，索引前移） | **客户端会把脚本里的单引号转义**（与第 8 轮「空字符」同一机制），连接串模板里的 `Data Source='{0}'`、`Extended Properties='...'` 被转义成 `''` 双写 → 值里套引号 → 解析失败。改法：连接串**全部用双引号**（双引号不被转义，且 OLE DB 本就推荐双引号写 Extended Properties） | 已修（待客户端复验） |

| 12 | 「读 Excel 失败：从索引 **33** 处开始」（临时文件已生效，路径变短，索引前移） | 与第 8 轮同源：**部署脚本把源码里的单引号双写**进库 → `Data Source=''{0}''` → 连接串值里套引号 → 解析失败 | 见第 13 轮 |
| 13 | **总根因**：第 8/12 轮所有「空字符」「初始化字符串格式不符合规范」都是同一件事 —— 部署脚本 `src.replace("'", "''")` 把 C# 源码里的单引号**双写**进库，客户端读到 `PadLeft(2, ''0'')` → `''` 空字符字面量 → CS1011；`Data Source=''{0}''` → 连接串值套引号 → 解析失败。**客户端本身不转义单引号**，是我自己的部署脚本转的 | 部署改为**参数化原样写入**（去掉 replace）；`tools/apply_object_script.py` 已改。写库后读回与本地逐字节比对（长度 21082，一致） | 已修（待客户端复验） |
| 14 | 核对按钮改为**方法行直接绑定服务端过程**（少依赖客户端脚本） | 过程改成 MES 标准 **14 个固定接口参数**（`@I_Sender`=被点的方法名）+ 业务参 `@PlanDate`；新增方法「按天汇总」（不传参→主网格 36 行 7 列）、「当天明细」（传页面参数 `ToolingPlanDate`→副网格 73 行 10 列）；废弃的 `CheckOnly` 方法行已删；客户端脚本从 26K 缩到 21K，只留「选文件 + 导入」 | 已上线 |
| 15 | 「按天汇总」返回 0 行且列是明细列 | `TRY_CONVERT(DATE, N'')` 返回 **1900-01-01 而不是 NULL**（实测），空日期因此走进明细分支。改法：显式判空 `IF LTRIM(ISNULL(@PlanDate,N'')) <> N''`，非空但转换失败则报「计划日期格式不对」 | 已修 |

## 部署结果（已逐项验证）

| 项 | 结果 |
|---|---|
| 事务对象 | `MTO1000001BB` / `ToolingPrepCheck` / type `50` / ColumnCount 4 / FieldWidth 200 / FieldSpace 20 |
| 参数行 6 个 | `ToolingFileUrl`(C,00) `ToolingPlanDate`(D,01) `ToolingLineCount`(C,02) `XmlData`(C,03,隐藏) `ToolingPrepGrid`(网格,04,ControlLine=13) `ToolingDiffGrid`(网格,05,ControlLine=13) —— 样式坐标已落 |
| 方法行 3 个 | `ToolingSelectFile`(01) `ImportPlan`(02) `CheckOnly`(03)，`SQLDoTxn` 全空（逻辑在客户端脚本） |
| 插件行 | `TPCK` / PluginParameter=`[MESTXN:ToolingPrepCheck][N]` / `PluginMESStaticTxn.dll` / IsActivity=1 |
| SysText | 16 条新文案全部带中文；**既有翻译一字未改**（`PlanDate`=计划出货日期、`ModelName`=数据库机型、`NeedQty`=需求数量、`ProductId`=物料编码、`ToolTypeId`=治具类型ID、`workcenterName`=线体 全部沿用） |
| ObjectScript | 16006 字符已写进 `MESTxnObject.ObjectScript` |

**下一步（现场）**：客户端**重新登入**才能看到页面并编译脚本；菜单挂载与权限要业务侧在客户端手工分配。

> 库：基板 MES 正式 `jiban-mes-prod`
> 交付目录：`tasks/jiban-mes-prod/dev/tooling-auto-replenish/`

## 一、交付物清单

| 文件 | 内容 | 状态 |
|---|---|---|
| `ToolingPrepCheck_page.sql` | 插件 + 对象体 + 6 个参数行 + 3 个方法行 + SysText 文案（幂等可重跑，含自检查询） | ✅ 写完，**部署未完成**（见第三节） |
| `ToolingPrepCheck_page.rollback.sql` | 反向 DELETE，只删本功能新增行 | ✅ 写完 |
| `ObjectScript.cs` | 客户端 C# 脚本（选 Excel → 读正表 → 生成 XML → 导入 → 核对 → 拆两个网格） | ✅ 写完，**未写进库** |
| `tools/apply_object_script.py` | 把 .cs 转成 UPDATE 语句（单引号转义）→ 落 `var/` 供 `proc_sql.ps1` 提交 | ✅ 写好，跑过（生成 `var/toolingprepcheck_objectscript.sql`，15978 字符） |

## 二、页面设计（已定稿）

**对象**：`ToolingPrepCheck` / 中文「工装准备情况核对」/ 插件命令 **`TPCK`**（全库未占用）/ `PluginMESStaticTxn.dll`
**绑定链**：`SysPlugIn.PluginParameter='[MESTXN:ToolingPrepCheck][N]'` ↔ `SysParameter.ParameterName` 同串 ↔ `MESTxnObject.MESTxnObjectName`

### 参数行（`MESTxnObjectParameter`，写全 33 列）

| 参数名 | 类型 | IsGrid | 说明 |
|---|---|---|---|
| `ToolingFileUrl` | C | 0 | Excel 路径（只读） |
| `ToolingPlanDate` | D | 0 | 计划日期 |
| `ToolingLineCount` | C | 0 | 解析行数（只读） |
| `XmlData` | C | 0 | 隐藏中转，Excel 解析出的 XML |
| `ToolingPrepGrid` | C | **1** | 主网格：按工具类型汇总（`ControlLine=13`） |
| `ToolingDiffGrid` | C | **1** | 副网格：品号级明细 + 未挂组合标记（`ControlLine=13`） |

### 方法行（`MESTxnObjectMethod`，写全 27 列）

`ToolingSelectFile`（选 Excel）、`ImportPlan`（导入并核对）、`CheckOnly`（仅核对）。三者 `SQLDoTxn` 留空 —— 逻辑在客户端脚本，方法只是把手（照 `Import SMTTool` 的既有做法）。

## 三、部署踩到的坑（三个同类根因）

**根因：`SysGetObjectPKId` 的取号序列落后于实际数据**，生成的主键会撞上库里已有行。

| 撞号 | 撞上谁 |
|---|---|
| `STX10000D9O9` / `STX10000D9OI` | 需求8（SMT 套料门禁）刚建的文案行 |
| `SPI10000034M` | `SysPlugIn` 已有行 |

处置：
1. **SysText 不用 `SysTextSaveModuleValue`**（它内部取号会撞）→ 改成直接 `INSERT`，主键用 `SUBSTRING(CONVERT(char(36), NEWID()), 1, 12)`（与表默认值一致）。
2. **既有文案不覆盖**：`PlanDate`（计划出货日期）、`ModelName`（数据库机型）、`NeedQty`（需求数量）、`ProductId`（物料编码）、`ToolTypeId`（治具类型ID）、`workcenterName`（线体）都已被别的功能占用 → 页面参数名加 `Tooling` 前缀避让（`ToolingPlanDate` 等）；网格列名沿用既有翻译，缺的（`RowType`/`ToolTypeName`/`PlanModelCnt`/`AvailableQty`/`ShortageQty`/`IsSatisfied`/`IssueDesc`）新增。已有文案只补空缺，绝不覆盖别人的翻译。
3. **所有取号点加撞号保护**：取号后 `WHILE EXISTS(同号) SET @id = NEWID 派生`。

另外两处纯语法错（已修）：方法行的 `UIStyle` 位置（应在第 22 列，不在末尾）；参数行 `IsShowTime` 那行多写了一个 0（34 值 vs 33 列）。这两个是 VALUES 与列清单不匹配，已用解析器逐块复核通过。

## 四、未完成 / 待确认

1. **页面件还没部署成功** —— `ToolingPrepCheck_page.sql` 需重跑一次（取号保护已加进文件，但最后一次提交因 shell 崩溃未确认结果）。
2. **`ObjectScript.cs` 还没写进库** —— 跑 `tools/apply_object_script.py` 生成 SQL 后 `proc_sql.ps1 put`。
3. **客户端要重新登入**才能看到页面和编译脚本（服务端无编译校验）。
4. **菜单挂载与权限**要业务侧在客户端手工分配（`SysMenu.AccessList` 是加密签名，脚本造不出来）。
5. **对象脚本未经客户端编译验证** —— 现场 API 名与 `OrBitScript.OrBitAPI` 不一致时要按 README 里的核对点改。
6. **Excel 正表的表头假设**：第 3 行 Z 列起是日期、第 6 行起是数据、`E/F/G/J` 分别是品号/线别/工单号/机型 —— 与 `tools/simulate_import.py` 一致（那个脚本已跑通 1578 行导入）。
