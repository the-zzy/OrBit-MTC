# Skill 工作流（五步主线）

按实际 SKILL.md、脚本和服务端代码整理。每步标出负责的 skill、脚本、产物。

主线五步：**分流 → 定库判型 → 逻辑梳理 → 处理与回复 → 归档**。

同一套步骤有两个可执行入口：技能 `/ops` `/dev`（一次会话里按表逐份读），或编排脚本 `/ops-flow` `/dev-flow`（`.claude/workflows/*.js`，拆给多个子代理并行跑）。两者规则同源，脚本版多一步独立复核，代价是多花 token。

---

## 第 1 步　分流：ops 还是 dev

| 判据 | 走向 |
|---|---|
| 报错排查、现场异常、查现有功能怎么用、问数据 | **ops** |
| 建表、改过程、做看板、对接 API、写标签、改页面 | **dev** |
| 两边都像，或看不出来 | **直接问用户**，不要两边一起做 |

- 入口 skill：`ops`（`.claude/skills/ops/SKILL.md`）/ `dev`（`.claude/skills/dev/SKILL.md`）
- 分流原则写在 `super-agent/guide.md`
- 入口 skill 只做三件事：定流程、点名下一份技能、禁止越界。规范细节交给被点的 skill

## 第 2 步　定库 + 判型（两处不清楚都直接问）

### 2.1 定库 —— skill：`mes-db`

| 环节 | 规则 |
|---|---|
| 工厂 + MES/WMS | 没写系统按 MES；只有仓储写 WMS |
| 测试 / 正式 | **ops 支线以正式环境为准**（现场问题发生在正式库）。工作台非管理员账号本来就只下发 `-prod` 环境 |
| 账号 | 默认 `AIAssistant`；数码 MES 正式用 `zhuozy` |
| 可用动作 | 按 mes-db 表：`query` / `procedure` / `execute`，表里没有就没有 |
| 换库 | 换 MCP，不在参数里改地址或库名 |

**不清楚就问**：工厂、系统、测试还是正式，任一项没把握就问用户。

⚠️ 与 `sql-query-safety` 第五条的平衡：正式库只跑**已在测试库验证过**的语句；正式库多数只有 `query`/`procedure`，`execute` 会写库且须先确认目标库。

