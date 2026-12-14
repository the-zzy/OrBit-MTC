# 基板 MES 知识库

本知识库基于 2026-12-11 10:25:54–10:27:17（上海时间）对 `jiban-mes-prod`（数据库 `OrBitXIZC`）执行的只读采集。采集按批次读取已提交数据，各部分的时间点可能略有差异。 [采集清单与文件校验值](snapshot/manifest.json)

## 快速排查

- [工作台功能查找手册](function-lookup.md)介绍「功能」与「逻辑」的搜索范围、过程清单和证据口径。

- [续查摘要](CONTINUE.md)保留统计口径、已知缺口和常用检索入口，可从这里接续基板任务。
- [基板 MES 排查手册](troubleshooting.md)从症状给出首查命令、关键业务键和核对顺序。
- [全功能排查索引](triage/README.md)按关键影响、常规排查、查询和证据待补分级。可按命令、表名、过程或错误提示查找。

## 工厂业务流与实际使用

- [工厂业务流与运行情况](factory-flow-review.md)汇总工作流数量、启用状态、实绩和使用频率。
- [逐版本步骤与路径](flow-config/README.md)与[全量功能关联表](flow-config/functions.md)可沿工作流、规程、对象或过程追溯。
- [跨功能业务关系和追溯键](business-flow-map.md)记录从来料、工单到质量、包装和入库出货的证据链。

## 功能内部逻辑

- [逐功能逻辑文档](logic/README.md)按命令展开按钮和脚本入口、参数、条件、查询筛选、数据写入、异常和返回。每条摘录带正式源码行号。点开共享过程可以顺着分支和下游调用继续查。
- [SMT 炉前炉后、B 面核对和 AOI 查询](logic-reviewed/smt-aoi.md)按 `DSSS` 的子对象和动作拆解，并解释 `CKPCB`、`AOIQ` 的实际限制。
- [辅料备料、出库、AV 入库和 CKD 装箱](logic-reviewed/material.md)逐动作核对 `ALFL`、`ASOS`、`APIGA`、`CKDF`。
- [锡膏、辅料查询和老化柜](logic-reviewed/accessories-equipment.md)逐动作核对 `AGUA`、`AGUE`、`AYCD`、`ASTH`、`ACLWB`。
- [工作流专项](workflows.md)解释 5 个命令的实际筛选逻辑、保存、删除与默认版本处理。

逐功能页由 SQL 与 C# 语法解析生成。专项文档逐动作阅读源码并解释业务语义。动态拼接、外部插件、现场设备和实际运行结果仍需相应证据。

## 覆盖范围

| 项目 | 数量与来源 |
| --- | --- |
| PC 功能 | 1,400 个命令。按库内插件记录排除工作台管理命令 `OPLUG` |
| 工作台页面 | 1,399 个命令。沿用页面对 `CUSU` 所用 DLL 的过滤规则，比截图所对应的 1,395 个命令多 BCBD、SDTY、SKRP、TPCK |
| 独立 OrDroid 发布 | 101 条，其中同名命令可用渠道参数分别查询 |
| SQL 模块 | 11,378 条，包括 11,218 个存储过程。可读正文 11,331 份，其中存储过程正文 11,182 份 |
| 内嵌对象脚本 | 289 段，其中 279 段在配置中启用。原始配置保留开关和导入 DLL 记录 |
| SQL 目录依赖 | 74,176 行。依赖图另外收录配置中的显式绑定和源码里的调用候选 |

- [全量功能目录](catalog.md)按类型列出命令、对象数、脚本数、JSONL 原始配置行号和未解析原因。
- [业务地图](business-map.md)按业务域导航，并追踪辅料、锡膏、SMT/AOI、CKD 包装、AV 入库和老化柜维保。
- [工作流专项](workflows.md)记录五个入口的共享过程、命令级筛选和默认版本处理。
- [插件渠道与源码定位](plugin-channels.md)说明 PC、OrDroid 和外部插件的配置关系。
- [仓库旧快照审计](library-audit.md)说明截图清单、原 `library/jiban` 覆盖率及历史源码的版本差异。

## 离线检索

在项目根目录执行。查询工具只打开本地 SQLite，支持中文子串、命令和过程名。

```powershell
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/query.py search 老化柜 --kind function
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/query.py function AGUA --depth 3
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/query.py function ASOS --channel PC --config
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/query.py sql dbo.Txn_AccessoryStirDoMethod --reverse
```

函数查询从命令沿对象、字段、按钮、值列表、脚本、存储过程和依赖表继续查找。反向查询可从过程追到引用它的文件或功能。输出路径相对本目录，后面的数字为源码或 JSONL 行号。

| 关联 | 证据 |
| --- | --- |
| `configured-sql` | 配置字段明确指定了 SQL，且索引能唯一匹配名称 |
| `catalogue-dependency` | SQL Server 目录记录了依赖并提供目标对象 ID |
| `catalogue-name-only`、`catalogue-dependent` | 目录提供了名称，或标记为依赖调用者、存在歧义 |
| `script-exec-candidate`、`sql-exec-candidate` | 从代码文本提取的调用候选，需结合条件分支确认 |
| `unresolved-config`、`unresolved-exec` | 快照无法唯一对应目标，原始引用仍可追溯 |

## 复验和重建

```powershell
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/pull_snapshot.py --verify
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/build_index.py
& knowledge/jiban/extract_logic.ps1
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/write_logic.py
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/build_flow_map.py
```

逻辑提取使用 PowerShell 7、ScriptDom 和 Roslyn。默认使用本机 Azure Data Studio 的 ScriptDom 与 PowerShell 自带的 Roslyn，也可用 `-ScriptDom`、`-Roslyn` 指定安装路径。提取与写文档都在本地执行。 [语法提取脚本](extract_logic.ps1)

`snapshot/` 保留数据库配置、模块、目录依赖和 SQL 正文，`scripts-export/` 保留单独提取的对象脚本。`jiban.sqlite`、`catalog.md` 与这些目录都是本地生成文件，已配置 Git 忽略。按当前环境权限重新采集时，可用 `--output` 写入知识库目录下的新快照，再用 `build_index.py --snapshot` 对应重建。快照独立于原 `library/jiban`。 [拉取脚本](pull_snapshot.py)

## 已知缺口

37 个 PC 配置型命令和 1 个 OrDroid 发布尚未关联到对象。详情包括缺少绑定、指向快照内不存在的 ID 或事务对象名无法匹配，均可从目录追到原配置行。39 个其他 PC 插件保留发布配置，DLL、EXE、报表或外部站点中的实现尚未取得。

SQL 模块有 2 份加密定义和 45 份 CLR 模块无 T-SQL 正文。动态 SQL、外部程序集和跨库引用的运行时路径需要额外证据。全量功能完成了配置和可访问源码的自动归档与索引，人工业务核对覆盖上面列出的专题与链路。
