---
name: claude-code-config
description: >-
  管 Claude Code 和 OrBit 工作台自身的配置：CLAUDE.md 记忆文件、.claude/ 目录（settings、skills、agents、rules、hooks、output-styles）、
  .mcp.json 的数据库连接、权限、statusLine、插件。用户要改工作台/助手/Agent 的行为、配置、权限、连接、记忆、技能、
  钩子、MCP，要求根据历史对话报错优化技能，或问「还有哪些可配置」时用。不管 MES 业务功能，那是 dev / ops 那一支。
---

# Claude Code 配置

管的是**工具自己**，不是 MES 业务。改业务库、表、过程、看板走 `/dev`，排错走 `/ops`。

这一支只做两件事：说清某个配置项**在哪、怎么生效、能不能提交**，再按用户要的改。

## 先看现状

改之前先跑一遍现状脚本，不要凭记忆猜当前配置：

```powershell
.venv\Scripts\python.exe -I .claude\skills\claude-code-config\scripts\inspect_config.py
```

它会打印：记忆文件在哪些路径、项目 `.claude/` 目录结构、`settings.json` / `settings.local.json` 的键、
`.mcp.json` 的服务器清单与批准状态、每个技能的名字与 frontmatter 字段、哪些文件会被提交。

## 位置对照

### 记忆文件（合并加载，越具体越后加载）

| 层级 | 路径 | 提交 |
|---|---|---|
| 托管策略 | `C:\Program Files\ClaudeCode\CLAUDE.md` | 不可改 |
| 用户级 | `~/.claude/CLAUDE.md` | 不在仓库 |
| 项目级 | `CLAUDE.md`、`.claude/CLAUDE.md` | ✅ 提交 |
| 祖先目录 | 从 cwd 向上逐级 | 视来源 |
| 子目录 | 任意子目录 `CLAUDE.md` | ✅ 提交（按需加载，不预载） |
| 本地级 | `CLAUDE.local.md` | ❌ gitignore |
| 路径规则 | `.claude/rules/*.md` | ✅ 提交（按路径自动生效，不用 import） |
| Auto Memory | `~/.claude/projects/<项目>/memory/MEMORY.md` | 不在仓库 |

机制：`@路径` 导入（相对路径按引用文件所在目录解析，最多 4 跳）、输入框 `#` 开头追加记忆、
`claudeMdExcludes` 排除。`CLAUDE.local.md` 官方已引导改用 `~/.claude/<项目>-instructions.md`，
本仓库个人内容不写它。

### `.claude/` 目录

| 路径 | 用途 | 提交 |
|---|---|---|
| `settings.json` | 团队共享设置 | ✅ |
| `settings.local.json` | 个人本机设置 | ❌（已在 .gitignore） |
| `skills/<名>/SKILL.md` | 技能 | ✅ |
| `agents/<名>.md` | 子代理 | ✅ |
| `rules/*.md` | 路径作用域规则 | ✅ |
| `hooks/` | hook 脚本目录 | ✅ |
| `output-styles/*.md` | 输出风格，由 `outputStyle` 引用 | ✅ |
| `workflows/*.js` | 动态工作流脚本，见下节 | ✅ |
| `routines/` | **不是技能/工作流目录**。只放 `.state/`；`/routines` 是云端计划任务别名，本地定时用 `.claude/scheduled_tasks.json` | — |
| `commands/` | **旧机制，已被 skills 取代**，不要再建 | — |

项目 MCP 在**仓库根** `.mcp.json`，不在 `.claude/` 里。

## 本仓库固定事实

- 每个库单独注册一个 MCP。`.mcp.json` 的 `mcpServers` 列注册项，`settings.json` 的 `enabledMcpjsonServers` 列已批准项。注册和批准分别核对。服务走 `db/mcp_server.py --source {名字}`，凭据在 `secrets/{名字}.env`。
- 库名要改，两处同时改：`.mcp.json` 的 `mcpServers` 和 `settings.json` 的 `enabledMcpjsonServers`。名字对不上就少一个库。
- `.venv/Scripts/python.exe` 是唯一解释器。系统 `python` 是 WindowsApps 别名桩，退出码 49、无输出。

## 从历史报错改技能