### 2.2 判型 —— skill：`mes-meta-query` + `scripts/query_meta.ps1`

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env {MCP名} -Action plugin -Key {插件命令}
```

看 `PluginFileName`，不按命令名猜。对应关系以 `.claude/skills/mes-meta-query/SKILL.md`「先定对象类型」为准，下表只是地图。

**插件查找只有标准插件这一条路**：

- 只查标准插件 `SysPlugIn`。标准插件占绝大多数，排查不需要 OrDroid 插件，别顺手把 `OrDroidPlugin` 也拉一遍。
- **查不到就是没有**：返回 `found=false` 就直接回「库里没有这个插件」，不要改写成 `%关键词%` 去各张表扩展搜一遍（`SysPlugIn`、`SysMetadata`、`MobileObject`、`MESTxnObject`、`SysObject`、存储过程……）。扩展搜是用户只记得中文名、主动要「找功能」时的事，用 `-Action search`。
- PDA 端功能走 `-Action mobile -Key 命令`；`OrDroidPlugin` 只在开发 PDA 页面时才直接查。

| PluginFileName | 类型 | 运维 | 开发 |
|---|---|---|---|
| `Plugin Standard.dll` | 标准元对象 | `ops-metadata-survey` | `dev-standard-metadata` |
| `Plugin Query.dll` | 查询元对象 | `ops-query-metadata-survey` | `dev-report-metadata` |
| `PluginMESStaticTxn.dll` | 静态事务对象 | `ops-static-txn-survey` | `dev-static-txn` |
| `PluginMESMobile.dll` | 移动事务对象 | `ops-mobile-txn-survey` | `dev-mobile-txn` |
| `Plugin Workflow.dll` | 工作流对象 | 无对应技能，停并说明 | 无对应技能，停并说明 |

**不清楚就问**：插件命令、元对象名、界面名一个都没有，或 `PluginFileName` 对不上四类 → 停下问用户，不硬套。

坑：`KDYN`（PC 标准元「国外CKD订单」）与 `CKDYN`（PDA 移动事务「CKD装箱扫描(越南)」）只差一个字母，取错 `-Action` 返回空不是环境问题。

### 2.3 查库关卡 —— skill：`sql-query-safety`

**任何查库动作都要过它**：哪个支线、哪套库、哪条语句都一样。它是独立连库的那一层 —— 环境由 `mes-db` 按支线选定（ops 正式 / dev 测试），它只判定这条语句能不能跑、怎么跑。

任何业务表 `SELECT` 前必读，横切所有步骤：

1. 先查规模（`sys.partitions` 行数 + `sys.allocation_units` 体积），不扫数据
2. 分级：P0（≥1 亿行或 ≥20 GB）禁止直查，须逐条授权；P1 须有可走索引的过滤；P2 禁 `%...%`、`TOP` 必带 `ORDER BY`
3. P0 13 张表：`DataChainAssembly` `DataChain` `DataChainMove` `Lot` `TestResultItem` `WriteDataTest` `TestResultSub` `MOItemLot` `material_poolHistory` `LotFirstMove` `Interface_CallAPIServiceLog` `T_Download_Log` `xml_Test`
4. 红线：禁前导通配符、`TOP` 必带 `ORDER BY`、P0/P1 禁 `SELECT *`、字面量类型与列一致
5. 正式库先 `SET SHOWPLAN_XML ON` 看估计计划；跨库 `OPENQUERY` 列名唯一、先聚合、条件写远端、中文别名不进 `ORDER BY`

## 第 3 步　逻辑梳理（先看现有梳理和梳理时间）

### 3.1 旧稿与时效判据

旧稿路径：`tasks/{MCP名}/flow/{PluginCommand 或 MetadataName}/survey.md`

**过时判据**（按顺序判）：

| 判据 | 结论 |
|---|---|
| 用户明确说配置变了、要求重梳 | 必重梳 |
| 旧稿写着某处「说不清」，这次能补上 | 只补那一处，其余不动 |
| `library/{plant}/{命令}/object.json` 或它引用的过程 `.sql` 的修改时间 **晚于** survey.md | 配置可能已变 → 重新拉取核对后再答 |
| `library/` 缓存不存在或比 survey.md 旧 | 旧稿可用，直接用 |
| 旧稿不存在 | 第一次梳理，进入 3.2 |

`library/{plant}/{命令}/object.json` 是工作台拉取下来的当前配置，它比 survey 新，就说明库里的配置动过而稿子没跟上。

### 3.2 第一次梳理 —— skill：`ops-metadata-survey` / `ops-query-metadata-survey` / `ops-static-txn-survey` / `ops-mobile-txn-survey`

**取数分叉**

正式库（ops 主路）→ 工作台标准拉取：

```powershell
scripts/start-workbench.ps1
```

页面 `http://127.0.0.1:3000/functions/{plant}/{命令}` → 点「拉取当前页」→ 结果落在 `library/{plant}/{命令}/object.json` 及其引用的 SQL。

| 类型 | 固定页签 |
|---|---|
| 标准元对象、查询元对象 | Table 表结构、DataObject 数据对象（MainView/TreeView/SaveData/DeleteView）、PageStyle 页面样式、ValueList 值列表、MetaMethod 元对象方法 |
| 静态事务、移动事务 | PageStyle、ValueList、MetaMethod |

标准拉取没有这一页（测试库、或该页缺失）→ 退回 survey skill 里的 SQL，用该 MCP 的 `query` 和 `procedure`，并在稿子里注明「没走标准拉取」。不要把正式页当成测试库界面。

**分析**

- 读过程：`SQLDoMethod`、`SubQuerySQLMethod`、非空的 `MainView` / `MainSave` / `MainDelete`
- 抓：参数必填与默认值、取数表与过滤条件、返回列含义、权限码与服务器限制、有无写操作
- 过程很长时只读参数段、`FROM`/`JOIN`、`WHERE`、最后的 `SELECT`
- 字段、按钮、表结构以工作台和 `object.json` 为准，survey 不另抄一份

**画流程图**：一张 mermaid，只画用户界面上的动作，节点写界面叫法不写过程名

打开 → （`IsRunObjectScript` 为真或 `ObjectScript` 非空则先跑页面脚本）→ 按字段组顺序填条件 → 点查询或回车 → 看结果（合计、合并显示、自动子查询写在结果节点）→ 打印入口单独节点 → 查询+维护页接列表/详情/保存/删除。

## 第 4 步　处理问题、给方案、按用户类型回复

