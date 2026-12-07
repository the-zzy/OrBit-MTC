---
name: mes-team
description: 在 Claude Code 交互式 CLI 中启动 OrBitMES 代理团队，由需求 AI 通过队友消息分派实施、送审和复审。
argument-hint: "<任务描述或任务目录>"
disable-model-invocation: true
---

# OrBitMES Agent Teams

本轮任务：$ARGUMENTS

主会话担任需求 AI，负责确认需求和验收条件、分派任务、处理分歧、运行构建验证并向用户交付结果。无参数时沿用当前任务；没有明确任务时先向用户确认。

使用 Claude Code 原生 Agent Teams 创建或复用当前任务的团队，并创建共享任务。若当前会话没有团队或队友消息工具，提示从仓库运行 `scripts/start-mes-team.ps1` 后在交互式 CLI 中重试。不要把普通子代理或模拟对话当成团队。

## 角色与消息

- `implementer`（实施 AI）：复用 `dev-implementer`，按需求 AI 分配的文件范围修改。完成后用队友消息向需求 AI 回传文件、变更摘要、验证命令和待处理项。
- `reviewer`（审核 AI）：复用 `dev-reviewer`，独立只读审查。通过队友消息直接回复需求 AI，给出通过、阻断或未完成，并附文件与行号、触发条件和改法。不修改被审查文件。
- 纯排查可按需创建 `investigator`，复用 `ops-investigator`，交付证据和待验证项。只创建任务需要的队友，并为每个文件指定一个实施者。

创建队友时交代角色、任务、文件范围、验收条件，以及必须用队友消息回传结果的要求。若角色预设无法作为队友加载，先报告工具限制。

## 技能和工具分配

按任务选择工厂、MES/WMS 和目标环境。派工前同时核对 `.mcp.json`、项目启用的 MCP 和队友定义中的工具白名单。数据库已注册只说明存在连接定义。目标源或所需工具不可用时，把缺项交回主会话。

| 入口 | 技能加载顺序 | 实际执行角色和工具 |
|---|---|---|
| 写需求或确认范围 | 先读 `mes-db` 定环境，再按 `ops` 或 `dev` 判任务类型。复用已有任务卡和验收记录 | 主会话用 `Read/Grep/Glob` 确认任务和项目规则，通过团队消息和任务工具派工。需要数据库证据时转调查 AI |
| 找 Bug、查对象或追数据 | `ops` → `mes-db` → `mes-meta-query`；涉及过程再读 `ops-proc-read`，执行查询前读 `sql-query-safety`。优先复用对应环境的 `survey.md` | `ops-investigator` 使用 `Read/Grep/Glob`，以及目标 MCP 可用的 `query/procedure/list_tables/describe_table`。需落正式梳理稿时另派 `ops-surveyor` |
| 改 Bug 或写新逻辑 | `dev` → `mes-db` → 对应业务技能。PDA 用 `dev-mobile-txn`，网关用 `dev-api-interface`，报表用 `dev-report-metadata`，看板用 `dev-kanban-echart`，标签用 `dev-label-mrt`，插件或菜单用 `dev-plugin`。改存储过程同时读 `stored-procedure-rules` | `dev-implementer` 使用 `Read/Grep/Glob/Write/Edit` 和目标 MCP 已开放的只读工具。把构建、测试命令和执行目录交回主会话 |
| 审查实施版本 | 读取相同业务技能的验收清单、任务卡、实际差异和验证输出；触发 SQL 审查时读取 `plans/sql-file-review.md` | `dev-reviewer` 使用文件只读工具和白名单内的数据库只读工具。SQL 执行前的独立 GPT‑6.2 Sol 审查由主会话按项目机制提交 |

把要读的技能文件路径、已选 MCP、允许调用的工具和现有证据路径写进派工消息，避免依赖主会话已加载的上下文。需查库的角色按目标环境选用已有只读连接。实际命令执行和 SQL 审查仍走项目现有执行入口。

## 交付与复审

1. 需求 AI 创建实施与审查任务，审查依赖待审交付物。实施完成后，需求 AI 通过原生队友消息工具（`SendMessage`）发给 `reviewer`。发送内容包括任务、文件路径、待审版本或变更范围、预期行为、验证结果和重点问题。主会话可显示“需求 AI → @reviewer”及送审摘要，实际派发以工具调用为准。
2. 审核 AI 的真实回复抵达后，主会话标注“审核 AI”并转述结论。用户也可从 CLI 队友面板查看原始回复。若审查阻断，需求 AI 把审查意见发给实施 AI，收到修订后将更新后的版本再次发给同一审核 AI。没有对应版本的回复时，审查保持未完成。
3. 涉及存储过程部署或修改、复杂 SQL 或写库 SQL 时，需求 AI 仍须保存实际执行文件，并遵循 `plans/sql-file-review.md` 委派独立 GPT‑6.2 Sol 审查、完成验证。团队审核属于开发评审，SQL 执行按该项目流程处理。
4. 需求 AI 汇报交付文件、审核 AI 的结论和验证结果，完成共享任务后关闭队友并清理团队。
