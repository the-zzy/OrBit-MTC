<script setup>
import DOMPurify from 'dompurify'
import { marked } from 'marked'
import { nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import requirementsAvatar from '../assets/lobby-requirements.svg'
import implementationAvatar from '../assets/lobby-implementation.svg'
import reviewAvatar from '../assets/lobby-review.svg'

const props = defineProps({ user: { type: String, required: true } })
const agents = [
  { name: '需求AI', description: '梳理目标与验收条件', role: 'requirements', avatar: requirementsAvatar },
  { name: '实施AI', description: '提出实施与验证方案', role: 'implementation', avatar: implementationAvatar },
  { name: '审核AI', description: '审查方案与遗漏', role: 'review', avatar: reviewAvatar },
]
const agentsByName = new Map(agents.map((agent) => [agent.name, agent]))
const messages = ref([])
const draft = ref('')
const recipient = ref(agents[0].name)
const thinking = ref('')
const error = ref('')
const historyError = ref('')
const loaded = ref(false)
const hasEarlier = ref(false)
const loadingEarlier = ref(false)
const timeline = ref(null)
const composer = ref(null)
const busy = ref(false)
const room = new AbortController()
let timer
let refreshing = false

function prepareMessage(message) {
  const agent = message.account ? null : agentsByName.get(message.speaker)
  if (!agent) return message
  const html = DOMPurify.sanitize(marked.parse(message.text, { gfm: true, breaks: true }), {
    USE_PROFILES: { html: true },
    FORBID_ATTR: ['style'],
    FORBID_TAGS: ['style', 'form', 'img'],
  })
  return { ...message, agent, html }
}

async function readHistory(before = '') {
  const query = before ? `?before=${encodeURIComponent(before)}` : ''
  const response = await fetch(`/api/agent/lobby${query}`, { cache: 'no-store', signal: room.signal })
  if (!response.ok) throw new Error('大厅记录读取失败')
  return response.json()
}

async function refresh() {
  if (refreshing) return
  refreshing = true
  try {
    const data = await readHistory()
    const log = timeline.value
    const atBottom = !loaded.value || (log && log.scrollHeight - log.scrollTop - log.clientHeight < 40)
    const known = new Set(messages.value.map((item) => item.id))
    if (!loaded.value) hasEarlier.value = data.hasEarlier
    const incoming = data.messages.filter((item) => !known.has(item.id))
    if (incoming.length) messages.value = [...messages.value, ...incoming.map(prepareMessage)]
    thinking.value = data.thinking || ''
    loaded.value = true
    historyError.value = ''
    await nextTick()
    if (atBottom && log) log.scrollTop = log.scrollHeight
  } catch (cause) {
    if (cause.name !== 'AbortError') historyError.value = '大厅记录读取失败，正在自动重试。'
  } finally {
    refreshing = false
  }
}

async function loadEarlier() {
  if (loadingEarlier.value || !messages.value.length) return
  loadingEarlier.value = true
  try {
    const data = await readHistory(messages.value[0].id)
    const log = timeline.value
    const scrollHeight = log?.scrollHeight || 0
    messages.value = [...data.messages.map(prepareMessage), ...messages.value]
    hasEarlier.value = data.hasEarlier
    await nextTick()
    if (log) log.scrollTop += log.scrollHeight - scrollHeight
  } catch (cause) {
    if (cause.name !== 'AbortError') error.value = '更早的记录读取失败，请重试。'
  } finally {
    loadingEarlier.value = false
  }
}

function selectAgent(name) {
  recipient.value = name
  composer.value?.focus()
}

async function send() {
  const text = draft.value.trim()
  if (!text || busy.value || thinking.value) return
  error.value = ''
  busy.value = true

  try {
    const response = await fetch('/api/agent/lobby', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ agent: recipient.value, text }),
      signal: room.signal,
    })
    if (!response.ok) {
      const data = await response.json().catch(() => ({}))
      throw new Error(typeof data.detail === 'string' ? data.detail : '消息发送失败')
    }
    if (draft.value.trim() === text) draft.value = ''
    await refresh()
  } catch (cause) {
    if (cause.name !== 'AbortError') error.value = cause.message || '消息发送失败'
  } finally {
    busy.value = false
  }
}

function onComposerKey(event) {
  if (event.key !== 'Enter' || event.shiftKey || event.isComposing) return
  event.preventDefault()
  send()
}

onMounted(() => {
  refresh()
  timer = window.setInterval(refresh, 2000)
})
onBeforeUnmount(() => {
  window.clearInterval(timer)
  room.abort()
})
</script>