### 4.1 答案的组成

1. **结论**：问题出在哪、为什么（用 survey 的流程图和要点）
2. **人工操作步骤**：现场怎么操作、点哪个按钮、报什么错
3. **证据**：查询结果、过程片段、配置值

ops 支线的「解决方案」= 排查结论 + 人工操作建议 + 临时证据。

**边界**：改对象、改过程、建表、做看板 → 属于 dev 支线，ops 不越界做（`ops` 的禁止条款）。用户要在 ops 里改，得明确另起 `/dev`。

### 4.2 按用户类型给不同回复

工作台有管理员 / 普通用户两种角色，服务端已经把角色写进提示词（`server/app.py`）：

| | 管理员 | 普通用户 |
|---|---|---|
| 能看到的库 | 正式 + 测试 | **只有正式**（`-prod`），测试环境连名字都不下发 |
| 能调的助手 | 对话和计划都能用 | 只能用计划模式提交需求：基板、总装、光元 WMS、光元 MES。按 ops 判断可行性，问清后汇总给管理员 |
| 回复里给什么 | 结论 + 操作步骤 + 验证用 SQL/脚本 + 测试库验证路径 | 结论 + 现场人工操作步骤；不给写库/执行动作，不出现测试库 |
| 过程改动 | 可给改法与回滚脚本（属 dev 支线） | 只说「需要 IT 改」 |

### 4.3 临时证据

本次排错的现场证据放 `tasks/{MCP名}/ops/{简短英文主题}/`，不把整份功能逻辑抄一遍。

## 第 5 步　归档

| 支线 | 归档位置 | 内容 |
|---|---|---|
| ops | `tasks/{MCP名}/flow/{PluginCommand 或 MetadataName}/survey.md` | 功能梳理：中文名、库/插件/对象、用来干什么、怎么打开、页面怎么用、**流程（mermaid）**、每个字段组一节（查询条件表、按钮表、结果）、查询+维护页（仅有）、说不清的 |
| ops | `tasks/{MCP名}/ops/{简短英文主题}/` | 本次排错的临时证据 |
| dev | `tasks/{库}/{类别}/{功能英文名}/` | 交付物，并在 `tasks/README.md`「当前任务」加一行 |

survey 规则：一张流程图；一个字段组一节，不同组的条件和按钮不混表；共用同一过程的入口合并说明但入口名都列；看不懂的放最后，不猜。

---

## 全流程图

```mermaid
flowchart TD
  U["用户提问"] --> S1{"第1步 分流<br/>ops 还是 dev？"}
  S1 -->|看不出来| ASK["直接问用户"]
  ASK --> S1
  S1 -->|ops| S2["第2步 定库<br/>mes-db：正式环境为主，不清楚就问"]
  S1 -->|dev| DEVP["dev：mes-db 定库（默认测试）"]
  S2 --> SAFE["查库关卡 sql-query-safety<br/>任何查库动作都过这里<br/>查规模 → P0/P1/P2 → 红线"]
  DEVP --> DEVS["查库关卡 sql-query-safety<br/>同一关卡"]
  SAFE --> META["第2步 判型<br/>mes-meta-query + query_meta.ps1<br/>看 PluginFileName，对不上就问"]
  META --> SW{"四类之一？"}
  SW -->|Plugin Standard.dll| SK1["ops-metadata-survey"]
  SW -->|Plugin Query.dll| SK2["ops-query-metadata-survey"]
  SW -->|PluginMESStaticTxn.dll| SK3["ops-static-txn-survey"]
  SW -->|PluginMESMobile.dll| SK4["ops-mobile-txn-survey"]
  SW -->|对不上| STOP["停：问用户，不硬套"]
  SK1 --> OLD
  SK2 --> OLD
  SK3 --> OLD
  SK4 --> OLD
  OLD{"第3步 旧稿与时效<br/>object.json 比 survey 新？"}
  OLD -->|旧稿可用| REUSE["直接用旧稿<br/>流程图 + 要点"]
  OLD -->|配置变过| PULL["取数分叉<br/>正式库＝工作台标准拉取 object.json<br/>测试库＝退回 MCP SQL 并注明"]
  OLD -->|没有旧稿| PULL
  PULL -.->|"业务表样例取数再过一次"| SAFE
  PULL --> SURVEY["写 survey.md<br/>必带一张 mermaid 页面流程图"]
  SURVEY --> ANS["第4步 结论 + 人工操作步骤 + 证据"]
  REUSE --> ANS
  ANS --> WHO{"用户是管理员？"}
  WHO -->|管理员| ANSADM["加验证 SQL/脚本、测试库验证路径"]
  WHO -->|普通用户| ANSUSR["只给结论和现场操作步骤<br/>不给写库/执行动作"]
  ANSADM --> ARC
  ANSUSR --> ARC
  ARC["第5步 归档<br/>tasks/{MCP}/flow/…/survey.md<br/>tasks/{MCP}/ops/{主题}/"]
  ANS -->|"要改过程/建表/看板"| DEV["停：ops 不跨支<br/>另起 /dev"]
  DEVS --> DEVP2["按意图点名 dev-* → 交付写<br/>tasks/{库}/{类别}/{功能}/<br/>+ tasks/README.md 加一行"]
```