- Claude Code 项目 JSONL 在 `~/.claude/projects/<项目目录>/`，子代理记录也可能在子目录。工作台记录在 `super-agent/conversations/`，按已授权的账号或项目范围读取。逐行解析，按工具调用 ID 关联失败结果，记录工具、错误类别及来源位置。工作台回合失败和工具时间线可能指向同一次问题。
- 按每条记录的 `timestamp` 和本地时区筛日期。工作台分别统计回合结果和工具错误，`meta.cancelled` 计为用户停止。`var/agent-runs/*.json` 只记 PID 和 trace ID，排错正文用对应对话留档。
- 工作台只剩退出码或模型、信任提示时，用 `traceId` 找最后几个事件，优先看 CLI 结构化错误和对话流末尾的 API 错误。只有退出码时将原因记为未知。涉及 CLI、模型或库的修复，优先用模拟事件和临时文件验证。
- 编辑失败先区分参数缺失、锚点找不到和锚点多次命中，按 [Edit 锚点规则](../../rules/edit-anchor.md) 处理。命令退出只给退出码时，查看失败子命令和 stderr。路径找不到时依 [Bash 路径规则](../../rules/bash-pitfalls.md) 核对工作目录和实际文件。读取文件超限时，先定位相关行，再分段读。
- 服务返回 429 时根据响应中的等待时间或额度恢复时间安排重试。证书错误先核对当前端点、代理和证书信任配置，保持证书验证。用户停止、权限拒绝和 hook 拦截分别记录，按拒绝原因决定是否有可执行的下一步。
- 只把可复用的预检、恢复步骤或路由写入对应技能。复盘产物保留来源定位与归类，原始提示词、参数和凭据留在原记录中。

## 工作台自检（改助手/接口后跑）

```bash
.venv/Scripts/python.exe -m unittest discover -s tests/boundary -t .
```

`tests/boundary/` 只验守卫和权限，不连大模型、不连数据库：登录、模式限制、库白名单、
对话/计划可见性、工具白名单、留档字段、额度解析。

- 每回合留档在 `super-agent/conversations/{id}.jsonl`：`traceId`、`prompt` 快照、`usage`、
  `exitCode`、`stderr`、`meta.failureMessage` 和 `meta.lastEvents`。按 trace 查用 `GET /api/agent/traces/{traceId}`。
- 厂商额度用 `GET /api/agent/billing`：工作台默认 MiniMax，查订阅额度
  （`GET {base}/v1/token_plan/remains`）；DeepSeek 查余额（`GET {base}/user/balance`）。
  认厂商看 `secrets/llm.env` 的 `LLM_BASE_URL`；接口不对就用 `LLM_BILLING_URL` 覆盖。
  厂商没有公开额度接口时会明确报出来，不会瞎猜。
- 额度轮询：页面每 60 秒刷一次（`?force=1` 跳过服务端 60 秒缓存拿实时数），
  页面藏起来就停、露出来立刻补刷一次；点额度小标也是强制刷新。
- 金额口径：订阅制没有单价，`agent/pricing.py` 统一按 **DeepSeek-Flash 高峰价**折算
  （每百万 token：缓存命中 ¥0.04、缓存未命中 ¥2、输出 ¥8），只作跨厂商可比口径。
  CLI 自带的 `costUsd` 是按 Anthropic 价目折的，对订阅没意义，只留档不展示。
  改价格只改 `agent/pricing.py` 的三个常量。

## 对话可删，计划只归档；按人分开

- **对话能删**：`DELETE /api/agent/conversations/{id}` 真删 —— 留档文件、附件目录、归档索引一起清掉，
  删了找不回来，审计留一条 `conversation.delete`。本人能删自己的，管理员能删任何人的，
  删别人的对普通用户返回 403。页面在历史对话 / 历史任务两栏每条上都有「删除」，删前弹确认。
- **计划不删**：`DELETE /api/agent/plans/{id}` 一律 409。改用作废
  （`POST /api/agent/plans/{id}/discard`，留记录但不写进 `tasks/`）。
- **归档照旧**：对话归档只是收进历史任务，文件还在，能放回来；计划和对话的审计只追加。
- **审计只追加**：`super-agent/audit.jsonl`，记谁在什么时候归档/放回/新建/改/作废了哪条记录。
  读用 `GET /api/agent/audit`：管理员看全部，普通用户只看自己的。
- **按人分开**：历史对话只对本人可见，管理员也一样，只看自己的；早期没记账号的对话
  归不到人，只有管理员能看。计划保留管理员全部视野（现场需求要有人接手）；附件和 trace
  跟着对话走。额度是共享订阅池，对所有登录用户可见。
