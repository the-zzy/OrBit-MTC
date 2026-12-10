---
name: dev-standard-metadata
description: >-
  开发 MES 标准元对象（Plugin Standard.dll）：新建或修改 SysPlugIn / SysMetadata /
  SysMetadataFieldGroup / SysMetadataField / SysMetadataMethod，配列表、详情、保存、删除过程，挂菜单。
  用户要「做标准元」「维护界面」「新建元对象」「加字段组」「改保存」「挂到某功能下」「父级对象」时用。
  只要显示、不要 SaveData/DeleteData、仍挂在已有功能下的，也是本技能，不要改走查询元。
  只梳理已有标准元怎么用走 ops-metadata-survey；报表走 dev-report-metadata。
---

# 标准元对象开发

> **调用契约（Agent）**：凡要**改**标准元（新增/修改 `SysPlugIn`、`SysMetadata`、字段组、`SysMetadataField`、`SysMetadataMethod`、配套过程），**必须先完整 Read 本文件**。新建物理表先读 `dev-create-table`。禁止没对过参照对象就手写 INSERT。

标准元是 PC 上的维护页：列表、点开一条、保存、删除。字段在 `SysMetadataField`，跟业务表列走。

## 0. 四类对象，先对上再写

| 对象 | 开发 | 运维（已有怎么用） | 页面上是什么 |
|---|---|---|---|
| 标准元对象 | 本技能 | `ops-metadata-survey` | 列表 + 详情 + 保存/删除 |
| 查询元对象 | `dev-report-metadata` | `ops-query-metadata-survey` | 只读报表 |
| 静态事务对象 | `dev-static-txn` | `ops-static-txn-survey` | PC 采集/扫描 |
| 移动事务对象 | `dev-mobile-txn` | `ops-mobile-txn-survey` | PDA |

查架构表走 `mes-meta-query`。过程红线走 `stored-procedure-rules`。交付目录走 `output-path-convention`：`tasks/{MCP名}/dev/{功能英文名}/`。

查库先读 `mes-db`。任何 SELECT 前读 `sql-query-safety`。

## 1. 向查询元借，不要借错取值

`SysPlugIn`、`SysMetadata`、`SysMetadataFieldGroup`、`SysMetadataMethod`、`SysText`、`SysMenu` 四类里标准元和查询元共用。下面这些**照 `dev-report-metadata` 做**，本技能不另写一套：

- ID 按目标库实时算，模板用 `{{MTD_ID}}` 这类占位，正式库和测试库各生成一份。
- 按**名字**判断存在，已有就复用。`SELECT TOP 1 @var = ...` 之前先 `SET @var = ''`。
- 批处理用临时表 + `WHILE`，不用游标。
- 插件命令 `char(5)`，不足补尾空格，全库唯一。
- 菜单只插 `MenuId` / `MenuGroupId` / `PlugInId` / `MenuSequence`。`AccessList` 是加密签名，脚本不写，权限交客户端。
- 插件、菜单、按钮方法的号可以照套料检查的 `config/gen_config.py`。元对象、字段组、元字段、`SysText` 不走这份登记，走下面的按钮和 `SysGetObjectPKId`。

取值不要抄查询元的默认：

| 列 | 查询元（`dev-report-metadata`） | 标准元 |
|---|---|---|
| `PluginFileName` | `Plugin Query.dll` | `Plugin Standard.dll` |
| 条件/字段表 | `SysMetadataQuery` | `SysMetadataField` |
| `ObjectId` | 新报表用 `SOB1000000TO`（`_MyQuery`） | 业务表在 `SysObject` 里的那一行 |
| `IsFullReadOnly` | `1` | `0` |
| 主过程 | 按钮 `SQLDoMethod`，网格列 = 结果集 | `TreeView` 列表、`MainView` 详情、`MainSave` 保存、`MainDelete` 删除 |
| 字段顺序 | `FieldSequence` | 工作台按 `MainView` 结果列排序，不按 `FieldSequence` |

