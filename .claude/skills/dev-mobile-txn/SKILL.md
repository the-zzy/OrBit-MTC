---
name: dev-mobile-txn
description: >-
  开发 MES 移动事务对象（MobileObject / PluginMESMobile.dll，PDA/OrDroid）：
  新建对象、加字段、加网格、加按钮、挂 OrDroid 页面或 PC 端 [MOBILETXN:] 页签，写配套存储过程。
  用户说「移动事务」「PDA」「OrDroid」「MobileObject」「加 PDA 按钮」时用。
  只梳理已有 PDA 怎么用走 ops-mobile-txn-survey；PC 采集页走 dev-static-txn。
---

# 移动事务对象开发

> **调用契约（Agent）**：凡要**改**移动事务（新增/修改 `MobileObject`、`MobileObjectParameter`、`MobileObjectMethod`、挂载、配套过程），**必须先完整 Read 本文件**。禁止没对过同插件既有页面就手写 INSERT。

移动事务跑在 PDA 上。一个插件挂多个 `MobileObject`，按 `MobileObjectSequence` 排成多页。PC 上也能把同一对象挂成页签，走 `SysParameter` 的 `[MOBILETXN:组名]`，不走 `SysMenu`。

## 0. 四类对象，先对上再写

| 对象 | 开发 | 运维（已有怎么用） | 页面上是什么 |
|---|---|---|---|
| 移动事务对象 | 本技能 | `ops-mobile-txn-survey` | PDA 扫描/提交 |
| 静态事务对象 | `dev-static-txn` | `ops-static-txn-survey` | PC 采集/扫描 |
| 标准元对象 | `dev-standard-metadata` | `ops-metadata-survey` | 列表 + 详情 + 保存 |
| 查询元对象 | `dev-report-metadata` | `ops-query-metadata-survey` | 只读报表 |

查架构表走 `mes-meta-query`。过程红线走 `stored-procedure-rules`。交付目录走 `output-path-convention`。查库先读 `mes-db`，SELECT 前读 `sql-query-safety`。

## 1. 向静态事务借，哪里不要借

结构同一套：对象 + 参数 + 方法 + `SysText` + 用 `SysParameter` 把插件指到对象名。这些规则两边相同，细节以 `dev-static-txn` 为准，这里只点名：

- `DataType`：`C` 文本 / `D` 日期 / `B` 勾选 / `I` 整数。
- `ParameterSequence`、`MethodSequence` 是 `char(2)`。
- `TxnParameter` 按过程签名顺序，逗号分隔。
- `RefreshGridParameter` 是结果集刷进哪个网格参数。
- `LinkToValueListParameter`：方括号 `[方法名]` 是联动方法，裸串是联动字段。
- 值列表过程名写在 `ValueList`，`IsValueListUsage=1`。
- 网格 `IsGrid=1`。`ControlLine` 留空则网格不画；套料检查和静态事务的既有网格都用 `10`，抄同插件既有网格，不另发明。
- 中文在 `SysText`：`TextOwner=N'[Public Text]'`，`TextModule` 等于参数名、方法名或对象名，`Text2` 是界面文字。缺 `Text2` 按钮是空白。
- ⚠️ **另有一行按插件主键**：`TextModule = SysPlugIn.PluginId`（`SPI100000xxx`），`Text1` 英文 / `Text2` 简体 / `Text3` 繁体三列都要填。客户端插件管理页底部的「插件多语言翻译」区读的是这一行，缺了整片空白。口径来自 `dbo.SysPluginMainView` 源码，**不是 `PluginName`、不是 `PluginDescription`、不是对象名**（2026-12-04 连错三版才查清）。约定见 `dev-plugin` §3.1，验收查询见 `dev-static-txn` §9。
- 改完客户端要重新登入。

不要从静态事务搬过来的：

| 静态事务有 | 移动事务 |
|---|---|
| `ObjectScript` / `UIStyle` | 没有。逻辑在 `SQLDoTxn`。`SQLDoTxn` 为空多半是客户端内置（清屏、返回），按方法名写，不编业务 |
| 参数/方法「无默认值的列全部禁止 NULL」 | 不要原样套用。参数列以下面的 INSERT 清单为准。非网格的 `ControlLine` 在已交付脚本里可以是 NULL；**网格不行** |
| `PluginMESStaticTxn.dll` + `[MESTXN:对象名]` | `PluginMESMobile.dll` 和/或 `OrDroidPlugin`；绑定串是 `[MOBILETXN:对象名]` |
| 页面件不要在测试库试跑 | ID 仍按目标库各算各的。测试库生成的脚本不要拿到正式库执行 |

## 2. Step 1：先摸清挂在哪

没有 PDA 命令、对象名或界面名就问。0 行或多行都停。

PC 侧和 OrDroid 侧的找法在 `ops-mobile-txn-survey`「先找到插件」「再确定有哪些移动事务对象」。两处对象集合不一致时，以 OrDroid 的页面顺序为准，并在 README 里记下另一处。

改之前先读 `tasks/{MCP名}/flow/{PluginCommand}/survey.md`。没有、这次又要改行为，先按梳理技能补，再动配置。

先定这次动哪一种挂载，两种可以同时有，不要默认都建：

| 挂载 | 表 | 什么时候用 |
|---|---|---|
| PDA 页面 | `OrDroidPlugin` + `OrDroid_MobileObject` | 手持上打开。`MobileObjectSequence` 是页序 |
| PC 页签 | `SysParameter`，`ParameterName` 像 `[MOBILETXN:上料缺漏查询PDA]` | 同一对象出现在 PC 页签上 |

