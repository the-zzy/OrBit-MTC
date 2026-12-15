<script setup>
import DOMPurify from 'dompurify'
import { marked } from 'marked'
import { computed, defineAsyncComponent, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import requirementsAvatar from '../assets/lobby-requirements.svg'
import implementationAvatar from '../assets/lobby-implementation.svg'
import reviewAvatar from '../assets/lobby-review.svg'
import opsAvatar from '../assets/lobby-ops.svg'

const CyberLobby = defineAsyncComponent(() => import('./CyberLobby.vue'))

const props = defineProps({
  user: { type: String, required: true },
  admin: { type: Boolean, default: false },
})

const AGENT_META = {
  'dev-implementer': { role: 'implementation', avatar: implementationAvatar, name: '实施 AI', color: '#7de6da' },
  'dev-reviewer': { role: 'review', avatar: reviewAvatar, name: '审核 AI', color: '#d0acff' },
  'dev-verifier': { role: 'verifier', avatar: opsAvatar, name: '验证 AI', color: '#82c8ff' },
  'ops-investigator': { role: 'investigator', avatar: opsAvatar, name: '调查 AI', color: '#a8e7ac' },
  'ops-surveyor': { role: 'requirements', avatar: requirementsAvatar, name: '需求 AI', color: '#e4a6e4' },
  'task-coordinator': { role: 'coordinator', avatar: requirementsAvatar, name: '统筹 AI', color: '#b7b7ff' },
}
const COORDINATOR = 'task-coordinator'

const board = ref({
  tasks: [], statuses: [], agents: [], canManage: false, ready: false,
})
const selectedId = ref('')
const detail = ref(null)
const filter = ref('全部')
const publishing = ref(false)
const publishBusy = ref(false)
const publishError = ref('')
const busy = ref(false)
const form = ref({ title: '', description: '', priority: '普通' })
const commentText = ref('')
const assignee = ref('')
const nextStatus = ref('待分配')
const error = ref('')
const loadError = ref('')
const thread = ref(null)
const detailView = ref('discussion')
const cyberView = ref(false)
let timer
let syncedTaskId = ''
let syncing = false

const tasks = computed(() => board.value.tasks || [])
const roomAgents = computed(() => (board.value.agents || []).map((agent) => {
  const meta = AGENT_META[agent.name]
  const task = tasks.value.find((item) => item.assignee === agent.name && !['已完成', '已关闭'].includes(item.status))
  return {
    id: agent.name,
    name: meta?.name || agent.name,
    avatar: meta?.avatar || requirementsAvatar,
    color: meta?.color || '#a4b9ea',
    taskId: task?.id,
  }
}))

function openRoomTask(id) {
  cyberView.value = false
  selectTask(id)
}
const counts = computed(() => {
  const result = { 全部: tasks.value.length }
  for (const status of board.value.statuses || []) {
    result[status] = tasks.value.filter((task) => task.status === status).length
  }
  return result
})
const visibleTasks = computed(() => {
  if (filter.value === '全部') return tasks.value
  return tasks.value.filter((task) => task.status === filter.value)
})
const detailMessages = computed(() =>
  (detail.value?.messages || []).map((message) => {
    if (message.role !== 'agent') return message
    const meta = AGENT_META[message.speaker] || {}
    const step = (detail.value?.plan?.steps || []).find((item) => item.id === message.stepId)
    const html = DOMPurify.sanitize(marked.parse(message.text || '', { gfm: true, breaks: true }), {
      USE_PROFILES: { html: true },
      FORBID_ATTR: ['style'],
      FORBID_TAGS: ['style', 'form', 'img'],
    })
    return { ...message, meta, html, stepTitle: step?.title || '' }
  }),
)
const planSteps = computed(() => {
  const plan = detail.value?.plan
  const steps = plan?.steps || []
  if (!Array.isArray(plan?.currentStepIds)) return steps
  const current = new Set(plan.currentStepIds)
  return steps.filter((step) => current.has(step.id))
})
const doneSteps = computed(() => planSteps.value.filter((step) => step.status === '已完成').length)

function preferredAgent() {
  const names = (board.value.agents || []).map((agent) => agent.name)
  if (names.includes(COORDINATOR)) return COORDINATOR
  return names[0] || ''
}

const showMemory = ref(false)
const memories = ref({})
const memoryAgent = ref(COORDINATOR)
const memoryDraft = ref('')
const memoryBusy = ref(false)
const memoryError = ref('')

const memoryEntries = computed(() => memories.value[memoryAgent.value] || [])
const memoryAgentInfo = computed(() =>
  (board.value.agents || []).find((agent) => agent.name === memoryAgent.value) || null,
)

async function loadMemory() {
  try {
    const data = await request('/api/lobby/agents/memory')
    memories.value = data.memories || {}
    memoryError.value = ''
  } catch (cause) {
    memoryError.value = cause.message || '记忆读取失败'
  }
}

async function openMemory() {
  showMemory.value = true
  memoryError.value = ''
  if (!board.value.agents.some((agent) => agent.name === memoryAgent.value)) {
    memoryAgent.value = preferredAgent()
  }
  await loadMemory()
}

async function addMemory() {
  const text = memoryDraft.value.trim()
  if (!text || memoryBusy.value) return
  memoryBusy.value = true
  memoryError.value = ''
  try {
    const data = await request(`/api/lobby/agents/${encodeURIComponent(memoryAgent.value)}/memory`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text }),
    })
    memories.value = data.memories || memories.value
    memoryDraft.value = ''
  } catch (cause) {
    memoryError.value = cause.message || '记忆保存失败'
  } finally {
    memoryBusy.value = false
  }
}

