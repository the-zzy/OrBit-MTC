# 基板插件发布渠道与源码定位

目标环境为 `jiban-mes-prod`（OrBitXIZC）。本文以基板功能快照和仓库实现为依据。本地索引统计适用于所读版本，正式库统计应以正式只读快照为准。

2026-12-11 正式快照取得 1,401 条 PC 插件记录，包含工作台管理命令 `OPLUG`。功能目录收录其余 1,400 条。工作台页面还过滤使用 `PluginExcelUpLod.dll` 的 `CUSU`，因此页面口径为 1,399 条。独立 OrDroid 发布 101 条，通过 231 条关联行指向移动事务对象。两渠道有 100 个重名命令，`SMTK` 仅见于 OrDroid。 [正式 PC 发布](snapshot/tables/SysPlugIn.jsonl) · [OrDroid 发布](snapshot/tables/OrDroidPlugin.jsonl) · [OrDroid 对象映射](snapshot/tables/OrDroid_MobileObject.jsonl)

## 发布记录如何关联实现

| 发布入口或文件 | 配置入口 | 实现定位 |
| --- | --- | --- |
| PC · `Plugin Standard.dll`、`Plugin Query.dll` | `SysPlugIn.MetadataId` → `SysMetadata` 根对象及子对象 | 查命令目录的 `object.json`，沿 MainView、TreeView、SaveData、DeleteView 等过程引用去 `library/jiban/_procedures/`。查询元对象还应查看查询字段、值列表和导出配置。 |
| PC · `PluginMESStaticTxn.dll` | `SysPlugIn.PluginParameter`，用完整参数匹配 `SysParameter.ParameterName` 取得按顺序配置的对象名，必要时从 `[MESTXN:…]` 读直接对象名 | 查 `MESTxnObject`、`MESTxnObjectParameter`、`MESTxnObjectMethod`、`MESTxnObjectSpecification`。对象脚本和方法、值列表所调用的 SQL 都可能含业务逻辑。工作台当前实现先解析静态事务标签，缺标签可能提前失败，即使存在参数映射。 |
| PC · `PluginMESMobile.dll` | 同样按完整参数查 `SysParameter`，无映射时从 `[MOBILETXN:…]` 取对象名 | 查 `MobileObject` 及其参数、方法、规程表，再核对脚本和过程引用。PC 上的移动事务宿主可以独立发布；仅凭 DLL 或功能名称里的 PDA 字样无法判定存在 OrDroid 发布。 |
| PC · 工作流及其他发布 | `SysPlugIn` 的文件名、参数、元对象及菜单关联 | `Plugin Workflow.dll` 在服务端被识别为工作流对象。其他入口按实际元对象或参数继续追踪，同时记录自定义 DLL、EXE、报表模板和 `EXIT` 等特殊入口。 |
| OrDroid · 独立发布 | `OrDroidPlugin` → `OrDroid_MobileObject` → `MobileObject`，同一发布可挂多个对象 | 以 `OrDroidPluginId` 查有序映射，逐一记录 `MobileObjectId`、参数、方法、规程及服务器逻辑；发布文件或终端运行时的实现需向发行物追踪。 |

菜单应用来自 `SysMenu → SysMenuGroup → SysUserGroup → SysApplication`，一笔 PC 发布可以出现在多个应用，也可以没有菜单。渠道以来源表为准，清单至少保留渠道、发布 ID、命令、文件名和菜单上下文。命令相同的 PC 和 OrDroid 发布分别登记，再按对象 ID 标明是否共用逻辑。`OPLUG` 是 PC 侧的 OrDroid 配置管理功能，其 `object.json` 描述发布、插件规程和移动对象配置等管理界面。实际的移动发布要查 `OrDroidPlugin` 数据。［[拉取脚本](../../scripts/pull_jiban_functions.ps1#L45)｜[PLUG](../../library/jiban/PLUG/object.json)｜[OPLUG](../../library/jiban/OPLUG/object.json)］

## 清单覆盖与正式快照

仓库自带 [基板前端数据](../../web/src/function-data/jiban.js) 有 1,549 条 PC 应用/命令记录，涉及 1,396 个不同命令，当前文件没有 `s = "OrDroid"` 的记录。按文件名分组，标准元对象 585 条、静态事务 343 条、PC 移动事务 330 条、查询元对象 236 条、工作流 5 条。这些是前端清单行数，同一插件可重复出现。拉取脚本会把两表记录都导出并在 OrDroid 行设置来源标记，服务端常规功能索引则排除该来源。因此正式渠道覆盖和命令交集应直接用快照的两张发布表统计，独立检查各自重复命令和未解析的对象映射。［[导出规则](../../scripts/pull_jiban_functions.ps1#L103)｜[服务端过滤](../../server/app.py#L941)］

工作台详情支持显式 `channel=OrDroid`，默认优先找 PC，无 PC 命中才回查 OrDroid。详情保存在按工厂和命令定位的目录中，渠道作为配置字段存储；同名双渠道应分别保存只读证据，以免后一次拉取覆盖同一份 `object.json`。`query_meta.ps1 -Action plugin` 只查 PC；`-Action mobile` 会返回两种发布并合并对象结果，做知识库关联时仍需分别核对各渠道的映射。［[服务端查找](../../server/app.py#L1250)｜[移动对象映射](../../server/app.py#L2487)｜[元数据查询脚本](../../scripts/query_meta.ps1#L304)］

## 查脚本或外部制品

1. 按命令先看 `library/jiban/<命令>/object.json` 的环境、渠道、对象 ID、拉取状态和方法配置。事务脚本看顶层 `txn.objects[].sections.object.rows[].ObjectScript` 或 `mobile.objects[].sections.object.rows[].ObjectScript`。例如 `AGUA` 的 `AccessoryStir` 在对象快照里有 `IsRunObjectScript` 和 C# 正文。对象摘要的 `procedures: []` 仍须继续查方法 `sql`、值列表以及脚本中实际调用的过程；以统一过程目录的定义核对。只有 `ScriptLength` 时仍需从对应的正式只读对象记录确认文本。仓库的 `object_script_tool.ps1 -Action check` 是本地编译工具，任务目录里留存的 C# 只用于追溯。［[AGUA 脚本快照](../../library/jiban/AGUA/object.json#L2711)｜[事务拉取](../../server/app.py#L2424)｜[编译工具](../../scripts/object_script_tool.ps1)］
2. 外部制品先按发布记录的精确文件名和参数定位。例如本地 PC 清单列有 `ESC2 → DCFGWeightCollect.dll`、`M1 → MyExePlugin.exe`、`PEVLG → EventsLog.rpt`、`MRZA → Chart_Styles.mrt`。对 DLL/EXE，从已安装客户端、对应版本发行包或维护方取得制品、依赖和配置，再以版本或哈希追溯构建工程。对 RPT/MRT，从同版本报表部署取得模板，在对应报表设计器中查数据源、参数、查询或过程、子报表和脚本。若发布同时配置了 `MetadataId` 或对象映射，沿该关系查数据库逻辑。［[本地发布清单](../../web/src/function-data/jiban.js)］
3. OrDroid 从终端对应版本的发布记录和安装包追踪客户端实现，同时从映射对象追踪数据库侧实现。本次仓库检索找到工作台的查询和渲染代码、事务快照及少量历史脚本，未找到上述外部样例的对应制品或原始构建工程，也未找到 OrDroid 客户端构建工程。只读数据库快照证实的是它实际导出的发布、映射、脚本和 SQL，外部客户端实现需由相应的发行物或源码补齐。