## 依赖图（技能之间的点名）

```text
dev       → mes-db sql-query-safety mes-meta-query dev-create-table ops-*-survey(4)
            dev-kanban-echart dev-api-interface dev-label-mrt dev-utils-toolkit dev-frontend-design
            dev-static-txn dev-report-metadata dev-standard-metadata dev-mobile-txn dev-plugin
ops       → mes-db sql-query-safety mes-meta-query ops-*-survey(4)
mes-db    → mes-meta-query sql-query-safety
sql-query-safety → mes-db
mes-meta-query   → mes-db
ops-*-survey(4)  → mes-db ops
dev-create-table → mes-db
dev-kanban-echart → mes-db
dev-api-interface → dev-kanban-echart output-path-convention stored-procedure-rules dev-create-table
dev-label-mrt     → mes-db ops-query-metadata-survey dev-create-table
dev-static-txn    → mes-db sql-query-safety mes-meta-query ops-static-txn-survey
                    dev-create-table stored-procedure-rules output-path-convention
dev-report-metadata → mes-db stored-procedure-rules output-path-convention ops-query-metadata-survey
dev-standard-metadata → mes-db dev-create-table dev-report-metadata stored-procedure-rules
                       ops-metadata-survey output-path-convention
dev-mobile-txn    → mes-db dev-static-txn dev-report-metadata stored-procedure-rules
                    ops-mobile-txn-survey output-path-convention dev-plugin
dev-plugin        → mes-db mes-meta-query dev-standard-metadata dev-report-metadata
                    dev-static-txn dev-mobile-txn output-path-convention
```

`mes-db` / `sql-query-safety` / `mes-meta-query` 互相引用成环，工作台把这三份归为「先读」层；入口的判据是点名达到 6 份以上，所以 `dev` 和 `ops` 落在「入口」列。

## 运行环境差异（会咬人）

浏览器里的助手走 `/api/agent/run`，每回合起一个无头 `claude`。`agent/runner.py` 给的 allowedTools 是 `Read` `Grep` `Glob` `TodoWrite` 加各 MCP 的 `query` `procedure` `list_tables` `describe_table`，`Bash` 被禁。于是：

- `scripts/query_meta.ps1` 调不到 → 判类型只能用 MCP `query` 查 `SysPlugIn`
- 工作台标准拉取接口调不到 → 走测试库那套 SQL
- plan 模式只读，没有 `Write` → 写不出 survey.md
- `/ops-flow`、`/dev-flow` 跑不了：Workflow 工具不在 allowedTools 里，拿不到 `Bash` 也起不了子代理。工作台里只能按技能手工走

完整梳理只在 VSCode / 终端跑；工作台里做得到的是查库 + 读旧稿 + 回答。

## 已写进 skill 文件的约定

1. `mes-db`：默认环境按支线分 —— `/ops` 运维排错默认**正式**，`/dev` 开发功能默认**测试**
2. `ops`：运维只查正式环境；工厂/系统/环境没把握就问
3. `ops`：旧稿时效判据 —— `library/{plant}/{命令}/object.json` 及其引用的过程 `.sql` 比 `survey.md` 新就重新拉取核对
4. `ops`：按用户身份给回复 —— 普通用户只给结论和现场操作步骤，管理员可加验证 SQL 和测试库路径
5. `sql-query-safety`：写明它是**查库关卡**，任何查库动作都要过它；环境由 `mes-db` 按支线定（ops 正式 / dev 测试），本技能只判定语句能不能跑、怎么跑