async function removeMemory(entryId) {
  if (memoryBusy.value) return
  memoryBusy.value = true
  memoryError.value = ''
  try {
    const data = await request(
      `/api/lobby/agents/${encodeURIComponent(memoryAgent.value)}/memory/${encodeURIComponent(entryId)}`,
      { method: 'DELETE' },
    )
    memories.value = data.memories || memories.value
  } catch (cause) {
    memoryError.value = cause.message || '记忆删除失败'
  } finally {
    memoryBusy.value = false
  }
}

function formatTime(value) {
  if (!value) return ''
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return value
  const pad = (part) => String(part).padStart(2, '0')
  return `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
}

function parseError(data, fallback) {
  return typeof data?.detail === 'string' ? data.detail : fallback
}

async function request(url, options) {
  const response = await fetch(url, { cache: 'no-store', ...options })
  const data = await response.json().catch(() => ({}))
  if (!response.ok) throw new Error(parseError(data, `请求失败（${response.status}）`))
  return data
}

async function loadBoard() {
  try {
    const data = await request('/api/lobby/tasks')
    board.value = data
    if (!assignee.value) assignee.value = preferredAgent()
    if (selectedId.value && !data.tasks.some((task) => task.id === selectedId.value)) {
      selectedId.value = ''
      detail.value = null
    }
    loadError.value = ''
  } catch (cause) {
    loadError.value = cause.message || '任务列表读取失败'
  }
}

async function loadDetail() {
  const id = selectedId.value
  if (!id) return
  try {
    const data = await request(`/api/lobby/tasks/${encodeURIComponent(id)}`)
    if (selectedId.value !== id) return
    const log = thread.value
    const atBottom = detailView.value === 'discussion'
      && (!log || log.scrollHeight - log.scrollTop - log.clientHeight < 60)
    detail.value = data.task
    if (syncedTaskId !== id) {
      syncedTaskId = id
      assignee.value = data.task.assignee || preferredAgent()
      nextStatus.value = data.task.status
    }
    await nextTick()
    if (atBottom && thread.value && detailView.value === 'discussion') {
      thread.value.scrollTop = thread.value.scrollHeight
    }
  } catch {
    // 轮询失败不打断当前页面，下一轮继续
  }
}

async function refresh() {
  if (syncing) return
  syncing = true
  try {
    await loadBoard()
    if (selectedId.value) await loadDetail()
  } finally {
    syncing = false
  }
}

function selectTask(id) {
  if (selectedId.value === id) return
  selectedId.value = id
  detail.value = null
  detailView.value = 'discussion'
  syncedTaskId = ''
  error.value = ''
  refresh()
}

function openPublish() {
  publishing.value = true
  publishError.value = ''
  nextTick(() => document.querySelector('.publish-title')?.focus())
}

function closePublish() {
  publishing.value = false
  publishError.value = ''
}

async function publish() {
  const title = form.value.title.trim()
  if (publishBusy.value) return
  if (!title) {
    publishError.value = '请填写任务标题'
    return
  }
  publishError.value = ''
  publishBusy.value = true
  try {
    const data = await request('/api/lobby/tasks', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ title, description: form.value.description, priority: form.value.priority }),
    })
    form.value = { title: '', description: '', priority: '普通' }
    publishing.value = false
    await loadBoard()
    selectTask(data.task.id)
  } catch (cause) {
    publishError.value = cause.message || '任务发布失败'
  } finally {
    publishBusy.value = false
  }
}

async function assignTask() {
  if (!detail.value || !assignee.value || busy.value) return
  busy.value = true
  error.value = ''
  try {
    const data = await request(`/api/lobby/tasks/${encodeURIComponent(detail.value.id)}/assign`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ assignee: assignee.value }),
    })
    detail.value = data.task
    await loadBoard()
  } catch (cause) {
    error.value = cause.message || '分配失败'
  } finally {
    busy.value = false
  }
}

async function updateStatus() {
  if (!detail.value || !nextStatus.value || busy.value) return
  busy.value = true
  error.value = ''
  try {
    const data = await request(`/api/lobby/tasks/${encodeURIComponent(detail.value.id)}/status`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ status: nextStatus.value }),
    })
    detail.value = data.task
    await loadBoard()
  } catch (cause) {
    error.value = cause.message || '状态更新失败'
  } finally {
    busy.value = false
  }
}

async function sendComment() {
  const text = commentText.value.trim()
  if (!text || !detail.value || busy.value) return
  busy.value = true
  error.value = ''
  try {
    const data = await request(`/api/lobby/tasks/${encodeURIComponent(detail.value.id)}/comments`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text }),
    })
    if (commentText.value.trim() === text) commentText.value = ''
    detail.value = data.task
    await nextTick()
    if (thread.value) thread.value.scrollTop = thread.value.scrollHeight
    await loadBoard()
  } catch (cause) {
    error.value = cause.message || '留言发送失败'
  } finally {
    busy.value = false
  }
}

function onCommentKey(event) {
  if (event.key !== 'Enter' || event.shiftKey || event.isComposing) return
  event.preventDefault()
  sendComment()
}

watch(selectedId, () => {
  error.value = ''
})

onMounted(() => {
  refresh()
  timer = window.setInterval(refresh, 2500)
})
onBeforeUnmount(() => {
  window.clearInterval(timer)
})
</script>

<template>
  <section class="lobby" aria-label="Agent 大厅">
    <header class="lobby-header">
      <div>
        <h1>Agent 大厅</h1>
        <p>成员发布任务，管理员审核并分配给 AI，指派后可在任务下讨论。</p>
      </div>
      <div class="header-actions">
        <button type="button" class="ghost room-toggle" :aria-pressed="cyberView" @click="cyberView = !cyberView">
          {{ cyberView ? '任务看板' : '赛博大厅' }}
        </button>
        <button type="button" class="ghost memory-open" @click="openMemory">记忆</button>
        <span class="role-chip">{{ admin ? '管理员' : '成员' }} · {{ props.user }}</span>
      </div>
    </header>

    <CyberLobby v-if="cyberView" :agents="roomAgents" @open-task="openRoomTask" />

    <div v-show="!cyberView" class="lobby-body" :class="{ 'task-selected': selectedId }">
      <aside class="board-col" aria-label="任务列表">
        <div class="publish">
          <button v-if="!publishing" type="button" class="publish-open" @click="openPublish">＋ 发布任务</button>
          <form v-else class="publish-form" @submit.prevent="publish">
            <p v-if="publishError" class="error" role="alert">{{ publishError }}</p>
            <input v-model="form.title" class="publish-title" maxlength="200" placeholder="任务标题" aria-label="任务标题" />
            <textarea v-model="form.description" rows="4" maxlength="8000"
              placeholder="任务说明、背景或验收条件" aria-label="任务说明" />
            <div class="publish-row">
              <label>
                优先级
                <select v-model="form.priority">
                  <option value="普通">普通</option>
                  <option value="紧急">紧急</option>
                </select>
              </label>
              <div class="publish-actions">
                <button type="button" class="ghost" @click="closePublish">取消</button>
                <button type="submit" :disabled="publishBusy">发布</button>
              </div>
            </div>
          </form>
        </div>

        <div class="filters" aria-label="按状态筛选">
          <button v-for="status in ['全部', ...board.statuses]" :key="status" type="button"
            class="filter" :aria-pressed="filter === status" @click="filter = status">
            {{ status }} <small>{{ counts[status] || 0 }}</small>
          </button>
        </div>

        <p v-if="loadError" class="feedback error" role="status">{{ loadError }}</p>
        <div v-if="!visibleTasks.length" class="empty">
          <p>{{ tasks.length ? '这个状态下没有任务。' : '还没有任务，先发布一个吧。' }}</p>
        </div>
        <div v-else class="task-list" role="list">
          <button v-for="task in visibleTasks" :key="task.id" type="button" class="task-card"
            :class="{ active: selectedId === task.id }" role="listitem" @click="selectTask(task.id)">
            <span class="task-card-top">
              <strong>{{ task.title }}</strong>
              <span v-if="task.priority === '紧急'" class="tag urgent">紧急</span>
            </span>
            <span class="task-card-meta">
              <span class="status" :data-status="task.status">{{ task.status }}</span>
              <span>{{ task.assignee ? `指派 · ${task.assignee}` : '待分配' }}</span>
              <span v-if="task.stepsTotal">{{ task.stepsDone }}/{{ task.stepsTotal }} 步</span>
            </span>
            <span class="task-card-foot">{{ task.publisher }} · {{ formatTime(task.createdAt) }}</span>
          </button>
        </div>
      </aside>

      <div class="detail-col">
        <button type="button" class="back-to-board" @click="selectTask('')">← 返回任务列表</button>
        <div v-if="!detail" class="detail-empty">
          <h2>任务详情</h2>
          <p>{{ selectedId ? '正在读取任务详情…' : '选择任务查看详情与讨论。' }}</p>
          <p v-if="error" class="error" role="alert">{{ error }}</p>
        </div>

        <div v-else class="detail">
          <div class="detail-head">
            <div>
              <h2>{{ detail.title }}</h2>
              <p class="detail-meta">
                <span class="status" :data-status="detail.status">{{ detail.status }}</span>
                <span v-if="detail.priority === '紧急'" class="tag urgent">紧急</span>
                <span>发布人 {{ detail.publisher }}</span>
                <span>{{ formatTime(detail.createdAt) }}</span>
                <span>{{ detail.assignee ? `指派给 ${detail.assignee}` : '尚未分配' }}</span>
              </p>
            </div>
          </div>

          <div class="detail-nav" role="group" aria-label="任务详情视图">
            <button type="button" :aria-pressed="detailView === 'discussion'" @click="detailView = 'discussion'">
              讨论
            </button>
            <button type="button" :aria-pressed="detailView === 'overview'" @click="detailView = 'overview'">
              说明与计划<span v-if="planSteps.length" class="plan-progress"> {{ doneSteps }}/{{ planSteps.length }}</span>
            </button>
            <button v-if="props.admin || board.canManage" type="button"
              :aria-pressed="detailView === 'manage'" @click="detailView = 'manage'">
              任务管理
            </button>
          </div>

          <div v-show="detailView === 'overview'" class="detail-panel overview">
            <p v-if="detail.description" class="description">{{ detail.description }}</p>
            <p v-if="!detail.description && !detail.plan?.summary && !detail.plan?.questions?.length && !planSteps.length"
              class="feedback">暂无任务说明或执行计划。</p>
            <section v-if="detail.plan?.summary || detail.plan?.questions?.length || planSteps.length" class="plan-box">
              <div class="plan-head">
                <h3>执行计划</h3>
                <span v-if="planSteps.length">{{ doneSteps }}/{{ planSteps.length }} 步完成</span>
              </div>
              <p v-if="detail.plan.summary" class="plan-summary">{{ detail.plan.summary }}</p>
              <ul v-if="detail.plan.questions?.length" class="plan-questions">
                <li v-for="(item, index) in detail.plan.questions" :key="index">{{ item }}</li>
              </ul>
              <ol v-if="planSteps.length" class="plan-steps">
                <li v-for="step in planSteps" :key="step.id" :data-step="step.status">
                  <span class="step-state">{{ step.status }}</span>
                  <span class="step-title">{{ step.title }}</span>
                  <span class="step-agent">{{ step.agent }}</span>
                  <small>{{ step.objective }}</small>
                </li>
              </ol>
            </section>
          </div>

          <div v-if="props.admin || board.canManage" v-show="detailView === 'manage'" class="detail-panel">
            <div class="manage">
              <label>
                分配给
                <select v-model="assignee" :disabled="busy">
                  <option v-for="agent in board.agents" :key="agent.name" :value="agent.name">{{ agent.name }}</option>
                </select>
              </label>
              <button type="button" :disabled="busy" @click="assignTask">
                {{ detail.assignee ? '重新分配' : '分配任务' }}
              </button>
              <label>
                状态
                <select v-model="nextStatus" :disabled="busy">
                  <option v-for="status in board.statuses" :key="status" :value="status">{{ status }}</option>
                </select>
              </label>
              <button type="button" class="ghost" :disabled="busy || nextStatus === detail.status" @click="updateStatus">
                更新状态
              </button>
            </div>
          </div>

          <p v-if="error" class="error" role="alert">{{ error }}</p>
          <div v-show="detailView === 'discussion'" class="discussion">
            <div ref="thread" class="thread" role="log" aria-label="任务讨论">
              <p v-if="!detailMessages.length" class="feedback">还没有讨论。管理员分配后，指派的 AI 会先给出意见。</p>
              <article v-for="message in detailMessages" :key="message.id" class="message"
                :class="{ mine: message.account === props.user, system: message.role === 'system' }"
                :data-agent="message.meta?.role">
                <img v-if="message.meta?.avatar" class="avatar" :src="message.meta.avatar" alt="" width="32" height="32" />
                <span v-else class="avatar" aria-hidden="true">{{ (message.account || message.speaker || '?')[0] }}</span>
                <div class="message-detail">
                  <strong>{{ message.speaker }}<small v-if="message.role === 'agent'"> · AI<template v-if="message.stepTitle"> · {{ message.stepTitle }}</template></small></strong>
                  <div v-if="message.role === 'agent'" class="markdown" v-html="message.html"></div>
                  <p v-else class="plain-message">{{ message.text }}</p>
                </div>
              </article>
              <p v-if="detail.thinking" class="feedback" role="status">{{ detail.thinking }} 正在思考…</p>
            </div>

            <form class="composer" @submit.prevent="sendComment">
              <textarea v-model="commentText" rows="2" maxlength="4000"
                aria-label="任务留言" placeholder="补充说明，输入 @ 指定回复方" @keydown="onCommentKey" />
              <div class="composer-actions">
                <span v-if="!board.ready">大模型还没接入，留言不会触发 AI 回复</span>
                <span v-else-if="detail.assignee === COORDINATOR">默认由统筹管理员接续安排</span>
                <span v-else-if="detail.assignee">默认由 {{ detail.assignee }} 回复</span>
                <span v-else>尚未分配，@某个 AI 也可以发起讨论</span>
                <button type="submit" :disabled="busy || !commentText.trim()">发送</button>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>

    <div v-if="showMemory" class="memory-mask" @click.self="showMemory = false">
      <div class="memory-card" role="dialog" aria-label="Agent 记忆">
        <header class="memory-head">
          <div>
            <h2>Agent 记忆</h2>
            <p>每个 Agent 单独保存自己的长期记忆；任务完成会自动沉淀，管理员也可以手动配置。</p>
          </div>
          <button type="button" class="ghost" @click="showMemory = false">关闭</button>
        </header>
        <div class="memory-body">
          <nav class="memory-agents" aria-label="选择 Agent">
            <button v-for="agent in board.agents" :key="agent.name" type="button"
              :aria-pressed="memoryAgent === agent.name" @click="memoryAgent = agent.name">
              <strong>{{ agent.name }}</strong>
              <small>{{ (memories[agent.name] || []).length }} 条</small>
            </button>
          </nav>
          <section class="memory-content">
            <h3>
              {{ memoryAgent }}
              <small v-if="memoryAgentInfo">{{ memoryAgentInfo.description }}</small>
            </h3>
            <p v-if="memoryError" class="error" role="alert">{{ memoryError }}</p>
            <p v-if="!memoryEntries.length" class="feedback">这个 Agent 还没有记忆。</p>
            <ul v-else class="memory-list">
              <li v-for="entry in memoryEntries" :key="entry.id">
                <p>{{ entry.text }}</p>
                <span class="memory-meta">
                  {{ entry.source === 'auto' ? '自动沉淀' : '手动配置' }} · {{ formatTime(entry.createdAt) }}
                </span>
                <button v-if="board.canManage" type="button" class="ghost" :disabled="memoryBusy"
                  @click="removeMemory(entry.id)">删除</button>
              </li>
            </ul>
            <form v-if="board.canManage" class="memory-form" @submit.prevent="addMemory">
              <textarea v-model="memoryDraft" rows="2" maxlength="1000"
                placeholder="给这个 Agent 添加一条长期记忆" aria-label="新增记忆" />
              <button type="submit" :disabled="memoryBusy || !memoryDraft.trim()">添加</button>
            </form>
            <p v-else class="feedback">只有管理员可以添加或删除记忆。</p>
          </section>
        </div>
      </div>
    </div>
  </section>
</template>

<style scoped src="../styles/agent-markdown.css"></style>

<style scoped>
.lobby { display: flex; flex-direction: column; height: 100%; min-height: 0; container-type: inline-size; border: 1px solid color-mix(in srgb, currentColor 19%, transparent); border-radius: 8px; }
.lobby-header { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 16px 22px; border-bottom: 1px solid color-mix(in srgb, currentColor 19%, transparent); }
.lobby-header h1 { margin: 0 0 4px; font-size: 19px; }
.lobby-header p, .empty p, .feedback, .detail-empty p { margin: 0; opacity: .8; font-size: 13px; }
.header-actions { display: flex; align-items: center; gap: 8px; flex: 0 0 auto; }
.room-toggle { padding: 4px 12px !important; }
.memory-open { padding: 4px 12px !important; }
.role-chip { flex: 0 0 auto; padding: 3px 10px; border-radius: 999px; font-size: 12px; border: 1px solid color-mix(in srgb, currentColor 22%, transparent); }
.lobby-body { display: grid; grid-template-columns: clamp(240px, 24%, 320px) minmax(0, 1fr); flex: 1; min-height: 0; }
.board-col { display: flex; flex-direction: column; min-height: 0; overflow-y: auto; border-right: 1px solid color-mix(in srgb, currentColor 19%, transparent); }
.publish { padding: 12px; border-bottom: 1px solid color-mix(in srgb, currentColor 14%, transparent); }
.publish-open { width: 100%; padding: 8px; border-radius: 6px; border: 1px dashed #4b8d8e; background: color-mix(in srgb, #4ca6a0 12%, transparent); color: inherit; cursor: pointer; font: inherit; }
.publish-form { display: grid; gap: 8px; }
.publish-form input, .publish-form textarea, .publish-form select, .manage select, .composer textarea {
  width: 100%; padding: 7px 9px; font: inherit; font-size: 13px; color: inherit; background: transparent;
  border-radius: 6px; border: 1px solid color-mix(in srgb, currentColor 26%, transparent);
}
.publish-form textarea { resize: vertical; }
.publish-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; font-size: 13px; }
.publish-row label, .manage label { display: flex; align-items: center; gap: 6px; font-size: 13px; }
.publish-row select, .manage select { width: auto; padding: 5px 7px; }
.publish-actions { display: flex; gap: 6px; }
button { color: inherit; }
.publish-actions button, .manage button, .composer-actions button {
  padding: 5px 14px; border-radius: 6px; border: 1px solid #4b8d8e; background: #235665; color: white; cursor: pointer; font: inherit; font-size: 13px;
}
button.ghost { background: transparent; color: inherit; border-color: color-mix(in srgb, currentColor 30%, transparent); }
button:disabled { opacity: .55; cursor: default; }
.filters { display: flex; flex-wrap: wrap; gap: 6px; padding: 10px 12px; border-bottom: 1px solid color-mix(in srgb, currentColor 14%, transparent); }
.filter { padding: 3px 9px; border-radius: 999px; border: 1px solid color-mix(in srgb, currentColor 22%, transparent); background: transparent; cursor: pointer; font-size: 12px; }
.filter[aria-pressed="true"] { border-color: #4b8d8e; background: color-mix(in srgb, #4ca6a0 18%, transparent); }
.filter small { opacity: .75; }
.task-list { flex: 1; overflow: auto; padding: 10px 12px; display: grid; align-content: start; gap: 8px; }
.task-card { display: grid; gap: 6px; width: 100%; text-align: left; padding: 10px 11px; border-radius: 7px;
  border: 1px solid color-mix(in srgb, currentColor 16%, transparent); background: transparent; cursor: pointer; font: inherit; }
.task-card.active { border-color: #4b8d8e; background: color-mix(in srgb, #4ca6a0 12%, transparent); }
.task-card-top { display: flex; align-items: start; justify-content: space-between; gap: 8px; font-size: 14px; }
.task-card-top strong { min-width: 0; overflow-wrap: anywhere; }
.task-card-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 8px; font-size: 12px; opacity: .9; }
.task-card-foot { font-size: 12px; opacity: .65; }
.status { display: inline-block; padding: 1px 8px; border-radius: 999px; font-size: 12px; border: 1px solid color-mix(in srgb, currentColor 22%, transparent); white-space: nowrap; }
.status[data-status="待分配"] { border-color: #c79a4b; background: color-mix(in srgb, #c79a4b 15%, transparent); }
.status[data-status="已分配"] { border-color: #4b8d8e; background: color-mix(in srgb, #4ca6a0 15%, transparent); }
.status[data-status="规划中"] { border-color: #8c7ac2; background: color-mix(in srgb, #8c7ac2 15%, transparent); }
.status[data-status="执行中"], .status[data-status="处理中"] { border-color: #5b83c2; background: color-mix(in srgb, #5b83c2 15%, transparent); }
.status[data-status="待确认"] { border-color: #c79a4b; background: color-mix(in srgb, #c79a4b 18%, transparent); }
.status[data-status="待审核"] { border-color: #a587df; background: color-mix(in srgb, #a587df 15%, transparent); }
.status[data-status="已完成"] { border-color: #4f9d6a; background: color-mix(in srgb, #4f9d6a 15%, transparent); }
.status[data-status="已关闭"] { opacity: .65; }
.tag { padding: 1px 7px; border-radius: 4px; font-size: 11px; }
.tag.urgent { color: #a13a3a; border: 1px solid color-mix(in srgb, #c64242 45%, transparent); background: color-mix(in srgb, #c64242 12%, transparent); }
.empty { padding: 26px 16px; text-align: center; }
.detail-col { display: flex; flex-direction: column; min-width: 0; min-height: 0; }
.detail-empty { margin: auto; max-width: 420px; padding: 24px; }
.detail-empty h2 { margin: 0 0 8px; font-size: 16px; }
.detail { display: flex; flex-direction: column; flex: 1; min-height: 0; width: 100%; max-width: 1140px;
  margin-inline: auto; padding: 16px 20px 0; gap: 10px; overflow-wrap: anywhere; }
.detail-head h2 { margin: 0 0 6px; font-size: 17px; }
.detail-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin: 0; font-size: 12px; opacity: .9; }
.detail-nav { display: flex; flex-wrap: wrap; gap: 4px 8px; border-bottom: 1px solid color-mix(in srgb, currentColor 18%, transparent); }
.detail-nav button, .back-to-board { padding: 6px 10px; background: transparent; font: inherit; font-size: 13px; cursor: pointer;
  border: 0; border-bottom: 2px solid transparent; }
.detail-nav button[aria-pressed="true"] { border-bottom-color: #4b8d8e; background: color-mix(in srgb, #4ca6a0 12%, transparent); }
.plan-progress { margin-left: 3px; font-size: 12px; opacity: .75; }
.back-to-board { display: none; }
.detail-panel { flex: 1; min-height: 0; overflow: auto; padding: 0 0 14px; overscroll-behavior: contain; }
.overview { display: grid; align-content: start; gap: 10px; }
.description { margin: 0; padding: 10px 12px; border-radius: 7px; font-size: 13px; line-height: 1.6;
  white-space: pre-wrap; background: color-mix(in srgb, currentColor 5%, transparent); border: 1px solid color-mix(in srgb, currentColor 12%, transparent); }
.manage { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; padding: 9px 10px; border-radius: 7px;
  border: 1px solid color-mix(in srgb, #4b8d8e 38%, transparent); background: color-mix(in srgb, #4ca6a0 10%, transparent); }
.plan-box { display: grid; gap: 7px; padding: 10px 12px; border-radius: 7px; font-size: 13px;
  border: 1px solid color-mix(in srgb, currentColor 14%, transparent); background: color-mix(in srgb, currentColor 4%, transparent); }
.plan-head { display: flex; align-items: baseline; justify-content: space-between; gap: 8px; }
.plan-head h3 { margin: 0; font-size: 13px; }
.plan-head span { font-size: 12px; opacity: .75; }
.plan-summary { margin: 0; line-height: 1.55; white-space: pre-wrap; }
.plan-questions { margin: 0; padding-left: 18px; color: #9a6a1e; }
.plan-steps { margin: 0; padding: 0; list-style: none; display: grid; gap: 5px; }
.plan-steps li { display: grid; grid-template-columns: auto minmax(0, 1fr) auto; align-items: center; gap: 8px;
  padding: 5px 8px; border-radius: 5px; border: 1px solid color-mix(in srgb, currentColor 12%, transparent); }
.plan-steps small { grid-column: 1 / -1; opacity: .75; font-size: 12px; }
.step-state { padding: 1px 6px; border-radius: 999px; font-size: 11px; border: 1px solid color-mix(in srgb, currentColor 22%, transparent); white-space: nowrap; }
.plan-steps li[data-step="进行中"] .step-state { border-color: #5b83c2; color: #35578f; }
.plan-steps li[data-step="已完成"] .step-state { border-color: #4f9d6a; color: #2f6b45; }
.plan-steps li[data-step="失败"] .step-state, .plan-steps li[data-step="跳过"] .step-state { border-color: #c64242; color: #a13a3a; }
.step-title { font-weight: 600; }
.step-agent { font-size: 11px; opacity: .7; font-family: ui-monospace, monospace; white-space: nowrap; }
.discussion { display: flex; flex-direction: column; flex: 1; min-height: 0; }
.thread { flex: 1; min-height: 0; overflow: auto; padding: 6px 2px 12px; overscroll-behavior: contain; }
.message { display: flex; gap: 9px; margin-bottom: 14px; }
.message-detail { min-width: 0; max-width: 860px; font-size: 13px; overflow-wrap: anywhere; }
.message-detail > strong { display: block; margin-bottom: 4px; }
.message-detail small { font-weight: 400; opacity: .7; }
[data-agent="requirements"] { --agent-color: #a587df; }
[data-agent="implementation"] { --agent-color: #56b39f; }
[data-agent="review"] { --agent-color: #d982a2; }
[data-agent="investigator"] { --agent-color: #5b83c2; }
[data-agent="coordinator"] { --agent-color: #8c7ac2; }
[data-agent="verifier"] { --agent-color: #4f9d6a; }
.message[data-agent] .message-detail {
  padding: 8px 12px; border: 1px solid color-mix(in srgb, var(--agent-color) 47%, transparent);
  border-radius: 3px 11px 11px; background: color-mix(in srgb, var(--agent-color) 16%, var(--s-f1ede2));
}
.message.system .message-detail { opacity: .7; font-size: 12px; }
.plain-message { margin: 0; white-space: pre-wrap; line-height: 1.55; }
.markdown { overflow-x: auto; }
.mine .avatar { background: color-mix(in srgb, currentColor 12%, transparent); }
.avatar { display: grid; place-items: center; flex: 0 0 32px; width: 32px; height: 32px; border-radius: 8px; background: color-mix(in srgb, #4ca6a0 26%, transparent); }
.composer { display: grid; gap: 6px; padding: 10px 0 14px; border-top: 1px solid color-mix(in srgb, currentColor 14%, transparent); }
.composer textarea { resize: vertical; max-height: 160px; }
.composer-actions { display: flex; align-items: center; justify-content: space-between; gap: 8px; font-size: 12px; opacity: .85; }
.composer-actions button { flex: none; }
.error { margin: 0; color: #c64242; }
.memory-mask { position: fixed; inset: 0; z-index: 50; display: grid; place-items: center; padding: 24px;
  background: rgba(30, 30, 30, .35); }
.memory-card { width: min(820px, 100%); max-height: 82vh; display: flex; flex-direction: column;
  border-radius: 10px; background: var(--s-f1ede2, #f1ede2); color: inherit;
  border: 1px solid color-mix(in srgb, currentColor 22%, transparent); box-shadow: 0 16px 40px rgba(0, 0, 0, .22); }
.memory-head { display: flex; align-items: start; justify-content: space-between; gap: 12px; padding: 14px 18px;
  border-bottom: 1px solid color-mix(in srgb, currentColor 16%, transparent); }
.memory-head h2 { margin: 0 0 4px; font-size: 16px; }
.memory-head p { margin: 0; font-size: 12px; opacity: .75; }
.memory-body { display: grid; grid-template-columns: 190px minmax(0, 1fr); flex: 1; min-height: 0; }
.memory-agents { display: flex; flex-direction: column; gap: 4px; padding: 12px; overflow: auto;
  border-right: 1px solid color-mix(in srgb, currentColor 14%, transparent); }
.memory-agents button { display: grid; gap: 2px; padding: 7px 8px; text-align: left; border-radius: 6px;
  border: 1px solid transparent; background: transparent; cursor: pointer; font: inherit; font-size: 12px; color: inherit; }
.memory-agents button[aria-pressed="true"] { border-color: #4b8d8e; background: color-mix(in srgb, #4ca6a0 14%, transparent); }
.memory-agents small { opacity: .65; }
.memory-content { display: flex; flex-direction: column; gap: 10px; min-width: 0; padding: 14px 18px; overflow: auto; }
.memory-content h3 { margin: 0; font-size: 14px; }
.memory-content h3 small { display: block; margin-top: 3px; font-weight: 400; font-size: 12px; opacity: .7; }
.memory-list { margin: 0; padding: 0; list-style: none; display: grid; gap: 7px; }
.memory-list li { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 4px 10px; padding: 8px 10px;
  border-radius: 6px; border: 1px solid color-mix(in srgb, currentColor 14%, transparent); font-size: 13px; }
.memory-list li p { margin: 0; grid-column: 1 / -1; line-height: 1.55; white-space: pre-wrap; }
.memory-meta { font-size: 11px; opacity: .65; align-self: center; }
.memory-list li button { padding: 2px 9px; font-size: 12px; }
.memory-form { display: flex; gap: 8px; align-items: flex-end; margin-top: auto; }
.memory-form textarea { flex: 1; padding: 7px 9px; font: inherit; font-size: 13px; color: inherit; background: transparent;
  border-radius: 6px; border: 1px solid color-mix(in srgb, currentColor 26%, transparent); resize: vertical; }
.memory-form button { padding: 6px 14px; border-radius: 6px; border: 1px solid #4b8d8e; background: #235665;
  color: white; cursor: pointer; font: inherit; font-size: 13px; }
@media (max-width: 760px) {
  .memory-body { grid-template-columns: 1fr; }
  .memory-agents { flex-direction: row; flex-wrap: wrap; border-right: 0; border-bottom: 1px solid color-mix(in srgb, currentColor 14%, transparent); }
}
@container (max-width: 690px) {
  .lobby-body { grid-template-columns: minmax(0, 1fr); }
  .board-col { border-right: 0; }
  .lobby-body:not(.task-selected) .detail-col, .task-selected .board-col { display: none; }
  .back-to-board { display: block; align-self: flex-start; margin: 4px 4px 0; }
  .lobby-header { padding: 12px 14px; }
  .lobby-header p { display: none; }
  .detail { padding: 12px 14px 0; }
  .step-agent { white-space: normal; }
}
@container (max-width: 360px) {
  .lobby-header { flex-wrap: wrap; gap: 6px; }
  .plan-steps li { grid-template-columns: auto minmax(0, 1fr); }
  .step-agent { grid-column: 2; }
}
</style>
