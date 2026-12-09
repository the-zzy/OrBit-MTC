---
name: ops
description: >-
  运维调度。用户输入 /ops 时使用。流程：定库 → 判类型 → 有 survey 就复用，没有才解析（含流程图）。
  不做功能开发，不新建表、元对象、看板、API、标签。
---

# 运维调度

用户说了 `/ops`，这一轮只做运维。不建功能，不转去开发技能。

本技能只定流程和点名下一份技能。解析细节以对应梳理技能为准。

要一次跑完整条链（判型 → 复用或重梳 → 成稿 → 独立复核 → 按角色分档答复）时用 `/ops-flow`（`.claude/workflows/ops-flow.js`）。单点问题直接按下面六节做。

## 流程

```text
定库 → 判类型 → 已有 survey.md？
              ├─ 有 → 直接读，不重解析
              └─ 没有 → 读对应梳理技能，第一次写出流程图 + 要点
```

读过程按 `ops-proc-read` 技能：用 `scripts/proc_local.py` 取到 `var/procs/{MCP名}/`，命中就复用；先 Grep 定位行号再跳读，不整份读大过程，不批量拉全库。

### 1. 定库

先读 `.claude/skills/mes-db/SKILL.md`，选定唯一一套库。任何 `SELECT` 前再读 `.claude/skills/sql-query-safety/SKILL.md`。

**运维只查正式环境**。现场问题发生在正式库，默认正式。测试环境是开发功能用的，ops 不切测试库；只有执行写操作时，按安全技能的要求先在测试库验证语句，再到正式库跑。

工厂、系统、测试还是正式任一项没把握，直接问用户。

### 2. 判断功能类型

手上要有插件命令、功能名或界面名。都没有就问。

读 `.claude/skills/mes-meta-query/SKILL.md`，查 `PluginFileName`，不要按命令名猜：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env {MCP名} -Action plugin -Key {插件命令}
```

**插件查找只查标准插件**（`SysPlugIn`），排查不需要 OrDroid 插件。**查不到就是没有**：返回 `found=false` 就直接回「库里没有这个插件」，不要再用 `%关键词%` 去各张表扩展搜。只记得中文名、用户主动要找功能时才用 `-Action search`。

`PluginFileName` 与类型的对应只在 `mes-meta-query` 技能「先定对象类型」维护，这里不重复。拿到类型后按下表落到梳理技能：

| 类型 | survey 路径 | 运维（没有旧稿时读） | 开发（要新建或改时转 `/dev`） |
|---|---|---|---|
| 标准元对象 | `tasks/{MCP名}/flow/{MetadataName}/survey.md` | `.claude/skills/ops-metadata-survey/SKILL.md` | `.claude/skills/dev-standard-metadata/SKILL.md` |
| 查询元对象 | `tasks/{MCP名}/flow/{PluginCommand}/survey.md` | `.claude/skills/ops-query-metadata-survey/SKILL.md` | `.claude/skills/dev-report-metadata/SKILL.md` |
| 静态事务对象 | `tasks/{MCP名}/flow/{PluginCommand}/survey.md` | `.claude/skills/ops-static-txn-survey/SKILL.md` | `.claude/skills/dev-static-txn/SKILL.md` |
| 移动事务对象 | `tasks/{MCP名}/flow/{PluginCommand}/survey.md` | `.claude/skills/ops-mobile-txn-survey/SKILL.md` | `.claude/skills/dev-mobile-txn/SKILL.md` |

本技能只走「运维」那一列。开发列给用户要改对象时指过去，不在这里读、也不在这里做。

对不上这四类就停，不要硬套。`Plugin Workflow.dll` 没有对应梳理技能，直接说明。

### 3. 先复用，没有才解析

先看上表对应路径有没有 `survey.md`：

- **有**：直接读。用里面的流程图和要点回答本次问题。不要重新查库扒过程，除非用户明确说配置变了、要重梳，或旧稿写明说不清且这次能补上。
- **有时效**：比较 `library/{plant}/{命令}/object.json` 和 `library/{plant}/_procedures/` 里过程的修改时间（`index.json` 有拉取时间和库里修改时间）。它们比 `survey.md` 新，说明库里的配置动过而稿子没跟上，重新拉取核对后再答。缓存不比稿子新就直接用旧稿。
- **没有**：Read 对应梳理技能，按它的规范**第一次**写出 `survey.md`。必须有一张页面流程图，以及关键操作要点。写完再拿这份回答问题。

`survey.md` 就在这个功能目录下。下次同一功能直接读它，不要再查库重梳。

### 4. 页面和取数都是标准的

每个功能同一套页面、同一套拉取。不要按功能另写查询、另画字段表。梳理要做的是分析。

工作台没起来先跑 `scripts/start-workbench.ps1`。正式库工厂：基板 `jiban`、总装 `zongzhuang`、通信 `tongxin`、光元 MES `guangyuan-mes`、光元 WMS `guangyuan-wms`、数码 `shuma`。打开 `http://127.0.0.1:3000/functions/{plant}/{命令}`。

