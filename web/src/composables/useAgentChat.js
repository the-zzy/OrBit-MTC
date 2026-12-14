import { computed, reactive, ref } from 'vue'

const MODE_FALLBACK = [
  { id: 'plan', label: '自动 · 计划', note: '自动处理可用的只读操作，查清事实并生成计划。' },
  { id: 'admin', label: '自动', note: '自动处理允许的操作，数据库工具只读。' },
  { id: 'dev', label: '完全权限', note: '自动批准开发工具，按项目规则执行。' },
]

// 同时最多跑几段对话。服务端也是这个数（agent/runner.py 里的信号量）。
export const MAX_CONVERSATIONS = 3

function newId() {
  return window.crypto?.randomUUID?.() || `${Date.now().toString(36)}-${Math.random().toString(36).slice(2)}`
}

// 刷新页面后还能回到上一段对话：会话号存在浏览器里，数据仍在服务器。
const SESSION_KEY = 'orbit.superagent.session'

function readSavedSession() {
  try {
    const raw = window.localStorage.getItem(SESSION_KEY)
    if (!raw) return null
    const data = JSON.parse(raw)
    if (!data || typeof data.conversationId !== 'string' || !data.conversationId) return null
    return data
  } catch {
    return null
  }
}

function writeSavedSession(data) {
  try {
    if (!data || !data.conversationId) window.localStorage.removeItem(SESSION_KEY)
    else window.localStorage.setItem(SESSION_KEY, JSON.stringify(data))
  } catch {
    /* 浏览器不让写就算了 */
  }
}

// SQL 在 IN 区已经完整显示，头部只放目标表，避免同一段 SQL 出现两次。
function sqlTarget(sql) {
  const match = String(sql || '').match(/\b(?:from|join)\s+([A-Za-z_][\w.\[\]]*)/i)
  return match ? match[1] : ''
}

function toolSummary(event) {
  const input = event.input || {}
  const name = String(event.name || '')
  if (name.endsWith('__query')) return sqlTarget(input.sql) || String(input.sql || '').replace(/\s+/g, ' ').slice(0, 60)
  if (name.endsWith('__procedure')) return String(input.name || '')
  if (name === 'Read' || name === 'Write' || name === 'Edit') return String(input.file_path || '')
  if (name === 'Grep') return `/${input.pattern || ''}/ ${input.path || ''}`
  if (name === 'Glob') return String(input.pattern || '')
  // Bash 的命令在 IN 区已经完整显示，头部只放描述，避免同一段命令出现两次。
  if (name === 'Bash') return String(input.description || '').slice(0, 140)
  return Object.keys(input).length ? JSON.stringify(input).slice(0, 140) : ''
}

function toolLabel(name) {
  return String(name || '')
    .replace(/^mcp__/, '')
    .replace('__query', ' · 查询')
    .replace('__procedure', ' · 过程')
    .replace('__execute', ' · 执行')
}

