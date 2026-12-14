# 基板本地功能资产审计

核对日期为 2026-12-11。审计输入是当前工作区的基板功能目录、对象文件和共享过程源码。对象与过程索引标记的来源是 `jiban-mes-prod`，各资产拉取时间不同。本文的统计用于衡量本地覆盖率，正式库当次拉取结果应单独对账。

## 功能目录与覆盖率

本地功能目录有 1,549 条发布记录。复用功能页规则，排除明确标记为 `OrDroid` 的来源和 `PluginExcelUpLod.dll`，用命令、DLL、插件名、对象名和来源去重并合并应用，得到 **1,395 个命令**。该口径和基板截图一致。`application` 值为 `OrDroid` 与来源标记为 `OrDroid` 含义不同。前端目录可用于建立索引的分母，页面中的“移动事务对象”包含 `PluginMESMobile.dll` 功能。若以后纳入原生 OrDroid 发布，宜另保留发布渠道和清单口径。

| 功能页分类 | 功能数 | 有 `object.json` | 缺 `object.json` |
| --- | ---: | ---: | ---: |
| 标准元对象 | 504 | 501 | 3 |
| 查询元对象 | 216 | 213 | 3 |
| 静态事务对象 | 331 | 19 | 312 |
| 移动事务对象 | 301 | 15 | 286 |
| 工作流对象 | 5 | 5 | 0 |
| 其余插件类型 | 38 | 1 | 37 |
| 合计 | **1,395** | **754** | **641** |

