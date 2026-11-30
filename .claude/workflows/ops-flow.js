export const meta = {
  name: 'ops-flow',
  description: 'MES 运维排错编排：定库判型 → 复用旧稿或重梳 → 并行读过程 → 成稿 → 独立复核',
  whenToUse:
    '用户要排查 MES 现场问题、问某个已有功能怎么用、或要求补/重梳某个功能的 survey 时用。与 /ops 技能同源，区别是它会并行读过程并做一次独立复核。',
  phases: [
    { title: '判型', detail: '定 MCP、对象类型、旧稿时效' },
    { title: '梳理', detail: '标准拉取 + 并行读四个过程' },
    { title: '成稿', detail: '写 survey.md' },
    { title: '复核', detail: '独立核对流程图、抄写与依据' },
  ],
}

// 查询红线对所有子代理生效：全局 rule 不保证被继承，提示词里显式带上。
const SQL_GUARD =
  '执行任何 MES/WMS SELECT 前，先读并遵守 .claude/rules/sql-query-safety.md（全局红线）；判定流程见 .claude/skills/sql-query-safety/SKILL.md。'

const TRIAGE = {
  type: 'object',
  properties: {
    mcp: { type: 'string', description: 'mes-db 里的 MCP 名，例如 jiban-mes-prod' },
    plant: { type: 'string', description: '工作台用的工厂 id，例如 jiban / zongzhuang / guangyuan-mes' },
    pluginCommand: { type: 'string' },
    objectName: { type: 'string', description: 'MetadataName / MESTxnObjectName / MobileObjectName' },
    pluginType: {
      type: 'string',
      enum: ['standard-metadata', 'query-metadata', 'static-txn', 'mobile-txn', 'unknown'],
    },
    surveyPath: { type: 'string', description: '仓库相对路径，tasks/{MCP名}/flow/{名称}/survey.md' },
    surveyState: { type: 'string', enum: ['reuse', 'stale', 'missing'] },
    surveySkill: {
      type: 'string',
      enum: [
        'ops-metadata-survey',
        'ops-query-metadata-survey',
        'ops-static-txn-survey',
        'ops-mobile-txn-survey',
      ],
      description: '没旧稿时要读的梳理技能名',
    },
    reason: { type: 'string', description: '判定依据：PluginFileName、旧稿与 object.json 的修改时间对比' },
    blockingQuestions: {
      type: 'array',
      items: { type: 'string' },
      description: '工厂、系统、测试还是正式、插件命令任一项定不下来时写在这里',
    },
  },
  required: ['mcp', 'plant', 'pluginCommand', 'pluginType', 'surveyPath', 'surveyState', 'reason'],
}

const PROCEDURE_NOTE = {
  type: 'object',
  properties: {
    role: { type: 'string' },
    procedureName: { type: 'string' },
    entryCondition: { type: 'string', description: '人要先满足什么条件才走得下去' },
    sees: { type: 'string', description: '看得到哪些数据、受什么过滤' },
    writes: { type: 'string', description: '点下去写成什么；只读就写「无写操作」' },
    rejects: { type: 'string', description: '什么情况被拒绝、提示什么' },
    unclear: { type: 'array', items: { type: 'string' } },
  },
  required: ['role', 'entryCondition', 'sees', 'writes'],
}

phase('判型')

const survey = await agent(
  `你在 OrBit MES 仓库里做运维判型。工作目录就是仓库根。

先读这三份技能，再动手：
- .claude/skills/ops/SKILL.md（流程、旧稿时效、按角色答复）
- .claude/skills/mes-db/SKILL.md（MCP 名与默认环境：运维默认正式库）
- .claude/skills/mes-meta-query/SKILL.md（工具 scripts/query_meta.ps1）

任务：
1. 从用户请求里取出工厂、系统（MES/WMS）、测试还是正式、插件命令或功能名。运维支线默认正式库。
2. 用插件命令查 PluginFileName 定类型，不要按命令名猜。命令：
   .venv/Scripts/python.exe 不行就用 powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 -Env {MCP名} -Action plugin -Key {插件命令}
   只记得中文名时用 -Action search。
3. 按 ops 技能的表算出 survey.md 路径，用 Glob/Bash 看它存不存在；存在就把它和 library/{plant}/{命令}/object.json 及它引用的 .sql 的修改时间比一下，object.json 更新就是 stale。
4. blockingQuestions 只放真正卡住的项：工厂/系统/环境/插件命令里任一项没把握，或 PluginFileName 对不上四类。

不要查业务数据，不要写文件。只回结构化结果。
${SQL_GUARD}`,
  { label: 'ops:triage', schema: TRIAGE },
)

if (!survey) {
  return { stopped: '判型没有结果，子代理未返回。请重跑或改用手工流程。' }
}

const surveyQuestions = survey.blockingQuestions || []

if (survey.pluginType === 'unknown' || surveyQuestions.length > 0) {
  log('判型卡住，停下来问用户')
  return {
    stopped: '判型不完整，需要用户补充信息后再继续',
    triage: survey,
    questions: surveyQuestions,
  }
}

log(`判型：${survey.mcp} / ${survey.pluginType} / 旧稿 ${survey.surveyState}`)

