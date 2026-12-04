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
- **CTE/子查询不豁免**：P0 表放进 `WITH` 或 `EXISTS` 子查询，照样按 P0 处理。
- **大排序撑 tempdb**：P0/P1 表上的 `ORDER BY`、`GROUP BY`、`DISTINCT`、`NOT EXISTS`/`NOT IN` 半连接、窗口函数都会申请排序/哈希工作区，溢出写 tempdb。tempdb 是实例级共享，撑满会拖垮同实例所有库（含正式库）。排序前先 `TOP N` 试跑或 `COUNT(*)` 确认量级；见到 1105 或突然变慢立刻停，别重试。
- `OPENQUERY` 取数：远端每列唯一别名、先聚合再取明细、过滤写进远端 SQL、中文别名不进本地 `ORDER BY`/JOIN。
- **跨库调用远端存储过程（2026-12-04 实测）**：
  - 窗口函数（`ROW_NUMBER() OVER (PARTITION BY ...)`）**下推不了远端**，SQL Server 会把远端整批匹配行拉回本地排序。亿级表上单条 SN 就几秒、几百条直接卡死。**这类逻辑要搬进远端库自己的存储过程里执行**。
  - **`INSERT INTO #t ... EXEC [链接服务器].库.dbo.过程` 会报 7391**（分布式事务）——要为 INSERT 开事务 + 目标是远端过程 → 提升成分布式事务，而跨厂区 MSDTC 通常不通。**即使调用方 `@@TRANCOUNT = 0` 也照样报**。
  - 解法：改用 `INSERT INTO #t (...) SELECT * FROM OPENQUERY([链路], 'EXEC 库.dbo.过程 @参数=N''值''...')`，不开事务。
  - `OPENQUERY` 第二个参数是字符串**不能传变量**，参数值要拼进去（单引号转义成两个）。
  - 拼进 OPENQUERY 的多行文本（换行分隔的清单）**不能用裸 `FOR XML PATH('')`** —— 换行会被编码成 `&#x0D;` `&#x0A;`，远端按 `CHAR(10)` 切不开。必须用 `FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)')` 取解码后原文。
  - 远端过程内**用表变量、别建临时表**；表变量不支持 `WITH(NOLOCK)` 表提示，写上会报 `'with' 附近的语法错误`。
  - 远端过程里的动态 SQL 必须写成 `INSERT INTO @表变量 … EXEC sys.sp_executesql @Sql, …`（动态 SQL 本身是 `SELECT`）。写成裸 `EXEC sys.sp_executesql` 或拆成两条，本地 `OPENQUERY(链路, 'EXEC …')` 探测元数据时报 **11514「无法确定元数据，因为过程…包含动态 SQL」**，整站查询失败（2026-12-04 实测两种错法都复现）。
  - 远端过程**只能有一个出口 SELECT**，任何路径都不能提前 `RETURN`：零命中时一条结果集都不返回，`OPENQUERY` 探测不到列 → **7357「object has no columns」**。
  - 验证跨库过程时用 **autocommit 连接**：隐式事务下远端报错会把事务拖成不可提交（3930），内层 `CATCH` 写异常日志也跟着回滚，真错误号被吞掉。
- 正式库先 `SET SHOWPLAN_XML ON` 看估计计划，确认 Index Seek 再真跑；结构一致时先去测试库验证。
- **结果瘦身**：MCP `query` 单次返回控制在 30 行内，只 SELECT 用得上的列；架构表（`sys.objects`/`sys.sql_modules`/`INFORMATION_SCHEMA.COLUMNS`）宽输出必须加 `TOP N` + `ORDER BY`；脚本输出重定向到文件再筛，详情见技能的"第七条"。

## 自动体检（`.claude/hooks/check_sql.py`）

上面大部分红线现在由 hook 在 `mcp__*__query` 执行前自动拦一次，不用等数据库报错：

| 拦什么 | 提示 |
|---|---|
| 列名不存在 | 列出该表真实列名 + 相近列名建议（按 `别名.列` 定位到具体表判） |
| 表不存在 | 表名和拼写提示 |
| 别名没定义 | `别名.列` 里的别名在 FROM/JOIN 后没起过 |
| 聚合套子查询 | 130 的派生表改法 |
| 多语句 / 写操作 / 非 SELECT | 一条 SELECT、要 SELECT、别用 query 跑过程 |
| 保留字当别名或 CTE 名 | `AS File`、`WITH plan` 这类会报 `Incorrect syntax near the keyword` |
| P0 表裸查、P1/P2 无过滤、裸 TOP、前导通配符 | 按 `.claude/rules/sql-query-safety.md` 的分级 |
| P0 表上的全量排序（`ORDER BY`/`GROUP BY`/`DISTINCT` 且无 `TOP`） | 提示排序会溢出 tempdb，拖垮同实例 |

- 表结构从库里取一次就缓存到 `var/schema/{env}/{schema}.{table}.json`（12 小时），所以第一次查某张表会多一次元数据查询，之后不再连库。
- 解析不了的情况（CTE、派生表、库连不上）一律放行，不误伤。
- **被拦下来就按提示改 SQL，不要换写法绕过。** 提示里已经给了正确列名和改法。