`PluginFileName` 不是 `Plugin Standard.dll` 就停。那是查询元、静态事务或移动事务，转上表对应技能。

## 2. Step 1：先摸清现状

没有插件命令、元对象名或表名就问。查到 0 行或多行都停，不自己挑。`PluginCommand` 比较两边都 `RTRIM`。

```sql
SELECT RTRIM(a.PluginCommand) AS PluginCommand, a.PluginName, a.PluginFileName,
       RTRIM(a.MetadataId) AS MetadataId, b.MetadataName,
       RTRIM(b.ParentMetadataId) AS ParentMetadataId, RTRIM(b.ObjectId) AS ObjectId,
       b.TreeView, b.MainView, b.MainSave, b.MainDelete
FROM dbo.SysPlugIn AS a WITH (NOLOCK)
LEFT JOIN dbo.SysMetadata AS b WITH (NOLOCK) ON b.MetadataId = a.MetadataId
WHERE RTRIM(a.PluginCommand) = @PluginCommand;
```

只有元对象名时改查 `SysMetadata.MetadataName`。只有表名时用 `SysObject.ObjectName` 连 `SysMetadata.ObjectId`。

子页面可能没有自己的插件。`ParentMetadataId` 指回父元对象，插件挂在父上。打开方式是先开父插件，再进这一页。子页怎么对父级、怎么抄兄弟页，见下面一节。

改之前先读已有 `survey.md`（路径在 `ops-metadata-survey`）。没有旧稿、这次又要改行为，先按那份技能补梳理，再动配置。

### 子页：挂到已有功能下

用户说「挂到某某下面」「父级对象选某某」「不要 SaveData / DeleteData」时，仍做标准元子页。不要改走查询元，不要新建插件。

父级看 `ParentMetadataId`，不是 `ObjectId`。界面中文对 `SysText.Text2`（`TextOwner = N'[Public Text]'`，`TextModule` = 父元对象的 `MetadataName`），对上那一行的 `MetadataId` 再写。同一个插件里的其他页是兄弟，不是父级。KDYN 上「散件订单」是 `KDOrderInfo`，「散件工单」是它的子页 `KDMO`。

写之前先列出该父级下已有子页：`Sequence`、`ObjectId`、`MainSave`、`MainDelete`、字段组名。字段组名用 `{MetadataName} Default Group`。`Sequence` 插在已经显示出来的兄弟页之间。

只要显示、不要保存和删除：按钮仍会生成四个过程。生成后把 `MainSave`、`MainDelete` 置成空字符串。`TreeView` 和 `MainView` 换成自己的取数过程。列表用 `@I_ParentPKId` 收父行主键（散件订单就是 `KDOrderInfoId`）。`@I_PKId` 只收本子页当前选中的那一行。父主键为空就返回空结果，不要把全部父行都查出来。

新建元对象不要直接 `INSERT dbo.SysMetadata`。先有同名物理表和 `SysObject`，再调用表对象按钮过程 `dbo.SysObjectDoMethod`（按钮 **Auto Create Metaobject**，`@ObjectName` = 表名）。它用 `SysGetObjectPKId` 取元对象号和字段组号，字段组名是 `{表名} Default Group`。

元字段不要直接用 `gen_config` 编 `MDF` 号。元字段组上的按钮 **Auto Create MetaField** 也是 `SysObjectDoMethod`。这份过程按表列生成四个主过程，不往 `SysMetadataField` 插行。字段行另用 `SysGetObjectPKId`（`@ObjectName = N'SysMetadataField'`）按表列插入，空字符串列写成 `''`，不要留 NULL。

`ObjectId` 必须是这张同名表的 `SysObject`。不要借兄弟页的表。

执行之后当场查回来再告诉用户三件事：父级的界面中文名、字段组 id、字段名列表。查不到字段组或字段，就不能说已经挂上。客户端要关掉这个功能再打开，已经开着的窗口不会出现新页签。

