# server

FastAPI 工作台接口，监听 `127.0.0.1:8765`。

- 除登录和健康检查外，`/api` 都要先登录；角色由中间件注入，`is_admin()` 读当前角色。
- 非管理员只碰正式库（`-prod`）；`/api/agent/run` 的 `source` 为空时按角色给允许的库。
- 助手回合由 `agent/runner.py` 起无头 `claude`，只读；流式事件走 SSE，格式 `data: {json}\n\n`。
- 不把 `secrets/` 内容打印到日志或接口响应。
- 用 `.venv/Scripts/python.exe -m uvicorn` 启动；日志在 `var/api.out.log`、`var/api.err.log`。
