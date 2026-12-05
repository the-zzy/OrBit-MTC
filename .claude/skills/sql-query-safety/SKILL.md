---
name: sql-query-safety
description: >-
  MES/WMS 库执行任何 SELECT 前的安全判定：先查表规模与索引，按级别处置巨型表和 LOB 表，禁止前导通配符、裸 TOP。用户要查表、跑 SQL、导数据时先读。
---

# SQL 查询安全

跟用户说中文。先按 `mes-db` 选定唯一库和 MCP，再按本技能判定这条语句能不能跑、怎么写。

> **适用范围**：本技能是**我们用 AI 查库时的自我约束**，来自真实事故复盘。它不改变数据库权限，不替代 DBA 规范，也不对其他人员、其他工具或自动化任务生效。优先级低于数据库本身的权限与业务约定。

> **自动体检**：`.claude/hooks/check_sql.py` 会在 `mcp__*__query` 执行前拦一次列名错、表不存在、别名没定义、聚合套子查询、保留字别名、P0/P1 大表裸查等问题。被拦下来就按提示改 SQL，别换写法绕过。

## 第一条：复用已核实的表结构，再写语句

本项目的数据库版本固定。写业务表 SQL 前，优先复用同一目标库已核实的列和索引，例如 `references/` 的快照或本次会话已查到的结果。结构缺失或实际报错与记录冲突时，再用一条命令核对。行数和体积会随业务数据变化，已有数据不足以判定查询级别时，用同一命令补查：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env jiban-mes-prod -Action schema -Key 表名
```

返回：

| 字段 | 用途 |
|---|---|
| `columns` | 列名、类型、长度、可空、是否自增 —— 写 SELECT 前核对，防列名错 |
| `indexes` | 索引名、键列、包含列、是否唯一 —— 判断过滤条件能不能走 seek |
| `stats.rowEst` | 行数，直接对应第二条分级 |
| `stats.totalMB` | 聚集索引/堆体积（下限），对应第二条分级 |

一条 `schema` 就够判定 P0/P1/P2 和能不能 seek。**不要**再分别跑 `sys.partitions`、`INFORMATION_SCHEMA.COLUMNS`、`sys.indexes`。

脚本不可用时的等价 SQL（只在没有 `query_meta.ps1` 的环境用）：

```sql
SELECT SUM(p.rows) AS row_est
FROM sys.partitions p
WHERE p.object_id = OBJECT_ID('dbo.表名') AND p.index_id IN (0,1);
```

- `sys.dm_db_partition_stats` 需要 `VIEW DATABASE STATE`，普通账号（`AIAssistant`）会报 297，不要用。

遇到 SQL Server 207（列名无效）或 208（对象名无效），先在**当前目标库**核对报错位置对应的对象，再改 SQL。对 JOIN，按别名逐一匹配实际表的列。对 CTE、子查询和视图，核对当前层实际暴露的列名。测试库、正式库及另一工厂的字段清单只能用来定位线索。

用 `schema` 核对时传完整的 `schema.对象名`。若返回空列清单，即使行数和体积都显示 0，仍需确认对象名、架构和元数据可见性。修正后重新核对过滤条件和索引，再重跑原查询。

遇到 hook 的列名提示、SQL Server 207 或 208 时，先定位报错列所属的表别名，检查同库结构和实际架构。多表查询中同名列要带表别名。已核实的结构可在本任务内复用，换环境或定义变更后重新核对。

## 第二条：分级处置

| 级别 | 行数 | 体积 | 处置 |
|---|---:|---:|---|
| **P0 禁止直接查** | ≥ 1 亿 | ≥ 20 GB | **AI 不得通过 MCP 执行任何 SELECT**。遇到需求先停下，说明这是 P0 表，向用户索取主键/唯一索引等值条件并取得逐条授权；没有授权就不执行 |
| **P1 高危** | ≥ 1000 万 | ≥ 5 GB | 必须有可走索引的过滤条件；禁止全表、禁止前导通配符 |
| **P2 注意** | ≥ 100 万 | ≥ 1 GB | 禁止 `%...%`；`TOP` 必须 `ORDER BY` |

P0 共 13 张，**AI 禁止直查**：`DataChainAssembly`、`DataChain`、`DataChainMove`、`Lot`、`TestResultItem`、`WriteDataTest`、`TestResultSub`、`MOItemLot`、`material_poolHistory`、`LotFirstMove`、`Interface_CallAPIServiceLog`、`T_Download_Log`、`xml_Test`。

行数和体积**任一**触发即按高级别处理。

行数会骗人：`Interface_CallAPIServiceLog` 只有 62 万行，却占 155 GB——LOB 单行几百 KB，按时间查又没索引，读 LOB 页比扫 `Lot` 还狠。体积榜必须一起看。

## 第三条：红线

1. **P0 表禁止直查**：AI 不得通过 MCP `query` 对这 13 张表执行任何 SELECT。遇到取数需求先停下，向用户说明是 P0 表，索取主键/唯一索引等值条件并取得**逐条**授权；没有明确授权不执行，也不自行换写法绕过。
2. **禁止前导通配符**：`LIKE '%...'` / `LIKE '%...%'` 不能作为唯一过滤条件。确需后缀搜索，走 `REVERSE()` 计算列 + 索引，或先用有索引的列收窄。
3. **`TOP` 必须带 `ORDER BY`**。无 `ORDER BY` 的 TOP 既是随机结果，也会触发优化器行目标，把 seek 翻成 2 亿行全扫。
4. **字面量类型/排序规则与列一致**，例如 `varchar` 列不要传 `nvarchar` 参数，防 `CONVERT_IMPLICIT` 让索引失效。
5. **P0/P1 表禁止 `SELECT *`**，LOB 列会把读取量放大几十倍。
6. **客户端超时 ≠ 服务端取消**。超时后禁止立即重试；先确认上一条已结束，再决定是否换写法。
7. **测试库 ≠ 快库**。测试库同样可能几百万行、同样可能没有可用索引（正式库有索引、测试库缺的情况很常见）。
   拿测试库当"快速回归"跑全量扫描/比对，是最容易把库拖垮又拿不到结论的做法：
   - 回归验证优先用**等值条件 + 小结果集**的路径，不要一上来就跑全量比对过程；
   - 必须跑重查询时，先估一次耗时并单跑，别和别的查询并发；
   - 一条查询超过 2 分钟没结果就停下来想，不要等满客户端超时。

## 第四条：跨库与 OPENQUERY

经 `OPENQUERY([链接服务器], '...')` 取数时：

1. **远端 SELECT 每一列都给唯一别名。** `z.IsCancel` 和 `ci.IsCancel` 同时出现会整条报 `Duplicate column names are not allowed in result sets obtained through OPENQUERY`，不会只丢一列。
2. **先聚合再取明细。** 先 `COUNT(*)` / `SUM(...)` 确认量级，需要看行时再拉。一次拉回几百行明细既挤占上下文，也容易触发超时。
3. **过滤写进远端 SQL。** `OPENQUERY` 不在本地优化，外层 `WHERE` 仍会把全量结果拉过来。
4. **中文别名只用于展示。** 本地 `ORDER BY` / JOIN 用英文别名或列序号，中文别名会报 `Invalid column name`。MCP 返回的中文列值有时显示成 GBK 乱码，校验类查询用英文别名、返回英文判定值（如 `OK` / `DIFF`）。
5. **连接字符串上限 8000 字符。** 订单号很多时不要拼进 `IN (...)`，按单查询或用临时表分批。

## 第五条：分环境

本技能是查库的关卡，**任何查库动作都要过它**：哪个支线、哪套库、哪条语句都一样。环境本身不是这里定的 —— `/ops` 运维排错用正式库，`/dev` 开发功能用测试库，由 `mes-db` 按支线选定。本技能只判定语句能不能跑、怎么跑。

- **正式库**（只读账号）：先 `SET SHOWPLAN_XML ON` 看估计计划（只出计划、不执行），确认是 Index Seek 再真跑。
- 结构一致时**先去测试库验证**，正式库只跑已验证过的语句。
- 必要时加 `OPTION (MAXDOP 1)` 限流，避免并行扫描吃满 CPU。
- 长查询加 `SET LOCK_TIMEOUT 5000;`，避免无限等锁拖住业务。
- 正式库 `AIAssistant` 无 `VIEW SERVER STATE`，查不了 `sys.dm_exec_query_stats` / `sys.dm_exec_requests`，不要试图用它看实时会话。

## 第六条：已知库快照

> 本技能只管查询。写入按项目约定走 MES 存储过程，不在本技能展开。

| 库 | 快照 |
|---|---|
| 总装 MES 正式（OrBitXIZC） | `references/zongzhuang-mes-prod.md` |

其他库可复用本次会话已经核实的同库元数据。需要补查时按第一条执行，结果可补进 `references/`。

## 第七条：结果瘦身

查询的成本不止在服务端，还在上下文：一条吐 200 行的宽查询，会在之后每一轮被重复读进 prompt。

1. **先问自己这次要回答什么**，再决定查几行。只 SELECT 用得上的列，不要 `SELECT *` 拉 LOB/宽表。
2. **MCP `query` 单次返回控制在 30 行内**。要更多就加过滤条件收窄，或分批。
2b. **宽表/多行明细不要"先取回来再自己聚合"**：先用 `GROUP BY` 出汇总行（每条线/每台设备几行），拿到结论后只对需要的少数行取明细。一条 130 行的设备清单能省掉约 4k token。
3. **架构表宽输出要加 `TOP`**：`sys.objects` / `sys.sql_modules` / `INFORMATION_SCHEMA.COLUMNS` 这类动辄上百行，必须 `TOP N` + `ORDER BY`，并只投影需要的列。
4. **脚本输出不进上下文**：重定向到 `var/` 再用 Grep/Read 取片段，或在脚本里只 `print` 汇总行。逐行明细让脚本自己聚合。
5. **同一条事实只查一次**。同一问题先在测试库跑通再上正式库，不要两套库各查一遍来"对照"——结构一致时正式库只跑已验证的语句。

## 第八条：CTE、派生表、系统表、大排序

1. **CTE/子查询不豁免**。P0 表放进 `WITH` 或 `EXISTS` 子查询，规则照样生效。`WITH x AS (SELECT ... FROM Lot ...)` 仍是直查 P0，不是"我绕开了"。

2. **大排序会撑 tempdb**。P0/P1 表上的 `ORDER BY`、`GROUP BY`、`DISTINCT`、`NOT EXISTS` / `NOT IN` 半连接、窗口函数都会申请排序/哈希工作区；内存不够就溢出写 **tempdb**。tempdb 是**实例级共享**，撑满后同实例所有库（含正式库）一起变慢或报 1105。测试库同样会撑，不要以为测试库可以随便排。
   - 排序前先 `TOP N` 试跑，或先 `COUNT(*)` 确认量级；
   - 出现「突然变慢 / 1105 / tempdb 满」立刻停，不要重试，先确认上一条已结束；
   - 必须全量排序的，先聚合收窄到小表再排，别对 1.4 亿行原表排。

3. **系统表列名也不许猜**。`sys.database_files` 有 `data_space_id`，没有 `database_id`；写系统表查询前用 `query_meta.ps1 -Action schema`，或先 `SELECT TOP 10 name FROM sys.columns WHERE object_id = OBJECT_ID('sys.xxx')` 核一次。

4. **hook 有盲区，别把"没被拦"当"写对了"**。`check_sql.py` 对 `WITH` 开头的语句不做列名核对（CTE 解析太复杂，避免误伤），列名必须自己照 `schema` 抄。显式排序能拦，`NOT EXISTS` 这种隐式排序拦不到，靠本条自觉。

## 速查

```text
0. 先复用同库已核实的列和索引。缺少结构、实际报错与记录冲突，或规模不足以分级时，用 `-Action schema` 一次补查。
1. 表有多大？看 schema 的 rowEst / totalMB
2. 过滤列有索引吗？看 schema 的 indexes，能 seek 吗？
3. 级别？P0 停下向用户要授权、P1 加条件、P2 走常规。
4. LIKE 有没有前导 %？TOP 有没有 ORDER BY？
5. 正式库先看估计计划，再决定跑不跑。
6. OPENQUERY：列名唯一？先聚合？条件写远端？中文别名没进 ORDER BY？
7. 结果多少行、多少列？超过 30 行就收窄或落文件。
8. 有 ORDER BY / GROUP BY / DISTINCT / NOT EXISTS 吗？P0/P1 大表排序会撑 tempdb。
```