if (survey.surveyState !== 'reuse' && !survey.surveySkill) {
  return {
    stopped: '判型没给出 surveySkill，无法确定读哪份梳理技能',
    triage: survey,
  }
}

const audience =
  '答复分档：管理员给结论 + 现场人工步骤 + 证据 + 验证 SQL；普通用户只给结论和现场人工步骤，不给写库、不给执行动作、不出现测试库。判断不了对方身份就问一句。'

// 旧稿可用：直接读稿回答，不重梳
if (survey.surveyState === 'reuse') {
  const answer = await agent(
    `读 ${survey.surveyPath}，回答用户的问题。不要重新查库、不要重画流程图。
结论要落到「问题出在哪、为什么」，再给现场人工操作步骤和证据（引用稿子里的按钮名、字段名、失败条件）。
不知道的照实说，不要猜。${audience}
${SQL_GUARD}
最后返回一段可以直接发给用户的中文答复。`,
    { label: 'ops:reuse', phase: '复核' },
  )
  return { triage: survey, mode: 'reuse', answer }
}

// 需要梳理：先标准拉取（写 object.json，必须单线），再并行读过程
const pulled = await agent(
  `按 .claude/skills/ops/SKILL.md 第 4 节「页面和取数都是标准的」做标准拉取。

1. 工作台没起来先跑 scripts/start-workbench.ps1，确认 127.0.0.1:8765 与 127.0.0.1:3000 都在监听。
2. 打开 http://127.0.0.1:3000/functions/${survey.plant}/${survey.pluginCommand}，按页签点「拉取当前页」。
   接口依次是 POST /api/functions/${survey.plant}/${survey.pluginCommand}/pull/table、
   /pull/procedure/{MainView|TreeView|SaveData|DeleteView}、/pull/style、/pull/valuelists。
   pluginType 是 static-txn 或 mobile-txn 时没有 Table/DataObject，只拉 style、valuelists、meta。
3. 结果落在 library/${survey.plant}/${survey.pluginCommand}/object.json 和它引用的 .sql。
4. 这套库没有这一页（测试库常见）就退回 .claude/skills/${survey.surveySkill}/SKILL.md 里的 SQL，用该 MCP 的 query/procedure，并在后续稿子里注明「没走标准拉取」。

这一阶段只允许写 library/ 下的拉取结果，不要写 tasks/。返回：拿到了哪几个页签、哪些过程文件名、哪一步失败及原因。
${SQL_GUARD}`,
  { label: 'ops:pull', phase: '梳理' },
)

const folder = `library/${survey.plant}/${survey.pluginCommand}`

const readRoles = await parallel(
  ['MainView', 'TreeView', 'SaveData', 'DeleteView'].map((role) => () =>
    agent(
      `读 ${folder} 里 object.json 记录的 ${role} 过程（对应 .sql 文件），只抓四件事，不要贴代码：
1. 人要先满足什么条件才走得下去（必填、前置状态、权限码）；
2. 列表/详情看得到什么，受什么过滤（按工厂、按用户、按状态）；
3. 点下去写成什么（哪张表、哪些字段、成功返回什么）；
4. 什么情况被拒绝，提示长什么样。
过程不存在或为空就回 role 加一句「本页没有这个过程」，不要编。
${SQL_GUARD}`,
      { label: `ops:read:${role}`, phase: '梳理', schema: PROCEDURE_NOTE, effort: 'low' },
    ),
  ),
)

const notes = readRoles.filter(Boolean)
log(`读到 ${notes.length} 个过程`)

const written = await agent(
  `按 .claude/skills/${survey.surveySkill}/SKILL.md 的「写成使用说明」模板，写 ${survey.surveyPath}。

已知：
- 库 ${survey.mcp}，插件 ${survey.pluginCommand}，类型 ${survey.pluginType}，对象 ${survey.objectName || '(见 object.json)'}
- 拉取情况：${pulled}
- 四个过程的要点：
${JSON.stringify(notes, null, 2)}

硬要求：
- 必须有一张 mermaid 流程图，节点写界面上的叫法，不写过程名；没有的步骤不要画。
- 字段、按钮、表结构以 object.json 为准，不要另抄一份字段表。
- 说不清的放最后一节，不猜。
- 写完后把你的做法回一句话：写了哪几节、流程图节点是什么。
${SQL_GUARD}`,
  { label: 'ops:write', phase: '成稿' },
)

const review = await agent(
  `独立复核 ${survey.surveyPath}。不要重写，只挑错。

逐条核对：
1. 有没有一张 mermaid 流程图？节点是不是界面叫法（出现 xxxDoMethod、xxxSaveData 这类过程名就是错）？
2. 有没有把 object.json 的字段表、按钮表整段抄进来？（抄了就是错，应只写分析）
3. 「怎么用」里每条结论，能不能在 object.json 或过程里找到依据？找不到的列出来。
4. 有没有把测试库的界面当成正式库写？
5. 产线人员照着做，会不会卡在某一步没有说明？

返回问题清单（每条：位置 + 问题 + 改成什么）。没有问题时回「PASS」。
${SQL_GUARD}`,
  { label: 'ops:review', phase: '复核' },
)

return {
  triage: survey,
  mode: 'survey',
  notes,
  written,
  review,
  audienceRule: audience,
}
