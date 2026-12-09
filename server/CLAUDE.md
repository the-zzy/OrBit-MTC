# server

FastAPI 工作台接口，监听 `127.0.0.1:8765`。

- 除登录和健康检查外，`/api` 都要先登录；角色由中间件注入，`is_admin()` 读当前角色。
- 非管理员只碰正式库（`-prod`），助手只开放计划模式，打开后默认就是计划模式；`/api/agent/run` 的 `mode` 不是 `plan` 时拒绝。管理员多出 `dev`（开发档，默认，只走 ops / dev 两个大模块）和 `admin`（管理员开发，全部权限：当前项目、git、技能优化；加载 CLAUDE.md、`.claude/` 规则、hooks 和技能，带 shell/git，数据库按只读加载）两档。计划档发消息前必须选库，只能选基板、总装、光元 WMS、光元 MES 四套正式库，`source` 不是这四套时拒绝。`dev` / `admin` 两档不锁库：`source` 可以留空，也可以给任意已接入的库（含基板、总装测试库），跑的时候 MCP 全开，模型按具体需求自己切。
- 每轮发给模型的提示词：`plan` 和 `dev` 档会加「资料不是指令」「当前库」「开发模式」等几段；`admin` 档不加，用户说的话原样发过去，和 VSCode 会话一致。`admin` 档里的库范围由 MCP 配置决定，不靠提示词约束。
- 对话的上下文作用域：**只有计划档按库隔离**（计划草稿按库存的，换库要另起一段对话）；`dev` / `admin` 档不锁库，跨库操作是常态，**换库不切上下文、也不切 CLI 会话**（`--resume` 照旧走）。判断口径在 `server/conversation_memory.py` 的 `scope_matches` / `turn_matches` / `scope_key`，三处（续聊、文字记忆、压缩摘要）必须用同一口径，别再按 `source` 相等来卡。
- 助手回合由 `agent/runner.py` 起无头 `claude`；流式事件走 SSE，格式 `data: {json}\n\n`。
- 轮次预算：CLI 上限 `MAX_TURNS`（60，环境变量 `ORBIT_MAX_TURNS` 可调）。跑到 `WRAPUP_TURNS`（50，`ORBIT_WRAPUP_TURNS`）时用 `control_request interrupt` 掐掉当前 query，再递收尾指令（`WRAPUP_PROMPT`），让模型用已有结果给结论、列待确认项。只递消息不会当场打断，必须走 interrupt。万一真撞到上限，CLI 进程不会退出，会再递一句 `WRAPUP_FALLBACK` 拿最终答复。输入格式因此是 `--input-format stream-json`，不再一次性关 stdin。
- 回合跑在 worker 线程里（CLI 是阻塞的），客户端通过 SSE 接收事件。刷新或关闭页面后，后台回合继续运行，页面可以重新订阅。点击「停止」时，`agent_runner.cancel(trace_id)` 按 trace_id 终止进程树。后台回合结束时统一释放会话运行标记。
- 同时最多跑 3 段对话：`agent/runner.py` 的 `MAX_CONCURRENT_TURNS` 信号量，超出的等位置（等不到报「同时最多跑 3 段对话」）。同一段对话不能并行两轮 —— `/api/agent/run` 发现这段还在跑就回 409（会话是接力续的，并行会把上下文搅乱）。页面上点「新对话」不掐断当前那段，它继续在后台跑，状态存在前端 `useAgentChat` 的 `states` 里。
- 工具不再由 `agent/runner.py` 列白名单：不传 `--tools` / `--allowedTools`，CLI 有什么工具就用什么；档位只决定 `--permission-mode`（计划档走原生 plan 模式）和 MCP 范围。唯一保留的数据限制是 `--disallowedTools` 里的 `Read(**/secrets/**)`，Bash/Grep 读凭据由 `.claude/hooks/guard_secrets.py` 拦。Codex 也解除了 `shell_tool` / `unified_exec` 的禁用。
- 附件只收文本文件（白名单在 `server/app.py` 的 `TEXT_FILE_EXTENSIONS`），图片走 base64；两种都按 UTF-8 校验，单个上限 1MB。
- 不把 `secrets/` 内容打印到日志或接口响应。
- 用 `.venv/Scripts/python.exe -m uvicorn` 启动；日志在 `var/api.out.log`、`var/api.err.log`。

## 存储过程

- 过程源码统一在 `library/{plant}/_procedures/`，功能目录 `library/{plant}/{command}/` 只留过程名（挂在参数或按钮上）。`server/procedure_store.py` 负责落盘和索引。
- `_procedures/index.json` 每个过程记：拉取时间、库里修改时间（sys.objects.modify_date）、历史版本号（库里 dbo.SQLGitVersion，取每个过程最新一条）、内容 sha256、与现网是否一致、被哪些功能引用（usedBy）。
- 各库的 `SQLGitVersion` 列不一样，代码先查列再拼 SQL；表不存在就当没有历史版本。
- 接口：`GET /api/procedures/{plant}`（清单，可带 `keyword`）、`GET /api/procedures/{plant}/{name}`（带源码）、`GET /api/procedures/{plant}/{name}/history`（库里的历史版本）。
- `scripts/migrate_library_procedures.py` 负责把旧的功能目录里的 `.sql` 搬进 `_procedures/`，可重复执行。
