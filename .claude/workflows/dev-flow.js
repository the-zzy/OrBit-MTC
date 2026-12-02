export const meta = {
  name: 'dev-flow',
  description: 'MES 开发编排：按 /dev 技能派活 → 并行抽红线 → 出方案 → 单代理实施 → 双视角评审',
  whenToUse:
    '用户要做开发交付（建表、看板、对外 API、标签、梳理后改造）且要动的环节不止一处时用。一次只改一个文件的小活直接按 /dev 技能做。',
  phases: [
    { title: '分派', detail: '定 MCP、功能名、要读哪几份技能' },
    { title: '抽规则', detail: '每份技能一个子代理，只抽红线与验收点' },
    { title: '方案', detail: '汇总成实施计划，卡住就先停' },
    { title: '实施', detail: '单代理写交付物' },
    { title: '评审', detail: '红线视角 + 可执行视角，独立挑错' },
  ],
}

// 查询红线对所有子代理生效：全局 rule 不保证被继承，提示词里显式带上。
const SQL_GUARD =
  '执行任何 MES/WMS SELECT 前，先读并遵守 .claude/rules/sql-query-safety.md（全局红线）；判定流程见 .claude/skills/sql-query-safety/SKILL.md。'

const DISPATCH = {
  type: 'object',
  properties: {
    mcp: { type: 'string' },
    plant: { type: 'string' },
    featureName: { type: 'string', description: 'tasks/ 下的功能英文名，kebab-case' },
    category: { type: 'string', description: 'tasks 下的类别，通常是 dev' },
    skills: {
      type: 'array',
      items: {
        type: 'string',
        enum: [
          'mes-db',
          'sql-query-safety',
          'mes-meta-query',
          'dev-create-table',
          'dev-kanban-echart',
          'dev-api-interface',
          'dev-label-mrt',
          'dev-utils-toolkit',
          'dev-frontend-design',
          'dev-static-txn',
          'dev-report-metadata',
          'dev-standard-metadata',
          'dev-mobile-txn',
          'dev-plugin',
          'output-path-convention',
          'stored-procedure-rules',
          'ops-metadata-survey',
          'ops-query-metadata-survey',
          'ops-static-txn-survey',
          'ops-mobile-txn-survey',
        ],
      },
      description: '按 dev 技能表点名的技能 id，按先后顺序，最多 6 个',
    },
    deliverables: { type: 'array', items: { type: 'string' }, description: '预期产出文件名' },
    blockingQuestions: { type: 'array', items: { type: 'string' } },
  },
  required: ['mcp', 'featureName', 'skills'],
}

const RULES = {
  type: 'object',
  properties: {
    skill: { type: 'string' },
    mustDo: { type: 'array', items: { type: 'string' } },
    mustNot: { type: 'array', items: { type: 'string' } },
    gates: { type: 'array', items: { type: 'string' }, description: '交付前必须跑通的检查' },
    outputPaths: { type: 'array', items: { type: 'string' } },
  },
  required: ['skill', 'mustDo', 'mustNot', 'gates'],
}

const request =
  typeof args === 'string' ? args : args && typeof args.request === 'string' ? args.request : ''

if (!request.trim()) {
  return { stopped: '没有拿到需求。调用时传 args: { request: "用户原话" }。' }
}

phase('分派')

const dispatch = await agent(
  `你在 OrBit MES 仓库里做开发派活。用户需求：

${request}

先读 .claude/skills/dev/SKILL.md 的「按意图点名」表，再读 .claude/skills/mes-db/SKILL.md 定库（开发默认测试库，用户明说正式就照用户）。
然后回结构化结果：
- mcp：mes-db 里的 MCP 名
- plant：工作台工厂 id
- featureName：tasks/ 下的功能英文名，kebab-case
- skills：要读的技能 id，按 dev 表顺序，最多 6 个
- deliverables：预期产出文件名
- blockingQuestions：工厂、系统、环境、功能边界任一项定不下来时写在这里

不要写文件，不要查业务数据。
${SQL_GUARD}`,
  { label: 'dev:dispatch', schema: DISPATCH },
)

if (!dispatch) return { stopped: '派活没有结果，子代理未返回。' }

const dispatchQuestions = dispatch.blockingQuestions || []
if (dispatchQuestions.length > 0) {
  return { stopped: '需求不够，先问用户', dispatch, questions: dispatchQuestions }
}

const KNOWN = new Set([
  'mes-db',
  'sql-query-safety',
  'mes-meta-query',
  'dev-create-table',
  'dev-kanban-echart',
  'dev-api-interface',
  'dev-label-mrt',
  'dev-utils-toolkit',
  'dev-frontend-design',
  'dev-static-txn',
  'dev-report-metadata',
  'dev-standard-metadata',
  'dev-mobile-txn',
  'dev-plugin',
  'output-path-convention',
  'stored-procedure-rules',
  'ops-metadata-survey',
  'ops-query-metadata-survey',
  'ops-static-txn-survey',
  'ops-mobile-txn-survey',
])

