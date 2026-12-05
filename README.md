# OrBit

MES / WMS 的 AI 工作台。页面看八套库，super-agent 接大模型，每个库单独连接。

## 目录

| 目录 | 作用 |
|---|---|
| `web/` | 工作台页面，`127.0.0.1:3000` |
| `server/` | Python 接口，`127.0.0.1:8765` |
| `agent/` | 大模型入口 |
| `super-agent/` | 对用户说的话 |
| `db/catalog/` | 八套库的目录 |
| `library/` | 工作台的功能元数据缓存，按库/功能存放 |
| `tasks/` | 任务交付物，按 `tasks/{库}/{类别}/{功能}/` 存放 |
| `secrets/` | 凭据，不入库 |
| `.claude/skills/` | 给 Agent 的技能 |
| `scripts/` | 启动工作台 |

## 启动

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\start-workbench.ps1
```

打开 `http://127.0.0.1:3000`，先登录工作台。

多个账号写在 `secrets/workbench-users.env`，每行一个：

```
root=密码:admin
bob=密码:user
```

`secrets/workbench.env` 里的 `LOGIN_USER` / `LOGIN_PASSWORD` 固定是管理员；两个文件都没有时用缺省 `admin` / `orbit`（管理员）。角色不写时按 `user`。

- 管理员：工作台看得到测试和正式环境，对话和计划都能用。助手发消息前必须先选库，可选的只有基板、总装、光元 WMS、光元 MES。
- 普通用户：只下发正式环境，服务端拒绝一切连测试库的请求。助手默认计划模式，自由对话不开放。发消息前在页面中间选定库，库只有基板、总装、光元 WMS、光元 MES。普通用户只把问题发过来，不手开空任务卡。助手问清后自己写任务卡交给管理员，管理员按卡处理。

登录后页面左侧底部可以退出；除 `/api/login`、`/api/session`、`/api/logout`、`/api/health` 外，接口都要求会话。

## 浏览器里的 Agent

页面右下角的「OrBit 助手」是完整 Agent，不是普通聊天：每个回合由 `server/` 调起无头 `claude`，继承 `CLAUDE.md`、`.claude/skills/` 和 `.mcp.json` 里的八套库，能查库、读代码。

- **只有只读模式**：读仓库、查库、看存储过程；不改文件、不执行命令、不写库，`secrets/` 一律拒绝。这个限制在服务端，改请求参数也发不出去。
- 登录后即可使用；同一会话自动续聊，记录写在 `super-agent/conversations/`。

左侧导航第 3 项 `super-agent` 是完整页面版：左边是历史对话，能新建、切换、删除；每段对话把思考、工具调用和 diff 一并存下来，点开还能接着聊。页面右下角的「OrBit 助手」是同一个 Agent 的悬浮版，会自动带上你正在看的页面。

### 选择 GPT 型号

工作台后端找到 Codex CLI 后，计划和开发模式都可在模型菜单里直接选择 GPT 型号。计划模式下，GPT 根据当前页面、对话和本轮附件生成计划，需要查库时可切换到 MiniMax。开发模式下，GPT 可只读分析仓库代码。

在运行工作台后端的 Windows 账号下执行 `codex login status`。如果尚未登录，运行 `codex login --device-auth`，按提示在浏览器完成 ChatGPT 认证。后端启动时可从 PATH 或当前账号的 Codex 安装目录找到 CLI。

### 历史对话与记忆

工作台把对话和附件保存在项目内的 `super-agent/conversations/`，并通过 `archive-index.json` 标记归档。归档文件默认长期保留。需要按天清理时，可设置 `ORBIT_CONVERSATION_RETENTION_DAYS`。这个目录已被 Git 忽略，搬迁项目时需要一并复制。

助手会从同账号或已配置的同组账号、同档位和同库的历史中，按当前问题检索最多三段相关问答。已经归档的对话也可用于检索，删除后即从后续检索中移除。没有可续接的 CLI 会话时，优先带上本对话的最近回合。旧问答作为背景资料，历史操作需要本轮授权。记忆直接读取现有留档，无需额外建库。VS Code 的 Claude Code 历史由 Claude Code 单独管理。

## 计划模式

`super-agent` 页头有「对话 / 计划」两个模式。计划模式只读，同样不改任何东西，流程是收集 → 提交 → 优化 → 归档：

1. **收集**：在左边发需求，Agent 查库查代码，把事实摆出来，最后给一段结构化计划。
2. **提交**：计划落进 `super-agent/plans/{id}.json`，状态变成「待优化」，对话流里出现可编辑的计划卡（标题、说明、目标库、类别、功能名、步骤）。
3. **优化**：直接在对话里的计划卡上改标题、说明、步骤，勾掉已完成的步骤，改完「保存」。
4. **归档**：填好目标库、类别、功能名，点「定稿并归档」，写进 `tasks/{库}/{类别}/{功能}/plan.md`，并在 `tasks/README.md` 的「当前任务」表加一行。

没填库或功能名时点归档会被拦下。已归档的计划只读，再聊会在同一段对话下另开一张新计划。

## SQL 语法检查

在功能详情的 SQL 阅读器中点击「语法检查」，或在右键菜单中选择同一项。工作台会在当前功能对应的数据源上使用 `SET PARSEONLY ON` 检查完整 SQL，然后关闭连接；只检查语法，不执行 SQL，也不校验表、字段等对象是否存在。

## 标准元对象关联图

从元数据库拉取 `Plugin Standard.dll` 标准元对象，用物理表字段生成对象间引用关系（例如 `Factory.EnterpriseId → Enterprise`）：

```powershell
.\.venv\Scripts\python.exe scripts\build_standard_metadata_graph.py --env jiban-mes-prod
```

产物：

- `library/{plant}/standard-metadata.json`：元对象、表字段、`references` / `referencedBy`
- `server/fixtures/standard-metadata-graph.json`：工作台「7 功能逻辑」只读展示的节点和关系

字段同名只代表 MES 的引用约定，不代表数据库存在外键约束。共用同一张表的多个元对象会各自带出相同字段关系。

## 给 Agent

会话入口是 [CLAUDE.md](CLAUDE.md)。查库时读 `.claude/skills/mes-db/SKILL.md`。

## Claude Code 查库 MCP

项目根目录的 `.mcp.json` 固定注册八套单库 MCP，Claude Code 会从项目根目录启动 `.venv/Scripts/python.exe`。首次在新环境使用时先安装依赖：

```powershell
.\.venv\Scripts\python.exe -m pip install -r server\requirements.txt
```

然后重开 Claude Code 会话，或用 `/mcp` 检查连接。每个工具调用都会新建并关闭数据库连接；临时连接错误最多重试 3 次，存储过程执行不会自动重放。凭据只从 `secrets/{MCP名}.env` 读取，不写入 `.mcp.json`。