- **会话没了自动重开**：`agent/runner.py` 发现 CLI 报 `No conversation found with session ID`，
  就去掉 `--resume` 重跑一次并给页面一条 notice，不把死会话写进留档。
- **刷新不丢会话**：浏览器 `localStorage` 的 `orbit.superagent.session` 存当前 conversationId，
  刷新后自动回到上一段对话。
- 大模型走 MiniMax：`LLM_BASE_URL=https://api.minimaxi.com/anthropic`、`LLM_PROTOCOL=anthropic`、
  `LLM_MODEL=MiniMax-M3.1-Flash`。`agent/runner.py` 会按 MiniMax 官方 Claude Code 配置补
  `ANTHROPIC_DEFAULT_SONNET/OPUS/HAIKU_MODEL` 和 `CLAUDE_CODE_AUTO_COMPACT_WINDOW=1000000`，
  少一个 CLI 就报 `unrecognized_model`。换厂商只改 `secrets/llm.env`，别动代码里的模型名。

## 改配置的动作规则

### MCP 开关落在哪里

`enabledMcpjsonServers` / `enableAllProjectMcpServers` 写在**已提交的** `.claude/settings.json` 里，
在**未信任目录**下不生效（`claude mcp list` 只认未提交文件里的开关）。

- 要团队共享的默认值 → 写 `.claude/settings.json`
- 要本机一定生效 → 同时写 `.claude/settings.local.json`（已 gitignore，安全）
- 重置选择用 `claude mcp reset-project-choices`，不要手删目录

三个开关是数组合并不是替换：`disabledMcpjsonServers` 拒绝 > `enabledMcpjsonServers` 批准 > `enableAllProjectMcpServers` 批量批准。

### 权限

`permissions.defaultMode` 可选：`plan` `default` `dontAsk` `acceptEdits` `auto` `bypassPermissions`。
`deny` 优先于 `allow`。

**不要把 `bypassPermissions` 写进已提交的 `settings.json`**。现在 `.claude/settings.local.json`
里是 `bypassPermissions` + `allow: ["Bash"]`，那是个人本机的宽口径，用来跑脚本不被打断，不是团队默认。
要收紧就改 `settings.local.json` 的 `permissions`，并加 hook 兜底。

### hooks

配置写在 `settings.json` 的 `hooks` 对象，脚本放 `.claude/hooks/`：

```json
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Read|Grep",
        "hooks": [ { "type": "command", "command": ".venv/Scripts/python.exe -I .claude/hooks/guard_secrets.py",
                     "onFailure": "block", "timeout": 10 } ] }
    ]
  }
}
```

事件名（常用的）：`PreToolUse` `PostToolUse` `PostToolUseFailure` `UserPromptSubmit` `SessionStart`
`SessionEnd` `Stop` `SubagentStop` `PreCompact` `PermissionRequest` `InstructionsLoaded` `CwdChanged` `FileChanged`。

- 退出码 `0` 放行，`2` 阻断（stderr 会回喂给 Claude 当原因），其他是非阻断错误
- `type` 可选 `command` `prompt` `agent` `http`；`command` 可配 `args` `if` `shell` `timeout` `onFailure` `once` `async`
- `onFailure` 取 `continue` 或 `block`

本仓库现有的四个 hook：

| hook | 拦什么 |
|---|---|
| `.claude/hooks/check_sql.py` | `mcp__*__query` 的列名错、表不存在、别名没定义、聚合套子查询、保留字别名、大表裸查 |
| `.claude/hooks/check_edit.py` | Edit 少传 `file_path`、锚点没命中或出现多次、锚点过长 |
| `.claude/hooks/guard_secrets.py` | 把 `secrets/` 里的凭据值读进对话（只看文件名放行） |
| `.claude/hooks/check_python_exe.py` | Bash 里裸调 `python`（WindowsApps 别名桩，退出码 49） |

改 hook 时注意：阻断消息要写清楚「哪里错了、正确写法是什么」，模型拿到 stderr 就能直接改，
不用再试错。`check_sql.py` 的表结构缓存落在 `var/schema/{env}/`，12 小时过期。

### 技能 frontmatter

现在只有 `name` + `description`。可用字段：

