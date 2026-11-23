# db

单库 MCP 服务：一个进程只连一个库。

- `catalog/{source}` 是库配置；由根 `.mcp.json` 按 `--source {名字}` 拉起，一个库一个 MCP。
- 工具：`query`、`procedure`、`list_tables`、`describe_table`；写入走 `execute`，工作台不开放。
- 查询默认 200 行、上限 1000 行；单个值超过 4000 字符会截断并标注。
- 执行任何 SELECT 前读 `.claude/rules/sql-query-safety.md`；先 `list_tables`/`describe_table` 看规模。
- 凭据在 `secrets/{source}.env`，不读进对话、不打印、不提交。
- 改工具或截断常量后，要重启工作台 API、重连 MCP 才生效。