## 3. Step 2：表和 SysObject

| 情况 | 做什么 |
|---|---|
| 要新的物理表 | 先完整读 `dev-create-table`，产出 `{表名}_MTable.sql`。业务表主键 `CHAR(12)`，由 `SysObject` 前缀取号 |
| 表已在，`SysObject` 没有这张表 | 登记走 `dev-create-table` 的 `SysObjectSaveData` / `dev-utils-toolkit` 的 `GeneratePKHeader`。前缀 4 位，先查重 |
| `SysObject` 已有这张表 | 沿用现有 `ObjectId` 和 `ObjectPKHeader`，不再插一行 |
| 只改页面或过程 | 不读 `dev-create-table`，不动物理表 |

`ObjectId` 填这张业务表的 `SysObject`。不要填查询元的 `SOB1000000TO`。

## 4. Step 3：页面件

新建：同名物理表和 `SysObject` 先在，再 `EXEC dbo.SysObjectDoMethod`（表对象按钮 **Auto Create Metaobject**，`@ObjectName` = 表名）。它写入元对象和 `{表名} Default Group`，并在四个主过程还不存在时按表列生成它们。已有的 `TreeView` / `MainView` 不会被覆盖。

字段行它不写。按表列、用 `SysGetObjectPKId`（`@ObjectName = N'SysMetadataField'`）插入到这个默认组。不要用 `gen_config` 编 `MDF` 号。

改已有元对象：按名字找到行再更新，不另插一条同名元对象。插件行和菜单行按 `dev-plugin` 写：`PluginFileName='Plugin Standard.dll'`，`MetadataId` 指回本元对象。