function applyEvent(event, reply, state, onPlan) {
  if (event.type === 'meta') {
    if (event.sessionId) state.sessionId = event.sessionId
    reply.model = event.model || reply.model
    if (event.traceId) reply.traceId = event.traceId
  } else if (event.type === 'thinking_start') {
    reply.timeline.push({ kind: 'thinking', text: '', ms: 0, running: true })
  } else if (event.type === 'thinking_delta') {
    const last = reply.timeline[reply.timeline.length - 1]
    if (last && last.kind === 'thinking') last.text += event.text
  } else if (event.type === 'thinking_done') {
    const last = reply.timeline[reply.timeline.length - 1]
    if (last && last.kind === 'thinking') {
      last.ms = event.ms || 0
      last.running = false
    }
  } else if (event.type === 'text') {
    const last = reply.timeline[reply.timeline.length - 1]
    if (last && last.kind === 'text') last.text += event.text
    else reply.timeline.push({ kind: 'text', text: event.text })
  } else if (event.type === 'tool') {
    const step = {
      kind: 'tool',
      id: event.id,
      name: toolLabel(event.name),
      rawName: event.name,
      input: event.input || {},
      summary: toolSummary(event),
      result: '',
      isError: false,
      running: true,
      open: ['Edit', 'MultiEdit', 'Write', 'Bash'].includes(event.name) || String(event.name).endsWith('__query'),
    }
    reply.timeline.push(step)
    reply.tools.push(step)
  } else if (event.type === 'tool_result') {
    const step = reply.tools.find((item) => item.id === event.id)
    if (step) {
      step.result = event.text || '（没有输出）'
      step.isError = !!event.isError
      step.running = false
    }
  } else if (event.type === 'plan') {
    reply.plan = event.plan || null
    onPlan?.(event.plan || null)
  } else if (event.type === 'notice') {
    reply.timeline.push({ kind: 'notice', text: event.text || '' })
  } else if (event.type === 'done') {
    if (event.sessionId) state.sessionId = event.sessionId
    if (event.traceId) reply.traceId = event.traceId
    reply.meta = {
      turns: event.turns,
      durationMs: event.durationMs,
      costUsd: event.costUsd,
      cost: event.cost || {},
      usage: event.usage || {},
      traceId: event.traceId || reply.traceId || '',
      exitCode: event.exitCode ?? null,
      stderr: event.stderr || '',
    }
    reply.tools.forEach((item) => { item.running = false })
  } else if (event.type === 'turn_status') {
    if (event.traceId) reply.traceId = event.traceId
    reply.meta = {
      ...reply.meta,
      outcome: event.outcome,
      failureMessage: event.failureMessage || '',
      archived: event.archived,
      traceId: reply.traceId,
    }
    reply.tools.forEach((item) => { item.running = false })
  } else if (event.type === 'error') {
    reply.error = event.message || '出错了'
    if (event.stderr) reply.stderr = event.stderr
    if (event.exitCode !== undefined) reply.exitCode = event.exitCode
  }
}

// 把一条 SSE 流读成事件。返回时流已经读完。
async function readEvents(response, onEvent) {
  const reader = response.body.getReader()
  const decoder = new TextDecoder()
  let buffer = ''
  for (;;) {
    const { done, value } = await reader.read()
    if (done) break
    buffer += decoder.decode(value, { stream: true })
    let cut = buffer.indexOf('\n\n')
    while (cut >= 0) {
      const chunk = buffer.slice(0, cut)
      buffer = buffer.slice(cut + 2)
      const line = chunk.split('\n').find((item) => item.startsWith('data:'))
      if (line) {
        try {
          onEvent(JSON.parse(line.slice(5).trim()))
        } catch {
          /* 跳过坏行 */
        }
      }
      cut = buffer.indexOf('\n\n')
    }
  }
}

// 一段对话一份状态。切走不掐断这一段，回来接着看。
function createState(id, mode = 'plan') {
  return reactive({
    id,
    sessionId: '',
    mode,
    source: '',
    messages: [],
    sending: false,
    error: '',
    controller: null,
    // 正在接回后台那一轮：防止重复接。
    attaching: false,
    touched: Date.now(),
  })
}

// 状态放在模块级，不放在组件里。
// 组件卸载（切到别的页面）不该把正在跑的那一轮弄丢：
// 状态还在，SSE 连接也还在，回来接着看。
const states = reactive(new Map())
const activeId = ref('')
const status = ref({ ready: false, model: '', modes: [] })
const savedTick = ref(0)
let defaultMode = 'plan'
let openSerial = 0
// 页面上下文和计划回调跟着组件走，重新挂载时更新。
let contextProvider = () => ({})
let planSink = null