PC 页签**不是** `SysPlugIn` + `SysMenu`。套料检查曾经走错过这条，已删。`ParameterValue` = `MobileObjectName`，`ParameterValueEx` 是顺序，**按字符串排序**（`"8"` 和 `"10"` 不是数字序）。`ParameterDescription` 是页签文字。

新建 PDA 插件才插 `OrDroidPlugin`；PC 侧还要普通入口时另插 `SysPlugIn`（`PluginFileName='PluginMESMobile.dll'`）。两张插件表的列和取号在 `dev-plugin`。只往已有组加一页时，不新建插件。

插入 `OrDroid_MobileObject` 之前先 `COUNT` 该 `OrDroidPluginId` 已有条数。基板 SMT 上料组 `OD0100000005` 现场上限 24，满了就只走 PC 页签。其他组不要默认 24，先数再问。

## 3. Step 2：对象、方法、参数

幂等和取号照 `dev-report-metadata`：按名字查，查前变量置空，占位符按目标库生成。已登记的前缀：`MBO` 对象、`MBOM` 方法、`OMO` 挂载、`SPR` 参数、`STX` 文案。

对象列（套料检查已交付）：

`MobileObjectId` `MobileObjectName` `MobileObjectDesc` `IsActivity` `ColumnCount` `FieldWidth` `FieldSpace` `MsgCount` `AccessCode` `CreateDate`

已存在的对象也要 UPDATE 布局列，重跑才补得上。

方法列（同一次交付写过的）：

`MobileObjectMethodId` `MobileObjectId` `MobileObjectMethodName` `MethodSequence` `SQLDoTxn` `TxnParameter` `IsHidden` `IsPlaySound` `RefreshGridParameter` `AccessCode` `CreateDate`

`IsBeforeRunningConfirm`、`IsAutoRunWhenTabActive`、`PromptMessage`、`IsGetGPS` 那份 INSERT 没写。跟同对象既有方法对齐：既有是 `0` 就写 `0`，不要留 NULL。可见按钮 `IsHidden=0`，否则输完字段没有按钮可点。隐藏方法（扫完自动跑）`IsHidden=1`，由字段的 `[方法名]` 联动触发。

参数列（同一次交付写过的）：

`MobileObjectParameterId` `MobileObjectId` `MobileObjectParameterName` `DataType` `ParameterSequence` `IsValueListUsage` `ControlLine` `ValueList` `LinkToValueListParameter` `IsReadOnly` `IsHidden` `HiddenCondition` `IsPicture` `IsSplitLine` `IsGrid` `IsShowTime` `IsSaveValueToLocal` `IsMustInput` `AccessCode` `CreateDate` `DecimalPlace`

网格三条一起写：`IsGrid=1`、`IsHidden=0`、`ControlLine=10`。隐藏了就不画网格。

`MobileObjectParameterId` 不在 `gen_config.py` 的登记里。套料检查的参数行用 `NEWID` 截成 12 位（含一个连字符），那是当时的权宜。新脚本先看同表多数行的字母头，按那个前缀取号。

`TxnParameter` 只列**页面上真实存在**的参数。隐藏参数会留下一次扫描的值，工单或机台一换就串到别人的数据上。这类 ID 由过程按扫入的单号自己重算，不放隐藏字段。

文案同名只差大小写时，查询要 `COLLATE Latin1_General_BIN2`。库里另有一行大小写不同的 `TextModule` 时，不精确匹配会更新到别人的翻译，本列没有自己的行，表头仍是英文。

## 4. Step 3：过程

`SQLDoTxn` 指向的过程遵守 `stored-procedure-rules`。参数名和 `TxnParameter`、页面参数名三者一致。

静态事务那份 `@I_*` 接口在 `dev-static-txn/references/proc-interface.md`。移动事务过程头抄**同插件既有 PDA 过程**，不要用 PC 静态事务的 `@I_Sender` 约定硬套，除非参照过程自己就是那样写的。

## 5. 交付和验收

真实参照：`tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/MobileObject.insert.sql.tpl` 和同目录 `README.md` 第四节。

| 文件 | 内容 |
|---|---|
| `proc/{过程名}.sql` | 按钮和自动核对过程 |
| `config/MobileObject.insert.sql.tpl` | 对象、方法、参数、文案、两处挂载，幂等 |
| `config/generated/{环境}.MobileObject.insert.sql` | 按目标库生成 |
| `config/*.rollback.sql` | 只删本次新增的行 |
| `README.md` | 挂 PDA 还是 PC 页签、顺序号、权限码谁填 |

| 检查 | 判据 |
|---|---|
| 对象 | 按 `MobileObjectName` 只有一行 |
| 按钮 | 要看见的 `IsHidden=0`，自动跑的是隐藏方法加字段联动 |
| 网格 | `IsGrid=1` 且 `IsHidden=0` 且 `ControlLine=10` |
| 传参 | `TxnParameter` 里每个名字都是本页参数；没有用来串号的隐藏 ID |
| 挂载 | PDA 和 PC 页签跟用户确认的一致；组满了没有硬插 |
| 文案 | 对象、按钮、网格列都有自己的 `Text2` |
| 过程 | 换一张单再扫，结果对得上新单，不是上一张 |

## 6. 坑

1. PC 页签用 `SysPlugIn` + `SysMenu` 去挂。
2. `ParameterValueEx` 当数字排序。
3. 网格 `ControlLine` 留 NULL，或 `IsHidden=1`。
4. `TxnParameter` 写了页面上没有的隐藏 ID，下一次扫描串号。
5. 可见按钮 `IsHidden` 写成 1。
6. 把静态事务的 `ObjectScript` 写进 `MobileObject`（没有这列）。
7. 把测试库生成的 ID 脚本拿到正式库执行。
8. SMT 上料组已满 24 仍插入第 25 页。
9. `TextModule` 大小写不敏感命中别人的翻译行。
