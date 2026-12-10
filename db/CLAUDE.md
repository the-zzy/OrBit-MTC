# db

单库 MCP 服务：一个进程只连一个库。

- `catalog/{source}` 是库配置；由根 `.mcp.json` 按 `--source {名字}` 拉起，一个库一个 MCP。
- 只读工具：`query`、`list_tables`、`describe_table`。
- 写工具（`catalog` 的 `TOOLS` 里有 `-write` / `-procwrite` 才注册）：`table_insert`、`table_update`、`table_delete_sql`、`procedure_pull`、`procedure_create`、`procedure_update`。只读档（计划档、管理员档）不注册写工具。
- 写入走 `execute`（执行存储过程），按 `catalog` 的 `TOOLS` 逐库开通。
- 查询默认 200 行、上限 1000 行；单个值超过 4000 字符会截断并标注。
- `describe_table` 表名不存在时不抛异常，返回 `found: false` 加候选名。
- **看过程正文的唯一路径是「找到对应的功能 → 拉取到本地文件 → 读文件」**：
  - 没有直接返回过程正文的工具。`procedure_pull` 把过程落到 `var/procs/{MCP名}/{过程名}.sql`，再用 Read/Grep 看文件，不要把正文贴进对话。
  - 功能目录 `library/{plant}/{command}/` 里挂着过程名，先从功能定位到过程再拉取。
- **删除没有执行入口**：`table_delete_sql` 只生成 DELETE 语句交给人工在客户端执行，工具本身永远不跑 DELETE。
- `table_update` 必须给 `where`，不给就报错，避免全表更新；`preview=True` 只返回语句不执行。
- 存储过程：`procedure_pull` 拉取并记下修改前版本哈希（`var/procs/{MCP名}/_baseline.json`）；`procedure_create` 按工作区 `.sql` 新建；`procedure_update` 更新前校验修改前版本与库内现网版本一致，不一致直接拒绝，**更新到库成功后才覆盖本地版本**。
- 过程正文里不能有显式事务（`BEGIN/COMMIT TRANSACTION`），缺 `TRY/CATCH` 给警告；这套库是 SQL Server 2016 RTM，不支持 `CREATE OR ALTER`，只能 `CREATE` / `ALTER`。
- `catalog` 的 `PLANT` 指向 `library/{plant}/_procedures/`，是功能的过程档案（由 `server/procedure_store.py` 维护），和 `var/procs/` 的读取位置不是一回事。
- 执行任何 SELECT 前读 `.claude/rules/sql-query-safety.md`；先 `list_tables`/`describe_table` 看规模。
- 凭据在 `secrets/{source}.env`，不读进对话、不打印、不提交。
- 改工具或截断常量后，要重启工作台 API、重连 MCP 才生效。