`SysMetadata` / `SysMetadataFieldGroup` 的**列名**抄查询元交付模板 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/ReportMetadata.insert.sql.tpl` 里已经插入过的那些列。取值用上一节的标准元列，不抄 `IsFullReadOnly=1` 和空的 `MainSave`。`SysPlugIn` 的列在 `dev-plugin`。

`SysMetadataField` 没有现成的全列插入模板。先取参照标准元同一字段组里的一条既有字段，INSERT 列和它对齐。工作台在读、不能空的列：

`FieldName` `ControlLine` `IsHidden` `IsReadOnly` `IsMustInput` `IsValueListUsage` `ValueList` `ValueListFilterField`

`FieldName` 对业务列，也要对 `MainView` 结果列。字段号只用 `SysGetObjectPKId`，不要用 `NEWID` 截断。

兄弟页上是空字符串或 `0` 的列也要写入。数据库允许 NULL，客户端仍会当成没填。元对象至少对齐 `IsRunObjectScript`、`ScriptImportDll`。元字段至少对齐 `AccessCode`、`RegularExpression`、`MustIncludedChar`。插完按兄弟页把「我们是 NULL、对方不是」的列查出来。

按钮在 `SysMetadataMethod`。`SQLDoMethod` 是点下去跑的过程。弹窗列 `DialogParameter` / `UDialogParameter` 只在 `mes-meta-query` 里有列名：抄同组既有按钮的值。同组没有弹窗按钮就停下来问，不发明弹窗结构。

中文名：`SysText`，`TextOwner = N'[Public Text]'`，`TextModule` 用字段名或方法名，`Text2` 是界面文字。已有翻译走 UPDATE，不覆盖别的语言列。同名只差大小写时，按 `dev-mobile-txn` 的写法用 `COLLATE Latin1_General_BIN2` 精确匹配。

⚠️ **新建插件时另有一行按插件主键**：`TextModule = SysPlugIn.PluginId`（`SPI100000xxx`，不是 `PluginName`、不是 `PluginDescription`、不是元对象名），`Text1` 英文 / `Text2` 简体 / `Text3` 繁体三列都要填。客户端插件管理页底部的「插件多语言翻译」区读的就是这一行，缺了整片空白。口径来自 `dbo.SysPluginMainView` 源码（`LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule`）—— 2026-12-04 连错三版才查清，**拿不准就 `procedure_pull` 把 MainView 拉到 var/procs/{MCP名}/ 再读文件，别靠反查老插件猜**。约定见 `dev-plugin` §3.1，验收查询见 `dev-static-txn` §9。

## 5. Step 4：四个主过程

`TreeView`、`MainView`、`MainSave`、`MainDelete` 的过程头抄**同一个标准元**的现有过程，不拿查询元那 12 个 `@I_*` 去套 `MainSave`。

按钮若是查询式（只出结果集、不保存），过程头再读 `dev-report-metadata` 的接口参数。

通用红线在 `stored-procedure-rules`：禁显式事务、TRY/CATCH、返回 `0` / `-1`、消息带 `ServerMessage:`。

空的主过程不要在流程图和 INSERT 里写一个空名字占位。

## 6. 交付和验收

| 文件 | 内容 |
|---|---|
| `proc/{过程名}.sql` | 列表、详情、保存、删除、按钮过程 |
| `config/{元对象}.insert.sql.tpl` | 只在改已有元对象、补按钮方法时用。新建元对象不靠这份插入 |
| `config/gen_config.py` | 只给插件、菜单、按钮方法取号。不给元对象、字段、`SysText` 取号 |
| `{功能}_page.rollback.sql` | 只删本次新增的行 |
| `README.md` | 口径、菜单组、客户端要手工做的权限 |

部署用 `scripts/proc_sql.ps1`：先 `validate_sql_parse.ps1`，再 `-DryRun`，再正式 `put`。页面件 ID 不能把测试库生成的文件拿到正式库执行。

| 检查 | 判据 |
|---|---|
| 插件 | 新建入口时 `PluginFileName` 是 `Plugin Standard.dll`，`MetadataId` 指对本元对象。子页不新建插件，插件仍指父元对象 |
| 对象 | `ObjectId` 是业务表的 `SysObject`，`IsFullReadOnly` 为 0。子页的 `ParentMetadataId` 对得上用户说的那个界面中文名 |
| 字段 | 字段组和字段都查得到；字段在 `SysMetadataField`，不在 `SysMetadataQuery`；`FieldName` 对得上 `MainView` |
| 过程 | 四个主过程名字和元对象列一致；保存/删除的拒绝条件能复现 |
| 文案 | 新字段、新按钮各有 `Text2` |
| 菜单 | 组名和顺序跟用户确认过；没写 `AccessList` |

## 7. 坑

1. 把查询元的 `IsFullReadOnly=1`、`SOB1000000TO`、`SysMetadataQuery` 抄进标准元，界面会变成只读报表。
2. 字段 ID 用 `NEWID` 截断，或用 `gen_config` 抢在序列前面。号只从 `SysGetObjectPKId` 拿。
3. `SELECT TOP 1` 不先把变量置空，改到上一轮的行。
4. 子页面另建一套插件。插件在父上，子页面只设 `ParentMetadataId`。
5. 主过程签名抄了查询元的 DoMethod。
6. 弹窗没有同类按钮仍自己填 `DialogParameter`。
7. 用户说不要 SaveData，就改走查询元。挂在已有功能下的只读页仍是标准元子页。
8. 把兄弟页当成父级。散件工单不是散件订单。
9. 直接 `INSERT` 元对象或元字段，不走 `SysObjectDoMethod` / `SysGetObjectPKId`。页签不会出现。
10. 子页列表在 `@I_ParentPKId` 为空时把全部父行查出来。
11. 数据库允许 NULL 的列留空。兄弟页写的是 `''` 或 `0`。
12. 用 `gen_config` 直接插入 `SysText`、元对象、元字段。这些号超前于 `SysGetObjectPKId` 的序列，按钮再取号会主键冲突。号只从 `SysGetObjectPKId` 拿。