本地共 755 个对象包，额外的 `OPLUG` 是被目录排除的插件管理功能。`BBP`、`BMPL`、`CIBPH` 有目录但缺对象文件。目录中还存在 DLL、EXE、报表和链接类型，能核验的资产随发布类型而变。目录和页面规则见 [基板功能目录](../../web/src/function-data/jiban.js) 与 [功能列表](../../web/src/components/FunctionLibrary.vue#L49)。

755 个包合计有 1,648 个对象节点。673 个包带顶级 `missing: true`，同时都有对象节点。文件在补齐详情时会去掉该标记，故索引需按实际片段和时间记录状态。现有样式覆盖 79 个包、162 个对象节点，值列表覆盖 65 个包、147 个节点，表定义覆盖 28 个包、82 个节点。一个功能的多个对象节点可以对应不同表和事件。对象装配及保存行为见 [元对象装配](../../server/app.py#L1350) 与 [功能包保存](../../server/app.py#L1430)。

## 提取字段和关联

| 资产 | 建议提取 | 证据和状态 |
| --- | --- | --- |
| 插件发布 | `plant`、数据库来源、命令、大写或原始拼写、发布渠道、DLL、插件名称、应用列表、对象目录名 | 有正式插件 ID 时保留。显示名称、命令和插件 ID 用于不同检索场景。 |
| 对象树 | `objects[].id/name/text/parentId/sequence/depth`、`table.name/columns`、分项 `pulled` | 保留命令到对象的多对多关系。旧静态对象可以用名称作临时 ID，按命令限定其范围。 |
| 数据对象过程 | `objects[].procedures[]` 的 `role` 和 `name` | 常见角色为 `MainView`、`TreeView`、`SaveData`、`DeleteView`。旧 `ISQU` 包只有过程名字符串 `MaterialAssIssueQuerydoMethod`，角色可留空。 |
| 布局或事务事件 | `objects[].style.main.groups[].methods[]` 的名称、事件、`sql`、`config.SQLDoTxn`、`missing`，以及相关控制项 | 方法 `sql` 是过程名。兼顾 `objects[].style.tree.name`。保存 JSON Pointer，保留相同过程在不同对象和事件上的各自绑定。 |
| 值列表 | `objects[].valueLists[].name` 与 `missing`，字段 `valueListName`、`valueListFilter`、事务原始参数行 `ValueList` | 保留要求、只读和隐藏等配置。`[viewlist_Answer]` 等原值可加去方括号的候选键，匹配结果需要另行确认。 |
| 静态和移动事务原始配置 | `txn.objects[]`、`mobile.objects[]` 的 `objectId/objectName/sections`，包括 `object`、`parameters`、`methods`、`specifications` | 静态 `DMBC` 使用旧 `txn.sections`。以对象 ID 或同命令内可唯一识别的对象名，与派生出的 `objects[]` 对齐。 |
| 客户端脚本 | 静态事务 `sections.object.rows[].ObjectScript`、`IsRunObjectScript`、`ScriptImportDll`，以及脚本行和事件函数名 | 现有 18 个非空脚本字段。保留事件名、启用状态和脚本内 SQL 字面量证据。动态拼接、外部 DLL 和外部接口可以另设未解析状态。 |
| 存储过程及下游对象 | SQL 文件、索引 `source/pulledAt/dbModifiedAt/sha256/liveSha256/version/versionAt/versionSha256/missingInDb`、调用及读写语句的行段 | 保留当前文件重算的哈希。对过程及被引用对象记录 schema、库名、服务器限定名和解析状态。动态 SQL、同义词、跨库和调用链可另行核验。 |

过程关系宜保存具体证据和来源类别，如配置绑定、客户端脚本文本、SQL 正文、目录声明、字段同名线索。对于从 SQL 正文抽取的表访问，记录 `SELECT`、`INSERT`、`UPDATE`、`DELETE`、`MERGE` 等实际语句，区分临时表、表变量、CTE、系统表和持久表。表名或过程名被多个插件引用时，保留每条边的命令、对象 ID、事件、来源文件、定位和读取状态。

## 本地过程缺口与抽样链路

- 过程索引和 508 个 `.sql` 文件一一对应。共有 4,523 条对象数据过程配置，478 条能按名称命中本地索引，4,045 条引用的名称在本地索引中缺失。以上统计针对对象形态的配置项，`ISQU` 的旧字符串另计。对象配置指向过程名时，缺少本地文件与正式库查无定义需分别记录。对应提取逻辑见 [过程引用与索引](../../server/procedure_store.py#L128)。
- 存储过程 `usedBy` 根据对象数据过程、值列表和布局方法生成。有 6 条过程无 `usedBy`，该字段适合反查已登记的直接绑定。传递调用、脚本中的明文调用及动态调用需要额外查证。现有程序的过程读取只查询 `dbo` 下的简单标识符，更完整的拉取应单列其他 schema、跨库和定义不可见的状态。相关实现见 [索引引用规则](../../server/procedure_store.py#L128) 与 [数据库定义读取](../../server/app.py#L2111)。
- 用本项目的换行归一化规则重新计算哈希后，`ToolingPrepCheckDoMethod`、`ToolingPlanImportDoMethod`、`API_GetSolderData`、`API_UploadSolderData` 的本地文件与 `index.json` 的 `sha256` 值不同。`OrbitLocalProcedureSmoke` 仍有本地文件，但条目带 `missingInDb`。`upToDate` 记录过去的核验结果。见 [过程索引](../../library/jiban/_procedures/index.json) 与 [哈希规则](../../server/procedure_store.py#L47)。
- `ACLWB` 老化柜负载维保统计的 `procedures` 为空，两个查询方法的 `sql` 都指向 `Query_AgingCabinetLoadMaintStatsDoMethod`，能追到共享 SQL。见 [ACLWB 配置](../../library/jiban/ACLWB/object.json#L112) 与 [查询过程](../../library/jiban/_procedures/Query_AgingCabinetLoadMaintStatsDoMethod.sql)。
- `AGUA` 锡膏搅拌有工号事件的结构化 `Txn_ScanOperatorStirScanOperator` 过程引用。提交过程名 `Txn_AccessoryStirDoMethod` 出现在客户端 `ObjectScript` 的 `EXEC` 语句中，在当前共享过程目录中没有对应文件。见 [AGUA 事件配置](../../library/jiban/AGUA/object.json#L2419) 与 [提交脚本](../../library/jiban/AGUA/object.json#L2717)。
- `ASOS` 辅料出库的多个移动对象方法引用 `PDA_AccessoryOutStoragebyMo2`，应该以对象和事件为粒度登记。`DSSS` 炉后目检则有多个静态对象，共享过程索引用命令反查，无法据此定位具体工位动作。见 [ASOS 方法](../../library/jiban/ASOS/object.json#L1486) 与 [DSSS 对象](../../library/jiban/DSSS/object.json)。

[标准元对象关系](../../library/jiban/standard-metadata.json) 有 473 个对象、505 个命令，是带拉取日期的辅助材料。文件明确说明，其部分引用来自字段同名约定，数据库外键需要另查。[已有基板业务链](../../server/fixtures/jiban-function-chains.json) 提供 53 个功能的术语、业务链以及训练备注，适合作为人工审阅入口。索引可以引用这两份文件，同时以功能配置、SQL 和脚本作为判断具体执行行为的证据。
