import { computed, reactive, ref } from 'vue'

const MODE_FALLBACK = [
  { id: 'plan', label: '计划', note: '普通用户用：收集任务、查清事实、出计划，只读' },
  { id: 'dev', label: '开发', note: 'MES 开发档：只走 ops / dev 两个大模块，可改文件、执行命令、写库' },
  { id: 'admin', label: '管理员开发', note: '全部权限：当前项目开发、git、技能优化，都可做' },
]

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

function toolSummary(event) {
  const input = event.input || {}
  const name = String(event.name || '')
  if (name.endsWith('__query')) return String(input.sql || '').replace(/\s+/g, ' ').slice(0, 140)
  if (name.endsWith('__procedure')) return String(input.name || '')
  if (name === 'Read' || name === 'Write' || name === 'Edit') return String(input.file_path || '')
  if (name === 'Grep') return `/${input.pattern || ''}/ ${input.path || ''}`
  if (name === 'Glob') return String(input.pattern || '')
  if (name === 'Bash') return String(input.command || '').slice(0, 140)
  return Object.keys(input).length ? JSON.stringify(input).slice(0, 140) : ''
}

function toolLabel(name) {
  return String(name || '')
    .replace(/^mcp__/, '')
    .replace('__query', ' · 查询')
    .replace('__procedure', ' · 过程')
    .replace('__execute', ' · 执行')
}

function applyEvent(event, reply, session, onPlan) {
  if (event.type === 'meta') {
    if (event.sessionId) session.value = event.sessionId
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
    if (event.sessionId) session.value = event.sessionId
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
  } else if (event.type === 'error') {
    reply.error = event.message || '出错了'
    if (event.stderr) reply.stderr = event.stderr
    if (event.exitCode !== undefined) reply.exitCode = event.exitCode
  }
}

export function useAgentChat({ getContext, onPlan } = {}) {
  const conversationId = ref(newId())
  const sessionId = ref('')
  const mode = ref('plan')
  const source = ref('')
  const messages = ref([])
  const sending = ref(false)
  const error = ref('')
  const status = ref({ ready: false, model: '', modes: [] })
  const controller = ref(null)
  const savedTick = ref(0)
  let openSerial = 0

  const modes = computed(() => (status.value.modes?.length ? status.value.modes : MODE_FALLBACK))
  const modeNote = computed(() => modes.value.find((item) => item.id === mode.value)?.note || '')
  const canChat = computed(() => !!status.value.ready)

  async function loadStatus() {
    try {
      const response = await fetch('/api/agent/status')
      if (response.ok) {
        status.value = await response.json()
        const ids = (status.value.modes || []).map((item) => item.id)
        if (status.value.admin === false && ids.includes('plan')) mode.value = 'plan'
        else if (status.value.admin && ids.includes('dev')) mode.value = 'dev'
        else if (ids.length && !ids.includes(mode.value)) mode.value = ids[0]
      }
    } catch {
      /* 保留默认值 */
    }
  }

  async function send(text, onEvent, images = [], files = [], model = '') {
    const prompt = String(text || '').trim()
    const shots = (images || []).filter((item) => item?.data)
    const docs = (files || []).filter((item) => item?.text)
    if ((!prompt && !shots.length && !docs.length) || sending.value) return
    const context = typeof getContext === 'function' ? getContext() : {}
    messages.value.push({
      role: 'user',
      content: prompt,
      images: shots.map((item) => ({ preview: item.preview, mediaType: item.mediaType })),
      files: docs.map((item) => ({ name: item.name })),
    })
    const reply = reactive({ role: 'assistant', timeline: [], tools: [], meta: null, error: '', model: '', traceId: '', stderr: '', exitCode: null })
    messages.value.push(reply)
    sending.value = true
    error.value = ''
    controller.value = new AbortController()
    try {
      const response = await fetch('/api/agent/run', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          conversationId: conversationId.value,
          sessionId: sessionId.value,
          prompt,
          images: shots.map((item) => ({ mediaType: item.mediaType, data: item.data })),
          files: docs.map((item) => ({ name: item.name, text: item.text })),
          mode: mode.value,
          model,
          source: source.value,
          context,
        }),
        signal: controller.value.signal,
      })
      if (!response.ok) {
        const body = await response.json().catch(() => null)
        throw new Error(body?.detail || `请求失败（${response.status}）`)
      }
      if (!response.body) throw new Error('浏览器不支持流式读取。')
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
              applyEvent(JSON.parse(line.slice(5).trim()), reply, sessionId, onPlan)
            } catch {
              /* 跳过坏行 */
            }
          }
          cut = buffer.indexOf('\n\n')
        }
        onEvent?.()
      }
      if (!reply.timeline.length && !reply.error) reply.timeline.push({ kind: 'text', text: '模型没有返回内容。' })
    } catch (err) {
      if (err?.name === 'AbortError') reply.timeline.push({ kind: 'text', text: '（已停止）' })
      else error.value = err instanceof Error ? err.message : '发送失败，请稍后重试。'
    } finally {
      controller.value = null
      sending.value = false
      savedTick.value += 1
      writeSavedSession({ conversationId: conversationId.value, sessionId: sessionId.value })
    }
  }

  function stop() {
    controller.value?.abort()
  }

  function newConversation() {
    controller.value?.abort()
    messages.value = []
    sessionId.value = ''
    conversationId.value = newId()
    error.value = ''
    writeSavedSession({ conversationId: conversationId.value, sessionId: '' })
  }

  async function openConversation(id) {
    const token = ++openSerial
    controller.value?.abort()
    error.value = ''
    try {
      const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}`)
      if (!response.ok) throw new Error('读不到这段对话')
      const data = await response.json()
      if (token !== openSerial) return null
      messages.value = data.messages || []
      sessionId.value = data.sessionId || ''
      conversationId.value = id
      return { source: data.source || '', mode: data.mode || '' }
    } catch (err) {
      if (token !== openSerial) return null
      error.value = err instanceof Error ? err.message : '读不到这段对话'
      return null
    }
  }

  // 刷新页面后回到上一段对话。
  async function restoreSession() {
    const saved = readSavedSession()
    if (!saved) return null
    const opened = await openConversation(saved.conversationId)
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
    loadStatus,
    send,
    stop,
    newConversation,
    openConversation,
    restoreSession,
  }
}