| 字段 | 作用 |
|---|---|
| `name` | 技能名，同时是斜杠命令 `/名` |
| `description` | 决定模型什么时候自动读它，写清触发场景 |
| `allowed-tools` | **预批准**（调用期间免权限提示），不是限制；写成 `Read, Grep, Bash(git:*)` 这类逗号串 |
| `disallowed-tools` | **真正的限制**：技能生效期间把工具从模型视野里移除 |
| `model` | 指定执行模型 |
| `effort` | 指定推理档位 |
| `disable-model-invocation` | 模型不自动触发，只能用户手打 `/名`。**本仓库的 `/dev` `/ops` 没开**：工作台那边要靠模型按意图自动路由，关了就只剩手打 |
| `user-invocable` | 设 `false` 时不出现在 `/` 列表，只能由模型触发 |
| `when_to_use` | 补充自动触发场景，比 description 更长 |
| `argument-hint` | `/名` 后面的参数提示 |
| `paths` | 只在匹配的文件路径下生效 |

改完技能描述后确认它进了模型的技能列表：`.claude/settings.json` 的 `skillOverrides` 按名字覆盖，取值 `on` / `name-only` / `user-invocable-only` / `off`，可以临时关掉或只留名字来验证。

frontmatter 只认上表那几项。`version` `framework` `alwaysApply` `agent_created` `source` `license` 是旧 `.agents/` 格式的键，Claude Code 不读 —— `alwaysApply` 尤其别当成"总是生效"。写进技能里的规则要能一直成立，不写版本号、日期和更新记录。

### 工作流（`.claude/workflows/*.js`）

官方工作流是**一个 `.js` 文件**，不是带 frontmatter 的 markdown。结构：

```js
export const meta = {
  name: 'dev-flow',                       // 必填，纯字面量，必须是文件第一条语句
  description: '一句话，显示在权限框里',    // 必填
  whenToUse: '什么时候用它',                // 可选
  phases: [{ title: '阶段一', detail: '…' }], // 可选，要和正文 phase() 对得上
}
phase('阶段一')
const r = await agent('交给子代理的提示词', { schema: {...} })
return r
```

- 正文是普通 JS，可用 `agent()` `parallel()` `pipeline()` `phase()` `log()` `budget` `args`；**不能 import**，也没有文件系统权限，读写都交给子代理。
- 保存后以 `/工作流名` 出现，也能被模型按 `description` 自动挑中，还能用 Workflow 工具按名调用。
- **工作流和技能共用 `/` 命名空间**：同名的技能和工作流谁生效取决于加载顺序，属于不确定行为。所以本仓库的工作流统一加 `-flow` 后缀（`dev-flow`、`ops-flow`），避开 `dev`、`ops` 两个技能名。
- 开关：`enableWorkflows` / `disableWorkflows` / `workflowSizeGuideline`（`small` <5、`medium` <10 默认、`large` <50）。本机默认开。
- 子代理一律以 `acceptEdits` 跑：改文件不弹框，`Bash`、MCP 仍受 `permissions` 约束。

### 记忆文件写法

`CLAUDE.md` 只放**规矩和路由**：项目结构、硬性约束、技能索引表、交付物目录。
具体流程不要复制进来，写进对应技能，让 CLAUDE.md 用 `@.claude/skills/mes-db/SKILL.md` 这种形式导入，或用一句话指路。
细节多了模型会漏读，指路更可靠。

## 改完怎么验证

| 改了什么 | 怎么验 |
|---|---|
| `.mcp.json` / MCP 开关 | `claude mcp list`，八个库都在、`enabled` 生效 |
| `settings.json` | JSON 语法过；新会话 `/status` 看生效项 |
| 技能 | 新会话输入 `/名` 能调到；描述改了就看自动触发对不对 |
| 工作流 | 新会话 `/ops-flow`、`/dev-flow` 能出现在 `/` 列表；`meta.name` 与文件名不必相同，但重名会被技能挤掉 |
| hook | 触发一次，阻断时 Claude 能收到原因 |
| 记忆文件 | 新会话问一个只有新规则能答的问题 |

改完 `settings.json` 要重启会话才生效，别在同一会话里下结论。

## 禁止

- 读 `secrets/` 里的凭据进对话，不打印，不提交
- 改 `~/.claude/` 下的用户级文件，除非用户明确说「改我个人的」
- 把 `bypassPermissions`、`apiKeyHelper` 这类个人宽口径写进已提交的 `settings.json`
- 新建 `.claude/commands/`，用 skill
- 一个 MCP 里改库名或地址换库 —— 一个 MCP 只连一个库，换库换 MCP
- 改 MCP 开关时只改 `.mcp.json` 忘了改 `settings.json` 的批准列表