| 类型 | 固定页签 |
|---|---|
| 标准元对象、查询元对象 | Table 表结构、DataObject 数据对象、PageStyle 页面样式、ValueList 值列表、MetaMethod 元对象方法 |
| 静态事务、移动事务 | PageStyle、ValueList、MetaMethod |

点当前页的「拉取当前页」。结果在 `library/{plant}/{命令}/object.json` 和它引用的 SQL。分析读这份：看见什么、要满足什么、点下去写成什么、失败怎样。

| 页 | 拉取 |
|---|---|
| 表结构 | `POST /api/functions/{plant}/{命令}/pull/table` |
| 数据对象 | `POST /api/functions/{plant}/{命令}/pull/procedure/{MainView\|TreeView\|SaveData\|DeleteView}` |
| 页面样式、方法 | `POST /api/functions/{plant}/{命令}/pull/style` |
| 值列表 | `POST /api/functions/{plant}/{命令}/pull/valuelists` |

`survey.md` 只写分析：干什么、怎么用、一张流程图、说不清的。字段、按钮、表结构以工作台和 `object.json` 为准，不另抄一份。

测试库没有这一页。这时才退回对应梳理技能里的查询，并在 survey 里注明没走标准拉取。不要把正式页当成测试库的界面。

### 5. 排查说明（需要时）

现场结论、和 survey 无关的临时证据，放到：

```text
tasks/{MCP名}/ops/{简短英文主题}/
```

功能怎么用仍以 `flow/.../survey.md` 为准，不要把整份逻辑再抄一份到 `ops/`。

### 6. 回答给谁看

ops 给出的解决方案 = 结论 + 现场人工操作步骤 + 证据。改对象、改过程、建表不在这支里，用户要改就明确另起 `/dev`。

工作台有管理员和普通用户两种角色，差别在能看到哪些库：

| | 管理员 | 普通用户 |
|---|---|---|
| 能查的库 | 正式 + 测试 | 只有正式（`-prod`），测试环境不下发 |
| 能用助手 | 对话和计划都能用 | 只能用计划模式提交需求：基板、总装、光元 WMS、光元 MES。按 ops 判断可行性，问清后汇总给管理员 |

给普通用户的回复只放结论和现场人工操作步骤，不给写库或执行动作，也不出现测试库。给管理员的可以再给验证用的 SQL、脚本和测试库验证路径。

在 VSCode 或终端里没有角色区分，按对话里的用户处理；不确定对方是要自己操作还是要 IT 改，就问一句。

## 还没有、以后再补

- 固定异常目录 / 对话排错
- 结构化诊断报告模板
- 受控写库、清数维护

## 禁止

- 去做 `/dev` 那一支的事
- 已有 `survey.md` 还整份重解析（除非用户要求重梳）
- 第一次梳理不画流程图
- 未授权写库或改对象