const skillIds = (dispatch.skills || []).filter((id) => KNOWN.has(id)).slice(0, 6)
if (skillIds.length === 0) {
  return { stopped: '派活没点出任何技能，先确认这是不是 /dev 的活。', dispatch }
}
log(`派活：${dispatch.mcp} / ${skillIds.join(' + ')}`)

const rules = await parallel(
  skillIds.map((id) => () =>
    agent(
      `只读 .claude/skills/${id}/SKILL.md（需要时再读它自己的 references/ 或 assets/），把交付时必须遵守的东西抽出来。

不要复述流程，只抽四类：
- mustDo：缺了就算错的强制步骤（例如必须带流程图、必须原子替换、必须 UTF-8）
- mustNot：红线（例如显式事务、DROP+CREATE、跳过验收、把测试库当正式库）
- gates：交付前跑得出来的检查（脚本命令、返回码、判据）
- outputPaths：这份技能规定的交付路径

原文里的检查脚本、返回码、字段条数这类可判定的数字要原样抄进 gates，不要概括。
${SQL_GUARD}`,
      { label: `rules:${id}`, phase: '抽规则', schema: RULES, effort: 'low' },
    ),
  ),
)

const collected = rules.filter(Boolean)
log(`抽到 ${collected.length} 份技能规则`)

phase('方案')

const plan = await agent(
  `给下面这个需求出一份实施计划。仓库根就是工作目录。

需求：${request}
定库：${dispatch.mcp}；工厂：${dispatch.plant}；功能目录：tasks/${dispatch.mcp}/${dispatch.category || 'dev'}/${dispatch.featureName}/
预期产出：${(dispatch.deliverables || []).join('、') || '(按技能规定)'}
技能规则：
${JSON.stringify(collected, null, 2)}

要求：
- 按顺序列出步骤，每步写清楚动哪个文件、依据哪条规则。
- 标出需要用户拍板的地方（列设计、接口参数、版式选型）。
- 写清最后要跑哪些 gates。
- 如果需求本身缺少关键信息（表名、插件命令、字段清单、接口形态），把它放进「待确认」，不要自己编一套。
${SQL_GUARD}
回一份 Markdown 计划。`,
  { label: 'dev:plan', phase: '方案' },
)

const planText = String(plan || '')
const needsConfirm = /待确认|需要确认|待定/.test(planText)

if (needsConfirm) {
  log('计划里有待确认项，停在方案阶段')
  return { dispatch, rules: collected, plan: planText, stopped: '计划有需要用户拍板的项，确认后再实施' }
}

phase('实施')

const implemented = await agent(
  `按下面这份计划实施。仓库根就是工作目录。

计划：
${planText}

技能规则（红线，必须遵守）：
${JSON.stringify(collected, null, 2)}

做法：
- 改文件用 Read/Edit/Write，多个文件可以一起改，但不要越出 tasks/${dispatch.mcp}/ 和技能允许的目录。
- 不读 secrets/ 里的任何内容。
- 不要执行命令，也不要跑 gates；把每步要跑的命令（含前端构建）按顺序列出来，由主会话执行。
- Python 命令一律写 .venv/Scripts/python.exe -I；系统 python 是别名桩，退出码 49。
- ${SQL_GUARD}
返回：改了哪些文件、按顺序要跑的命令、还有什么没做完。`,
  { label: 'dev:implement', phase: '实施' },
)

const lenses = [
  {
    key: 'rules',
    prompt: `以红线审查者的身份检查这次交付。只挑错，不改文件。
对照这些规则逐条核，找出违反或遗漏：
${JSON.stringify(collected, null, 2)}
另外看：交付路径对不对、文件编码、是否漏跑 gate、是否把测试库当正式库。`,
  },
  {
    key: 'run',
    prompt: `以「能不能真跑通」的角度检查这次交付。只挑错，不改文件。
看：脚本能不能直接执行、路径是相对还是绝对、依赖的解释器对不对、SQL 能不能编译、可重跑性（重复执行会不会报已存在）、失败分支有没有兜底。
必要时实际跑一次只读检查，但不要写业务库。`,
  },
]

const reviews = await parallel(
  lenses.map((lens) => () =>
    agent(
      `${lens.prompt}
${SQL_GUARD}

这次实施的自述：
${implemented || '(实施代理没有返回结果)'}

输出问题清单，每条写：位置、问题、怎么改。没有问题就回「PASS」。`,
      { label: `review:${lens.key}`, phase: '评审' },
    ),
  ),
)

const findings = reviews.filter(Boolean).filter((t) => !/^PASS\b/i.test(String(t).trim()))

let fixed = null
if (findings.length > 0) {
  log(`${findings.length} 个视角有问题，交给修复代理`)
  fixed = await agent(
    `修掉评审提出的问题。仓库根就是工作目录。

评审意见：
${findings.map((f, i) => `--- 视角 ${i + 1} ---\n${f}`).join('\n\n')}

只改被点到的文件，不执行命令；需要重跑的检查列出来交主会话。
改完把每条意见标成「已修」或「不修，原因」。
${SQL_GUARD}`,
    { label: 'dev:fix', phase: '评审' },
  )
}

return {
  dispatch,
  rules: collected,
  plan: planText,
  implemented,
  findings,
  fixed,
}