<template>
  <section class="lobby" aria-label="Agent 大厅">
    <header class="lobby-header">
      <div>
        <h1>Agent 大厅</h1>
        <p>所有已登录成员共享消息记录。选择接收方，或输入 @名称 指定代理。</p>
      </div>
    </header>

    <div class="lobby-body">
      <div class="room">
        <div ref="timeline" class="timeline" role="log" aria-label="大厅消息">
          <p v-if="historyError" class="feedback" role="status">{{ historyError }}</p>
          <p v-else-if="!loaded" class="feedback" role="status">正在读取大厅记录…</p>
          <button v-if="hasEarlier" type="button" class="earlier" :disabled="loadingEarlier" @click="loadEarlier">
            {{ loadingEarlier ? '正在读取…' : '查看更早记录' }}
          </button>
          <div v-if="loaded && !messages.length" class="empty">
            <h2>发起讨论</h2>
            <p>例如，请需求 AI 梳理一个任务，再请审核 AI 检查验收条件。</p>
          </div>
          <article v-for="message in messages" :key="message.id" class="message"
            :class="{ mine: message.account === props.user }" :data-agent="message.agent?.role">
            <img v-if="message.agent" class="avatar" :src="message.agent.avatar" alt="" width="36" height="36" />
            <span v-else class="avatar" aria-hidden="true">{{ (message.account || message.speaker)[0] }}</span>
            <div class="message-detail">
              <strong>{{ message.account || message.speaker }}</strong>
              <div v-if="message.agent" class="markdown" v-html="message.html"></div>
              <p v-else class="plain-message">{{ message.text }}</p>
            </div>
          </article>
          <p v-if="thinking" class="feedback" role="status">{{ thinking }} 正在回复…</p>
        </div>

        <form class="composer" @submit.prevent="send">
          <p v-if="error" class="error" role="alert">{{ error }}</p>
          <textarea ref="composer" v-model="draft" rows="3" maxlength="8000"
            aria-label="大厅消息" placeholder="输入讨论内容，或用 @审核AI 指定接收方" @keydown="onComposerKey" />
          <div class="composer-actions">
            <span>发给 {{ recipient }}</span>
            <button type="submit" :disabled="busy || !!thinking || !draft.trim()">发送</button>
          </div>
        </form>
      </div>

      <aside class="participants" aria-label="大厅成员">
        <h2>成员</h2>
        <button v-for="agent in agents" :key="agent.name" type="button" class="participant"
          :data-agent="agent.role" :aria-pressed="recipient === agent.name" @click="selectAgent(agent.name)">
          <img class="avatar" :src="agent.avatar" alt="" width="36" height="36" />
          <span><strong>{{ agent.name }}</strong><small>{{ agent.description }}</small></span>
        </button>
      </aside>
    </div>
  </section>
</template>

<style scoped src="../styles/agent-markdown.css"></style>

<style scoped>
.lobby { display: flex; flex-direction: column; height: 100%; min-height: 0; border: 1px solid color-mix(in srgb, currentColor 19%, transparent); border-radius: 8px; }
.lobby-header { padding: 16px 22px; border-bottom: 1px solid color-mix(in srgb, currentColor 19%, transparent); }
.lobby-header h1 { margin: 0 0 4px; font-size: 19px; }
.lobby-header p, .empty p, .feedback { margin: 0; opacity: .8; font-size: 13px; }
.lobby-body { display: grid; grid-template-columns: minmax(0, 1fr) 220px; flex: 1; min-height: 0; }
.room { display: flex; flex-direction: column; min-height: 0; min-width: 0; }
.timeline { flex: 1; overflow: auto; padding: 20px 22px; }
.empty { margin: 8vh auto; max-width: 550px; }
.empty h2, .participants h2 { margin: 0 0 10px; font-size: 15px; }
.message { display: flex; gap: 10px; margin-bottom: 16px; }
.message-detail { min-width: 0; max-width: 900px; font-size: 13px; overflow-wrap: anywhere; }
[data-agent="requirements"] { --agent-color: #a587df; }
[data-agent="implementation"] { --agent-color: #56b39f; }
[data-agent="review"] { --agent-color: #d982a2; }
.message[data-agent] .message-detail {
  padding: 8px 12px;
  border: 1px solid color-mix(in srgb, var(--agent-color) 47%, transparent);
  border-radius: 3px 11px 11px;
  background: color-mix(in srgb, var(--agent-color) 20%, var(--s-f1ede2));
}
.message-detail > strong { display: block; margin-bottom: 4px; }
.plain-message { margin: 0; white-space: pre-wrap; line-height: 1.55; }
.markdown { overflow-x: auto; }
.mine .avatar { background: color-mix(in srgb, currentColor 12%, transparent); }
.avatar { display: grid; place-items: center; flex: 0 0 36px; width: 36px; height: 36px; border-radius: 9px; background: color-mix(in srgb, #4ca6a0 30%, transparent); }
.participants { padding: 16px 12px; border-left: 1px solid color-mix(in srgb, currentColor 19%, transparent); }
.participant { display: flex; align-items: center; gap: 9px; text-align: left; width: 100%; padding: 8px; margin-bottom: 5px; border-radius: 6px; color: inherit; background: transparent; border: 1px solid transparent; cursor: pointer; }
.participant[aria-pressed="true"] { border-color: var(--agent-color); background: color-mix(in srgb, var(--agent-color) 15%, transparent); }
.participant small { display: block; margin-top: 3px; opacity: .8; }
.composer { margin: 12px 20px 18px; display: grid; gap: 8px; }
.composer textarea { width: 100%; resize: vertical; max-height: 180px; padding: 9px; font: inherit; color: inherit; background: transparent; border-radius: 6px; border: 1px solid color-mix(in srgb, currentColor 28%, transparent); }
.composer-actions { display: flex; align-items: center; justify-content: space-between; gap: 8px; font-size: 13px; }
.composer-actions button { padding: 5px 17px; border-radius: 6px; border: 1px solid #4b8d8e; background: #235665; color: white; cursor: pointer; }
.composer-actions button:disabled { opacity: .55; cursor: default; }
.error { margin: 0; color: #c64242; }
.earlier { display: block; margin: 0 auto 14px; padding: 5px 10px; border: 1px solid #4b8d8e; border-radius: 6px; background: transparent; color: inherit; cursor: pointer; }
@media (max-width: 700px) {
  .lobby-body { display: flex; flex-direction: column-reverse; }
  .room { flex: 1; }
  .participants { display: flex; flex-wrap: wrap; gap: 4px; padding: 8px; border-left: 0; border-bottom: 1px solid color-mix(in srgb, currentColor 19%, transparent); }
  .participants h2, .participant small { display: none; }
  .participant { width: auto; margin: 0; padding: 4px; }
}
</style>
