# SQL 查询红线

执行任何 MES/WMS 库 SELECT（MCP `query`）前，以下每条都成立。判定流程、规模查询 SQL、库快照见 `.claude/skills/sql-query-safety/SKILL.md`，以技能为准。

- 先查规模再写语句：跑 `scripts/query_meta.ps1 -Action schema` 一次拿全列、索引、行数、体积（等价于 `sys.partitions` + `sys.allocation_units`）。行数或体积任一触发即按高级别处理。
- **列名不许猜**。架构表列名照 `.claude/skills/mes-meta-query/SKILL.md` 的「固定表结构」，或跑 `-Action schema`；拿不准就取一次 `sys.columns` 再写。猜一次就是一轮报错。
- **MCP `query` 只吃一条 SELECT**（以 `SELECT` 或 `WITH` 开头）。`DECLARE`、多语句、`EXEC` 会被直接拒绝，报「只允许 SELECT」/「一次只能执行一条查询」。要变量就把值内联，要分步就拆成几条查询；CTE 前面不能再有别的语句。
- **聚合里别套子查询**：`SUM(CASE WHEN ... EXISTS(...))` 会报 130。先在派生表里把 `EXISTS` 算成 0/1 列，外层再 `SUM`。
- **P0 禁止直查**：≥ 1 亿行或 ≥ 20 GB，以及这 13 张表：`DataChainAssembly`、`DataChain`、`DataChainMove`、`Lot`、`TestResultItem`、`WriteDataTest`、`TestResultSub`、`MOItemLot`、`material_poolHistory`、`LotFirstMove`、`Interface_CallAPIServiceLog`、`T_Download_Log`、`xml_Test`。遇到需求先停下，向用户索取主键/唯一索引等值条件并取得**逐条**授权；没有授权不执行，也不换写法绕过。
- **P1**（≥ 1000 万行或 ≥ 5 GB）：必须有可走索引的过滤条件；禁止全表、禁止前导通配符。
- **P2**（≥ 100 万行或 ≥ 1 GB）：禁止 `%...%`；`TOP` 必须带 `ORDER BY`。
- 禁止前导通配符 `LIKE '%...'` 作为唯一过滤条件。确需后缀搜索，走 `REVERSE()` 计算列 + 索引，或先用有索引的列收窄。
- 无 `ORDER BY` 的 `TOP` 禁止：结果随机，且会把 seek 翻成全扫。
- P0/P1 表禁止 `SELECT *`，LOB 列会放大读取量。
- 字面量类型/排序规则与列一致，防 `CONVERT_IMPLICIT` 让索引失效。
- 客户端超时 ≠ 服务端取消。超时后不要立即重试，先确认上一条已结束。
- 测试库 ≠ 快库：测试库同样可能几百万行、缺索引。回归验证别拿全量扫描当"快速回归"；超过 2 分钟没结果就停下来看计划，不要等满超时。
- `OPENQUERY` 取数：远端每列唯一别名、先聚合再取明细、过滤写进远端 SQL、中文别名不进本地 `ORDER BY`/JOIN。
- 正式库先 `SET SHOWPLAN_XML ON` 看估计计划，确认 Index Seek 再真跑；结构一致时先去测试库验证。
- **结果瘦身**：MCP `query` 单次返回控制在 30 行内，只 SELECT 用得上的列；架构表（`sys.objects`/`sys.sql_modules`/`INFORMATION_SCHEMA.COLUMNS`）宽输出必须加 `TOP N` + `ORDER BY`；脚本输出重定向到文件再筛，详情见技能的"第七条"。