export function useAgentChat({ getContext, onPlan } = {}) {
  // 组件重新挂载时把回调换成新的，状态继续用模块级那份。
  if (typeof getContext === 'function') contextProvider = getContext
  if (typeof onPlan === 'function') planSink = onPlan
  if (!activeId.value) {
    const firstId = newId()
    states.set(firstId, createState(firstId))
    activeId.value = firstId
  }

  function activeState() {
    return states.get(activeId.value)
  }

  // 下面这几个都跟着当前这段对话走：切到哪段，界面就显示哪段。
  const conversationId = computed(() => activeId.value)
  const sessionId = computed({
    get: () => activeState()?.sessionId || '',
    set: (value) => { const state = activeState(); if (state) state.sessionId = value },
  })
  const mode = computed({
    get: () => activeState()?.mode || defaultMode,
    set: (value) => { const state = activeState(); if (state) state.mode = value },
  })
  const source = computed({
    get: () => activeState()?.source || '',
    set: (value) => { const state = activeState(); if (state) state.source = value },
  })
  const messages = computed(() => activeState()?.messages || [])
  const sending = computed(() => !!activeState()?.sending)
  const error = computed({
    get: () => activeState()?.error || '',
    set: (value) => { const state = activeState(); if (state) state.error = value },
  })

  const modes = computed(() => (status.value.modes?.length ? status.value.modes : MODE_FALLBACK))
  const modeNote = computed(() => modes.value.find((item) => item.id === mode.value)?.note || '')
  const canChat = computed(() => !!status.value.ready)

  // 同时在跑几段对话。切走的那段还在后台跑，要算进去。
  const runningCount = computed(() => {
    let count = 0
    states.forEach((item) => { if (item.sending) count += 1 })
    return count
  })

  function isRunning(id) {
    return !!states.get(id)?.sending
  }

  // 本机打开着的对话。第一轮还在跑的还没落盘，列表里要有，否则切不回去。
  const openStates = computed(() => {
    const list = []
    states.forEach((item) => {
      const first = item.messages.find((message) => message.role === 'user')
      list.push({
        id: item.id,
        title: String(first?.content || '').slice(0, 20) || '新对话',
        turns: item.messages.filter((message) => message.role === 'user').length,
        sending: item.sending,
      })
    })
    return list
  })

  // 最多留 MAX_CONVERSATIONS 段在手上。超了把最老的那段收起来（不是删掉，
  // 历史对话里还在，随时能点回来）。
  function makeRoom() {
    if (states.size < MAX_CONVERSATIONS) return
    const candidates = []
    states.forEach((item) => {
      if (item.id === activeId.value || item.sending) return
      candidates.push(item)
    })
    candidates.sort((a, b) => a.touched - b.touched)
    if (candidates.length) states.delete(candidates[0].id)
  }

  async function loadStatus() {
    try {
      const response = await fetch('/api/agent/status')
      if (response.ok) {
        status.value = await response.json()
        const ids = (status.value.modes || []).map((item) => item.id)
        if (status.value.admin === false && ids.includes('plan')) defaultMode = 'plan'
        else if (status.value.admin && ids.includes('dev')) defaultMode = 'dev'
        else if (ids.length) defaultMode = ids[0]
        // 已经选好的档位不覆盖：管理员切到「管理员开发」后刷新不能被打回「开发」。
        const state = activeState()
        if (state && ids.length && !ids.includes(state.mode)) state.mode = defaultMode
      }
    } catch {
      /* 保留默认值 */
    }
  }

  async function send(text, onEvent, images = [], files = [], model = '', reasoningEffort = '') {
    const prompt = String(text || '').trim()
    const shots = (images || []).filter((item) => item?.data)
    const docs = (files || []).filter((item) => item?.text || item?.data)
    const state = activeState()
    if (!state) return
    if ((!prompt && !shots.length && !docs.length) || state.sending) return
    // 同时最多跑 MAX_CONVERSATIONS 段。多了只能等前面腾出位置。
    if (runningCount.value >= MAX_CONVERSATIONS) {
      state.error = `同时最多跑 ${MAX_CONVERSATIONS} 段对话，先等一段跑完。`
      return
    }
    const context = typeof contextProvider === 'function' ? contextProvider() : {}
    state.messages.push({
      role: 'user',
      content: prompt,
      images: shots.map((item) => ({ preview: item.preview, mediaType: item.mediaType })),
      files: docs.map((item) => ({ name: item.name })),
    })
    const reply = reactive({ role: 'assistant', timeline: [], tools: [], meta: null, error: '', model: '', traceId: '', stderr: '', exitCode: null })
    state.messages.push(reply)
    state.sending = true
    state.error = ''
    state.controller = new AbortController()
    // 后台那段发出的计划不抢当前页的卡片，只有正在看的那段才更新。
    const adopt = (next) => { if (state.id === activeId.value) planSink?.(next) }
    try {
      const response = await fetch('/api/agent/run', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          conversationId: state.id,
          sessionId: state.sessionId,
          prompt,
          images: shots.map((item) => ({ mediaType: item.mediaType, data: item.data })),
          files: docs.map(({ name, text, data }) => ({ name, text, data })),
          mode: state.mode,
          model,
          reasoningEffort,
          source: state.source,
          context,
        }),
        signal: state.controller.signal,
      })
      if (!response.ok) {
        const body = await response.json().catch(() => null)
        throw new Error(body?.detail || `请求失败（${response.status}）`)
      }
      if (!response.body) throw new Error('浏览器不支持流式读取。')
      // 服务端在起跑时就落了占位留档，这段对话已经在历史列表里了。
      // 通知外面刷一次列表，别等这一轮跑完才看得到。
      savedTick.value += 1
      await readEvents(response, (event) => {
        applyEvent(event, reply, state, adopt)
        onEvent?.()
      })
      if (!reply.timeline.length && !reply.error && !reply.meta?.outcome) {
        reply.timeline.push({ kind: 'text', text: '模型没有返回内容。' })
      }
    } catch (err) {
      if (err?.name === 'AbortError') reply.timeline.push({ kind: 'text', text: '（已停止）' })
      else state.error = err instanceof Error ? err.message : '发送失败，请稍后重试。'
    } finally {
      state.controller = null
      state.sending = false
      savedTick.value += 1
      if (state.id === activeId.value) writeSavedSession({ conversationId: state.id, sessionId: state.sessionId })
    }
  }

  // 接回这段对话正在跑的那一轮。接上了返回 true。
  // 切走页面不掐进程，回来时把攒下的事件接上，接着看。
  async function reattach(target) {
    const state = typeof target === 'string' ? states.get(target) : target
    if (!state || state.sending || state.attaching) return false
    state.attaching = true
    let response
    try {
      response = await fetch(`/api/agent/live/${encodeURIComponent(state.id)}`)
    } catch {
      state.attaching = false
      return false
    }
    // 404 = 这一轮已经跑完了（或者已经写进留档），不是还在跑。
    if (!response.ok || !response.body) {
      state.attaching = false
      // 刚跑完就刷新的情况：留档里已经有了，重新读一遍对话。
      if (response.status === 404) await refreshMessages(state)
      return false
    }
    let reply = null
    let began = false
    const adopt = (next) => { if (state.id === activeId.value) planSink?.(next) }
    state.sending = true
    state.controller = new AbortController()
    try {
      await readEvents(response, (event) => {
        // 服务端先报这一轮是谁：用户说了什么、用的哪个库。
        if (event.type === 'live_begin') {
          if (event.traceId) state.messages = state.messages.filter((item) => item.traceId !== event.traceId)
          state.messages.push({ role: 'user', content: event.userText || '', traceId: event.traceId || '' })
          if (event.mode) state.mode = event.mode
          if (event.source !== undefined) state.source = event.source || ''
          reply = reactive({ role: 'assistant', timeline: [], tools: [], meta: null, error: '', model: event.model || '', traceId: event.traceId || '', stderr: '', exitCode: null })
          state.messages.push(reply)
          began = true
          return
        }
        if (reply) applyEvent(event, reply, state, adopt)
      })
      if (!began) return false
      return true
    } catch (err) {
      if (err?.name !== 'AbortError') state.error = err instanceof Error ? err.message : '接回这一轮失败。'
      return false
    } finally {
      state.controller = null
      state.sending = false
      state.attaching = false
      savedTick.value += 1
      if (state.id === activeId.value) writeSavedSession({ conversationId: state.id, sessionId: state.sessionId })
    }
  }

  // 重新读一遍这段对话的留档。
  // 刚跑完的那一轮这时才写进文件，读一次就补上了。
  async function refreshMessages(state) {
    try {
      const response = await fetch(`/api/agent/conversations/${encodeURIComponent(state.id)}`)
      if (!response.ok) return
      const data = await response.json()
      state.messages = data.messages || []
      state.sessionId = data.sessionId || state.sessionId
      if (data.mode) state.mode = data.mode
      if (data.source !== undefined) state.source = data.source || ''
    } catch {
      /* 读不到就算了 */
    }
  }

  // 停当前这段的回合。
  // 保持 SSE 连接，以服务端的最终状态为准。
  async function stop() {
    const state = activeState()
    if (!state) return
    try {
      const response = await fetch(`/api/agent/stop/${encodeURIComponent(state.id)}`, { method: 'POST' })
      if (!response.ok) throw new Error('停止请求失败')
    } catch {
      state.error = '停止请求失败，请重试。'
    }
  }

  // 新起一段：当前这段不掐断，它继续在后台跑，内容都留着。
  function newConversation() {
    const current = activeState()
    const id = newId()
    makeRoom()
    const state = createState(id, defaultMode)
    if (current) {
      // 只有计划档要选库。
      state.source = state.mode === 'plan' ? current.source : ''
    }
    states.set(id, state)
    activeId.value = id
    writeSavedSession({ conversationId: id, sessionId: '' })
    return id
  }

  // 打开一段对话：手上还开着就直接切，不掐断任何东西，也不用回服务器取。
  // quiet=true 用于刷新后恢复上一段：那段可能已经不在了，这时不报错，静悄悄换一段新的。
  async function openConversation(id, options = {}) {
    const quiet = !!options.quiet
    const token = ++openSerial
    const local = states.get(id)
    if (local) {
      local.touched = Date.now()
      activeId.value = id
      writeSavedSession({ conversationId: id, sessionId: local.sessionId })
      // 重新登录、切回页面后，手上这段可能还有一轮在后台跑：接回来接着看。
      reattach(local)
      return { source: local.source || '', mode: local.mode || '' }
    }
    let data = null
    try {
      const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}`)
      if (response.ok) data = await response.json()
    } catch {
      data = null
    }
    if (token !== openSerial) return null
    // 没有留档：这段可能正跑着（留档要等跑完才写）。接回去接着看。
    if (!data) return openRunning(id, token, quiet)
    makeRoom()
    const state = createState(id, data.mode || defaultMode)
    state.messages = data.messages || []
    state.sessionId = data.sessionId || ''
    state.source = data.source || ''
    states.set(id, state)
    activeId.value = id
    writeSavedSession({ conversationId: id, sessionId: state.sessionId })
    // 这段对话可能还有一轮在后台跑（切走时没掐掉），接回去接着看。
    reattach(state)
    return { source: data.source || '', mode: data.mode || '' }
  }

  // 这段对话还没写进留档，但正跑着：接回那一轮接着看。
  // 这一轮可能还要跑很久，别在这儿干等：接上就走，剩下的边跑边看。
  function openRunning(id, token, quiet = false) {
    const previous = activeId.value
    const state = createState(id, defaultMode)
    makeRoom()
    states.set(id, state)
    activeId.value = id
    writeSavedSession({ conversationId: id, sessionId: '' })
    reattach(state).then(async (attached) => {
      if (token !== openSerial) return
      if (attached) {
        state.touched = Date.now()
        return
      }
      // 没接上：可能刚跑完，留档已经写进去了，再读一次文件。
      await refreshMessages(state)
      if (token !== openSerial) return
      if (state.messages.length) {
        state.touched = Date.now()
        return
      }
      states.delete(id)
      if (activeId.value === id) {
        activeId.value = previous
        writeSavedSession({ conversationId: previous, sessionId: states.get(previous)?.sessionId || '' })
      }
      // 刷新后恢复的那段已经不在了：静悄悄换回原来那段，别报错吓人。
      if (!quiet) error.value = '读不到这段对话'
    })
    return { source: '', mode: '' }
  }

  // 把这段从本机手上摘掉：归档或删除后，列表里别再冒出它。
  // 正在跑的那段不摘，摘了接不回来。
  function forget(id) {
    const state = states.get(id)
    if (!state || state.sending) return
    states.delete(id)
  }

  // 刷新页面后回到上一段对话。
  async function restoreSession() {
    const saved = readSavedSession()
    if (!saved) return null
    const opened = await openConversation(saved.conversationId, { quiet: true })
    if (!opened) {
      writeSavedSession(null)
      return null
    }
    return opened
  }

  return {
    conversationId,
    sessionId,
    mode,
    source,
    modes,
    modeNote,
    messages,
    sending,
    error,
    status,
    canChat,
    savedTick,
    runningCount,
    isRunning,
    openStates,
    loadStatus,
    send,
    stop,
    newConversation,
    openConversation,
    restoreSession,
    reattach,
    refreshMessages,
    forget,
  }
}
