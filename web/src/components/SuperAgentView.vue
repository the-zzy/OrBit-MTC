<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import AgentMessage from './AgentMessage.vue'
import PlanCard from './PlanCard.vue'
import { useAgentChat } from '../composables/useAgentChat'
import { usePlan } from '../composables/usePlan'
import { takeAttachments } from '../utils/chatFiles'

const emit = defineEmits(['leave'])
const planState = usePlan()
const { plan: currentPlan, busy: planBusy, error: planError } = planState

const chat = useAgentChat({ onPlan: (next) => planState.adopt(next) })
const { messages, sending, error, status, mode, source } = chat

const conversations = ref([])
const archived = ref([])
const railView = ref('chat')
const listError = ref('')
const draft = ref('')
const attachments = ref([])
const fileInput = ref(null)
const scroller = ref(null)
const input = ref(null)

const MODE_TABS = [
  { id: 'readonly', label: '对话', note: '问一句答一句，只读不改任何东西' },
  { id: 'plan', label: '计划', note: '收集任务、查清事实、出计划，你优化后定稿归档' },
]

const activeId = computed(() => chat.conversationId.value)
const canChat = computed(() => chat.canChat.value)
const isPlan = computed(() => mode.value === 'plan')
const isRegular = computed(() => status.value.admin === false)
const archivedView = computed(() => railView.value === 'tasks')
const visibleList = computed(() => (archivedView.value ? archived.value : conversations.value))
const railTitle = computed(() => (archivedView.value ? '历史任务' : '历史对话'))
const modeTabs = computed(() => {
  const available = status.value.modes || []
  if (!available.length) return MODE_TABS
  return MODE_TABS.filter((tab) => available.some((item) => item.id === tab.id))
})
const serverOptions = computed(() => status.value.libraries || [])
const quota = ref({ provider: '', label: '', kind: '', ok: false, headline: '', items: [], error: '' })
const quotaText = computed(() => {
  if (quota.value.ok) return quota.value.headline || '额度已读取'
  if (quota.value.error) return `${quota.value.label || '额度'}未知`
  return '额度…'
})
const quotaTitle = computed(() => {
  if (quota.value.ok) {
    const lines = (quota.value.items || []).map((item) => `${item.label}：${item.value}`)
    const at = quota.value.fetchedAt ? `更新于 ${quota.value.fetchedAt.replace('T', ' ')}` : ''
    return [quota.value.headline, ...lines, at].filter(Boolean).join('\n')
  }
  return quota.value.error || '还没查过额度'
})
const pickedLibrary = computed(() => serverOptions.value.find((item) => item.id === source.value) || null)
const planWritten = computed(() => {
  const plan = currentPlan.value
  if (!plan) return false
  return ['functions', 'procedures', 'userWords', 'coreRequest', 'defaultSolution', 'impactScope'].some((key) => String(plan[key] || '').trim())
})
const planOpen = ref(false)
const planAnchor = ref(null)
const planBox = ref({ top: 52, right: 16, maxHeight: 560 })
const planStatusLabel = computed(() => {
  const value = currentPlan.value?.status || ''
  if (isRegular.value && value === 'review') return '已交给管理员'
  return { collecting: '收集中', review: '待优化', archived: '已归档' }[value] || '收集中'
})

function placePlan() {
  const el = planAnchor.value
  if (!el) return
  const rect = el.getBoundingClientRect()
  planBox.value = {
    top: Math.round(rect.bottom + 8),
    right: Math.max(12, Math.round(window.innerWidth - rect.right)),
    maxHeight: Math.max(220, Math.round(window.innerHeight - rect.bottom - 20)),
  }
}

function togglePlan() {
  if (planOpen.value) {
    planOpen.value = false
    return
  }
  placePlan()
  planOpen.value = true
}

function onPlanKey(event) {
  if (event.key === 'Escape') planOpen.value = false
}

function setMode(id) {
  mode.value = id
}

function stamp(value) {
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return ''
  const now = new Date()
  const sameDay = date.toDateString() === now.toDateString()
  const pad = (number) => String(number).padStart(2, '0')
  return sameDay ? `${pad(date.getHours())}:${pad(date.getMinutes())}` : `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
}

async function loadQuota(force = false) {
  try {
    const response = await fetch(`/api/agent/billing${force ? '?force=1' : ''}`)
    if (!response.ok) throw new Error('查不到额度')
    quota.value = await response.json()
  } catch (err) {
    quota.value = { provider: '', label: '', kind: '', ok: false, headline: '', items: [], error: err instanceof Error ? err.message : '查不到额度' }
  }
}

// 额度轮询：60 秒一次，页面藏起来就停，露出来立刻补一次。
const QUOTA_POLL_MS = 60_000
let quotaTimer = null

function startQuotaPolling() {
  stopQuotaPolling()
  quotaTimer = window.setInterval(() => {
    if (document.hidden) return
    loadQuota(true)
  }, QUOTA_POLL_MS)
}

function stopQuotaPolling() {
  if (quotaTimer !== null) {
    window.clearInterval(quotaTimer)
    quotaTimer = null
  }
}

function onVisibilityChange() {
  if (document.hidden) {
    stopQuotaPolling()
    return
  }
  loadQuota(true)
  startQuotaPolling()
}

async function loadList() {
  try {
    const response = await fetch('/api/agent/conversations')
    if (!response.ok) throw new Error('读不到对话列表')
    const data = await response.json()
    conversations.value = data.conversations || []
    archived.value = data.archived || []
    listError.value = ''
  } catch (err) {
    listError.value = err instanceof Error ? err.message : '读不到对话列表'
  }
}

async function scrollToEnd() {
  await nextTick()
  if (scroller.value) scroller.value.scrollTop = scroller.value.scrollHeight
}

function startNew() {
  planOpen.value = false
  chat.newConversation()
  currentPlan.value = null
  draft.value = ''
  attachments.value = []
  nextTick(() => input.value?.focus())
}

function knownLibrary(id) {
  const name = String(id || '')
  return serverOptions.value.some((item) => item.id === name) ? name : ''
}

function libraryFromMessages(list) {
  const items = list || []
  for (let i = items.length - 1; i >= 0; i -= 1) {
    const timeline = items[i].timeline || []
    for (let j = timeline.length - 1; j >= 0; j -= 1) {
      const parts = String(timeline[j].rawName || '').split('__')
      if (parts[0] === 'mcp' && parts[1]) return parts[1]
    }
  }
  return ''
}

async function open(id) {
  if (id === activeId.value) return
  planOpen.value = false
  const opened = await chat.openConversation(id)
  if (!opened) return
  await afterOpen(opened, id)
}

// 打开之后统一做的事：认库、认模式、清输入。
async function afterOpen(opened, id) {
  currentPlan.value = null
  await planState.load(id)
  const next = knownLibrary(opened.source)
    || knownLibrary(libraryFromMessages(messages.value))
    || knownLibrary(currentPlan.value?.target?.mcp)
  if (next) source.value = next
  const modeIds = modeTabs.value.map((tab) => tab.id)
  if (opened.mode && modeIds.includes(opened.mode)) mode.value = opened.mode
  draft.value = ''
  attachments.value = []
  await scrollToEnd()
}

// 归档只是把这段对话收起来，文件还在，历史任务里能放回来。
async function archive(id) {
  try {
    const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}/archive`, { method: 'POST' })
    if (!response.ok) throw new Error('归档失败')
    if (id === activeId.value) startNew()
    await loadList()
  } catch (err) {
    listError.value = err instanceof Error ? err.message : '归档失败'
  }
}

async function restore(id) {
  try {
    const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}/unarchive`, { method: 'POST' })
    if (!response.ok) throw new Error('恢复失败')
    await loadList()
  } catch (err) {
    listError.value = err instanceof Error ? err.message : '恢复失败'
  }
}

function toggleRail() {
  railView.value = archivedView.value ? 'chat' : 'tasks'
}

async function addFiles(files) {
  const added = await takeAttachments(files, attachments.value, (message) => { error.value = message })
  if (added.length) {
    attachments.value = attachments.value.concat(added)
    error.value = ''
  }
}

function onPaste(event) {
  const files = [...(event.clipboardData?.files || [])]
  const usable = files.some((file) => String(file.type || '').startsWith('image/') || String(file.name || '').toLowerCase().endsWith('.md'))
  if (!usable) return
  event.preventDefault()
  addFiles(files)
}

function removeAttachment(index) {
  attachments.value.splice(index, 1)
}

const pickedModel = ref('')
const modelOpen = ref(false)
const slashIndex = ref(0)
const slashFolded = ref(false)
const models = computed(() => {
  const list = status.value.models || []
  if (list.length) return list
  return status.value.model ? [status.value.model] : []
})
const slashQuery = computed(() => {
  if (!draft.value.startsWith('/') || draft.value.includes('\n')) return null
  return draft.value.slice(1).trim().toLowerCase()
})
const slashOpen = computed(() => slashQuery.value !== null && !slashFolded.value)
const slashItems = computed(() => {
  const items = [
    { id: 'new', group: '对话', label: '新对话', note: '另起一段，不接上文', run: startNew },
    { id: 'library', group: '对话', label: '换库', note: '重新选这一轮要查的库', run: () => { source.value = '' } },
  ]
  if (messages.value.length && activeId.value) {
    items.push({ id: 'archive', group: '对话', label: '归档', note: '把这段对话收进历史任务', run: () => archive(activeId.value) })
    items.push({ id: 'export', group: '对话', label: '导出', note: '把这段对话存成 Markdown', run: exportChat })
  }
  for (const tab of modeTabs.value) {
    items.push({ id: `mode-${tab.id}`, group: '模式', label: tab.label, note: tab.note, run: () => setMode(tab.id) })
  }
  for (const name of models.value) {
    items.push({
      id: `model-${name}`,
      group: '模型',
      label: name,
      note: name === pickedModel.value ? '当前模型' : '换成这个模型',
      run: () => pickModel(name),
    })
  }
  const query = slashQuery.value
  if (!query) return items
  return items.filter((item) => `${item.group} ${item.label} ${item.note}`.toLowerCase().includes(query))
})

watch(models, (list) => {
  if (!list.includes(pickedModel.value)) pickedModel.value = list[0] || ''
})

watch(slashQuery, (value) => {
  slashIndex.value = 0
  if (value !== null) modelOpen.value = false
})

watch(draft, () => {
  slashFolded.value = false
})

function onComposerFocus() {
  if (draft.value.startsWith('/') && !draft.value.includes('\n')) slashFolded.value = false
}

function onPagePointer(event) {
  const target = event.target
  if (target instanceof Element && target.closest('.composer')) return
  slashFolded.value = true
  modelOpen.value = false
}

function pickModel(name) {
  pickedModel.value = name
  modelOpen.value = false
}

function openCommands() {
  modelOpen.value = false
  slashFolded.value = false
  if (!draft.value.startsWith('/')) draft.value = `/${draft.value}`
  nextTick(() => input.value?.focus())
}

function exportChat() {
  const lines = messages.value.map((message) => {
    if (message.role === 'user') return `## 你\n\n${message.content || ''}`
    const text = (message.timeline || []).filter((item) => item.kind === 'text').map((item) => item.text).join('')
    return `## AI\n\n${text}`
  })
  const blob = new Blob([lines.join('\n\n')], { type: 'text/markdown;charset=utf-8' })
  const link = document.createElement('a')
  link.href = URL.createObjectURL(blob)
  link.download = 'super-agent.md'
  link.click()
  URL.revokeObjectURL(link.href)
}

function runSlash(item) {
  draft.value = ''
  slashIndex.value = 0
  modelOpen.value = false
  item.run()
}

function onComposerKey(event) {
  if (slashOpen.value) {
    const items = slashItems.value
    if (event.key === 'ArrowDown') {
      event.preventDefault()
      slashIndex.value = items.length ? (slashIndex.value + 1) % items.length : 0
      return
    }
    if (event.key === 'ArrowUp') {
      event.preventDefault()
      slashIndex.value = items.length ? (slashIndex.value - 1 + items.length) % items.length : 0
      return
    }
    if (event.key === 'Escape') {
      event.preventDefault()
      draft.value = ''
      return
    }
    if (event.key === 'Enter' && !event.shiftKey) {
      event.preventDefault()
      const item = items[slashIndex.value]
      if (item) runSlash(item)
      return
    }
  }
  if (event.key === 'Enter' && !event.shiftKey) {
    event.preventDefault()
    send()
  }
}

async function send() {
  if (slashOpen.value) {
    const item = slashItems.value[slashIndex.value]
    if (item) runSlash(item)
    return
  }
  const text = draft.value.trim()
  const pending = attachments.value.slice()
  const shots = pending.filter((item) => item.kind !== 'markdown')
  const docs = pending.filter((item) => item.kind === 'markdown')
  if ((!text && !pending.length) || sending.value) return
  if (!source.value) {
    error.value = '先选一个库：基板、总装、光元WMS 或 光元MES。'
    return
  }
  if (!canChat.value) {
    await chat.loadStatus()
    if (!chat.canChat.value) return
  }
  // 计划模式先把库记到任务卡上。卡的内容由助手写，不让人开一张空卡。
  if (isPlan.value && !currentPlan.value) {
    await planState.create(chat.conversationId.value, text.slice(0, 40), source.value)
  }
  draft.value = ''
  attachments.value = []
  await chat.send(text, scrollToEnd, shots, docs, pickedModel.value)
  await scrollToEnd()
}

function pickLibrary(id) {
  source.value = id
  error.value = ''
  nextTick(() => input.value?.focus())
}

async function savePlan(value) {
  await planState.save(value)
}

async function submitPlan(value) {
  await planState.save({ ...value, handoff: true })
  await planState.submit()
}

async function completePlan(value) {
  await planState.save(value)
  await planState.complete()
}

function stop() {
  chat.stop()
}

function ask(text) {
  draft.value = text
  send()
}

watch(() => chat.savedTick.value, () => {
  loadList()
  loadQuota()
  scrollToEnd()
})

// 切到计划模式时，把这段对话已有的计划捞出来。
watch(isPlan, async (on) => {
  if (!on) {
    planOpen.value = false
    return
  }
  if (currentPlan.value) return
  await planState.load(chat.conversationId.value)
})

watch(planWritten, (on) => {
  if (!on) planOpen.value = false
})

watch(planOpen, (on) => {
  if (on) {
    window.addEventListener('resize', placePlan)
    window.addEventListener('keydown', onPlanKey)
  } else {
    window.removeEventListener('resize', placePlan)
    window.removeEventListener('keydown', onPlanKey)
  }
})

onUnmounted(() => {
  window.removeEventListener('resize', placePlan)
  window.removeEventListener('keydown', onPlanKey)
  window.removeEventListener('pointerdown', onPagePointer)
  window.removeEventListener('visibilitychange', onVisibilityChange)
  stopQuotaPolling()
})

onMounted(async () => {
  window.addEventListener('pointerdown', onPagePointer)
  window.addEventListener('visibilitychange', onVisibilityChange)
  await chat.loadStatus()
  await loadList()
  loadQuota()
  startQuotaPolling()
  // 刷新页面后回到上一段对话，别让人以为正在做的事丢了。
  const restored = await chat.restoreSession()
  if (restored) await afterOpen(restored, chat.conversationId.value)
})
</script>

<template>
  <section class="agent-page">
    <aside class="rail">
      <button type="button" class="new" @click="startNew">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14" /></svg>
        新对话
      </button>
      <p class="rail-title">{{ railTitle }}</p>
      <div class="rail-list">
        <button
          v-for="item in visibleList"
          :key="item.id"
          type="button"
          class="entry"
          :class="{ on: item.id === activeId }"
          @click="open(item.id)"
        >
          <strong>{{ item.title }}</strong>
          <span class="entry-meta">{{ archivedView ? `归档于 ${stamp(item.archivedAt)}` : stamp(item.updatedAt) }} · {{ item.turns }} 轮</span>
          <span class="entry-acts">
            <span
              v-if="!archivedView"
              class="entry-act"
              role="button"
              title="归档这段对话"
              @click.stop="archive(item.id)"
            >归档</span>
            <span
              v-else
              class="entry-act"
              role="button"
              title="放回历史对话"
              @click.stop="restore(item.id)"
            >恢复</span>
          </span>
        </button>
        <p v-if="!visibleList.length" class="rail-empty">
          {{ archivedView ? '还没有归档的对话。' : '还没有历史对话，发第一句就会存下来。' }}
        </p>
      </div>
      <p v-if="listError" class="rail-error">{{ listError }}</p>
      <button type="button" class="rail-foot" :class="{ on: archivedView }" @click="toggleRail">
        <span>{{ archivedView ? '返回历史对话' : '历史任务' }}</span>
        <span class="count">{{ archived.length }}</span>
      </button>
    </aside>

    <div class="main">
      <header class="head">
        <div class="head-info">
          <button type="button" class="bench" @click="emit('leave')">工作台</button>
          <strong>super-agent</strong>
          <span>{{ status.model || '模型未接入' }} · {{ pickedLibrary ? pickedLibrary.label : '请先选库' }}</span>
          <button v-if="pickedLibrary" type="button" class="change-lib" @click="source = ''">换库</button>
        </div>
        <div class="head-right">
          <div v-if="isPlan && planWritten" class="plan-dock">
            <button
              ref="planAnchor"
              type="button"
              class="plan-chip"
              :class="{ on: planOpen }"
              :aria-expanded="planOpen"
              :title="currentPlan?.title || '任务卡'"
              @click="togglePlan"
            >
              <span>任务卡</span>
              <span v-if="currentPlan?.title" class="chip-title">{{ currentPlan.title }}</span>
              <span class="chip-badge" :class="currentPlan?.status || 'collecting'">{{ planStatusLabel }}</span>
            </button>
            <div v-show="planOpen" class="plan-shade" @click="planOpen = false"></div>
            <div
              v-show="planOpen"
              class="plan-pop"
              role="dialog"
              aria-label="任务卡"
              :style="{ top: planBox.top + 'px', right: planBox.right + 'px', maxHeight: planBox.maxHeight + 'px' }"
            >
              <PlanCard
                :plan="currentPlan"
                :libraries="serverOptions"
                :readonly="isRegular"
                :busy="planBusy"
                :error="planError"
                @save="savePlan"
                @submit="submitPlan"
                @reopen="planState.reopen()"
                @complete="completePlan"
              />
            </div>
          </div>
          <div class="tabs" role="tablist">
            <button
              v-for="tab in modeTabs"
              :key="tab.id"
              type="button"
              role="tab"
              :aria-selected="mode === tab.id"
              :class="{ on: mode === tab.id }"
              :title="tab.note"
              @click="setMode(tab.id)"
            >
              {{ tab.label }}
            </button>
          </div>
          <span class="lock" title="工作台只开放只读：能查库、读代码，不能改文件或执行命令">只读</span>
          <button
            type="button"
            class="quota"
            :class="{ off: !quota.ok }"
            :title="quotaTitle"
            @click="loadQuota(true)"
          >
            {{ quotaText }}
          </button>
          <span class="live" :class="{ off: !canChat }">{{ canChat ? '可用' : '未接入' }}</span>
        </div>
      </header>

      <div ref="scroller" class="feed" :class="{ choose: !messages.length }" aria-live="polite">
        <div v-if="!pickedLibrary && !messages.length" class="library-pick">
          <h3>先选一个库</h3>
          <p v-if="isRegular">选好正式库，把问题发过来。助手自己写任务卡，交给管理员处理。</p>
          <p v-else>选好正式库再开始。助手写好任务卡，你按卡解决问题。</p>
          <div class="library-choices">
            <button
              v-for="item in serverOptions"
              :key="item.id"
              type="button"
              @click="pickLibrary(item.id)"
            >
              {{ item.label }}
            </button>
          </div>
        </div>
        <div v-else-if="!messages.length" class="welcome">
          <template v-if="isPlan && isRegular">
            <h3>要提什么需求？</h3>
            <p>这一轮只看{{ pickedLibrary.label }}。把要改的事发过来。没说清的地方和做起来会卡住的点，助手会问你；问完再写成任务卡交给管理员。</p>
            <div class="suggestions">
              <button type="button" @click="ask('某个功能的提示想改一下，先看现在能不能做')">改提示</button>
              <button type="button" @click="ask('报检想加一个校验，看现有功能是否可行')">加校验</button>
              <button type="button" @click="ask('入库想少扫一次，看现有页面能不能做到')">少一步</button>
            </div>
          </template>
          <template v-else-if="isPlan">
            <h3>要处理什么任务？</h3>
            <p>这一轮只看{{ pickedLibrary.label }}。说清需求，助手查完事实自己写任务卡。你按这张卡解决问题。</p>
            <div class="suggestions">
              <button type="button" @click="ask('某批号报检没推到 QMS，查清原因并写成任务卡')">排查问题</button>
              <button type="button" @click="ask('加一个订单自动完成的功能，写成任务卡')">新功能</button>
              <button type="button" @click="ask('梳理装箱合盘校验现在怎么做，写成任务卡')">梳理现状</button>
            </div>
          </template>
          <template v-else>
            <h3>要做什么？</h3>
            <p>这一轮只查{{ pickedLibrary.label }}，也能读仓库、接着历史对话往下干。只读模式，不会改动任何东西。</p>
            <div class="suggestions">
              <button type="button" @click="ask('最近有哪些功能？')">看看功能</button>
              <button type="button" @click="ask('帮我梳理一下当前项目里 skills 有哪些')">盘点技能</button>
              <button type="button" @click="ask('查一下 SysMetadata 前 5 条')">查一条数据</button>
            </div>
          </template>
          <p v-if="!canChat" class="setup">模型还没接入，检查 secrets/llm.env。</p>
        </div>

        <article v-for="(message, index) in messages" :key="index" class="turn" :class="message.role">
          <span class="role">{{ message.role === 'user' ? '你' : 'AI' }}</span>
          <div v-if="message.role === 'assistant'" class="body">
            <AgentMessage :message="message" :quiet="isRegular && isPlan" :hide-json="isPlan" :quota="quota" />
            <div v-if="sending && index === messages.length - 1 && !message.timeline?.length" class="working">
              正在思考…
            </div>
          </div>
          <div v-else class="body user-body">
            <div v-if="message.images?.length" class="shots">
              <img v-for="(shot, shotIndex) in message.images" :key="shotIndex" :src="shot.url || shot.preview" alt="附件图片" />
            </div>
            <div v-if="message.files?.length" class="docs">
              <span v-for="(file, fileIndex) in message.files" :key="fileIndex">{{ file.name }}</span>
            </div>
            <div v-if="message.content">{{ message.content }}</div>
          </div>
        </article>

      </div>

      <p v-if="error" class="error" role="alert">{{ error }}</p>

      <div v-if="messages.length && !pickedLibrary" class="resume-lib">
        <span>接着这段对话，先选一个库</span>
        <button
          v-for="item in serverOptions"
          :key="item.id"
          type="button"
          @click="pickLibrary(item.id)"
        >
          {{ item.label }}
        </button>
      </div>

      <div class="composer">
        <div v-if="slashOpen" class="slash" role="listbox" aria-label="命令">
          <template v-for="(item, index) in slashItems" :key="item.id">
            <p v-if="index === 0 || item.group !== slashItems[index - 1].group" class="slash-group">{{ item.group }}</p>
            <button type="button" :class="{ on: index === slashIndex }" @mousedown.prevent="runSlash(item)">
              <strong>{{ item.label }}</strong>
              <span>{{ item.note }}</span>
            </button>
          </template>
          <p v-if="!slashItems.length" class="slash-empty">没有这条命令</p>
        </div>
        <div v-if="modelOpen" class="model-menu">
          <button
            v-for="name in models"
            :key="name"
            type="button"
            :class="{ on: name === pickedModel }"
            @click="pickModel(name)"
          >
            {{ name }}
          </button>
        </div>
        <div v-if="attachments.length" class="pending-shots">
          <span v-for="(item, index) in attachments" :key="index" class="shot" :class="{ markdown: item.kind === 'markdown' }">
            <img v-if="item.kind !== 'markdown'" :src="item.preview" alt="" />
            <span v-else class="file-name">{{ item.name }}</span>
            <button type="button" :aria-label="item.kind === 'markdown' ? '移除文件' : '移除图片'" title="移除" @click="removeAttachment(index)">×</button>
          </span>
        </div>
        <div class="composer-row">
          <button type="button" class="slash-btn" title="命令" aria-label="命令" @click="openCommands">/</button>
          <textarea
            ref="input"
            v-model="draft"
            rows="3"
            :placeholder="!pickedLibrary ? '先在中间选一个库' : '问点什么，输入 / 打开命令'"
            :disabled="sending || !source"
            @paste="onPaste"
            @focus="onComposerFocus"
            @keydown="onComposerKey"
          ></textarea>
          <div class="model-pick">
            <button type="button" class="model-btn" :disabled="!models.length || sending" @click="modelOpen = !modelOpen">
              {{ pickedModel || '模型' }}
            </button>
          </div>
          <button type="button" class="attach" :disabled="sending || !source" aria-label="添加图片或 Markdown" title="添加图片或 Markdown" @click="fileInput?.click()">
            <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="5" width="16" height="14" rx="2" /><circle cx="9" cy="10" r="1.4" /><path d="m8 16 2.5-2.5 2 2L16 12l4 4" /></svg>
          </button>
          <input ref="fileInput" class="file" type="file" accept="image/png,image/jpeg,image/gif,image/webp,.md,text/markdown" multiple @change="addFiles($event.target.files); $event.target.value = ''" />
          <button v-if="sending" type="button" class="send stop" aria-label="停止" title="停止" @click="stop">
            <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="7" y="7" width="10" height="10" rx="1" /></svg>
          </button>
          <button v-else type="button" class="send" :disabled="(!draft.trim() && !attachments.length) || !source" aria-label="发送" title="发送" @click="send">
            <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m4 4 17 8-17 8 3-8zM7 12h14" /></svg>
          </button>
        </div>
      </div>
      <p class="foot">/ 打开命令 · 右边可换模型 · Enter 发送</p>
    </div>
  </section>
</template>

<style scoped>
.agent-page {
  height: 100%;
  min-height: 0;
  display: grid;
  grid-template-columns: 250px minmax(0, 1fr);
  gap: 12px;
  padding: 12px;
  background: #e7e0d2;
}

.rail {
  display: flex;
  flex-direction: column;
  min-height: 0;
  padding: 12px;
  border: 1px solid #d4c6b4;
  border-radius: 2px;
  background: #f4efe4;
}

.new {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 8px 10px;
  border: 1px solid #3f5748;
  border-radius: 2px;
  background: #496552;
  color: #fff;
  font-size: 13px;
  cursor: pointer;
}

.new svg { width: 14px; height: 14px; fill: none; stroke: currentColor; stroke-width: 2; stroke-linecap: round; }

.rail-title {
  margin: 14px 4px 6px;
  color: #6f6256;
  font-size: 12px;
}

.rail-list {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 3px;
}

.entry {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 2px;
  width: 100%;
  min-width: 0;
  overflow: hidden;
  padding: 8px 58px 8px 9px;
  border: 0;
  border-radius: 2px;
  background: transparent;
  color: #3d342b;
  text-align: left;
  cursor: pointer;
}

.entry:hover { background: #ece4d7; }
.entry.on { background: #e4dccd; }

.entry strong {
  min-width: 0;
  overflow: hidden;
  font-size: 12.5px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.entry-meta { color: #8a7d6f; font-size: 11px; }

.entry-acts {
  position: absolute;
  top: 6px;
  right: 7px;
  display: flex;
  align-items: center;
  gap: 4px;
}

.entry-act {
  padding: 1px 5px;
  border: 1px solid #d4c6b4;
  border-radius: 3px;
  background: #fdfaf3;
  color: #6f6256;
  font-size: 10.5px;
  line-height: 1.5;
  cursor: pointer;
}

.entry-act:hover { border-color: #a9b8a5; background: #e2ecdf; color: #3f6a48; }

.rail-empty, .rail-error { margin: 6px 4px; color: #8a7d6f; font-size: 12px; line-height: 1.5; }
.rail-error { color: #8a3b32; }

.rail-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  margin-top: 8px;
  padding: 7px 9px;
  border: 1px solid #d4c6b4;
  border-radius: 2px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 12.5px;
  cursor: pointer;
}

.rail-foot:hover { border-color: #a9b8a5; background: #f1ece1; }
.rail-foot.on { border-color: #3f5748; background: #496552; color: #fff; }

.rail-foot .count {
  padding: 1px 7px;
  border-radius: 999px;
  background: #efe8db;
  color: #6f6256;
  font-size: 11px;
}

.rail-foot.on .count { background: #3f5748; color: #fff; }

.main {
  display: flex;
  flex-direction: column;
  min-height: 0;
  overflow: hidden;
  border: 1px solid #d4c6b4;
  border-radius: 2px;
  background: #f7f2e8;
}

.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 16px;
  border-bottom: 1px solid #e2d9c9;
}

.head-info { display: flex; align-items: baseline; gap: 10px; min-width: 0; }
.bench {
  flex: none;
  padding: 0;
  border: 0;
  background: none;
  color: #6f6256;
  font-size: 12px;
  text-decoration: underline;
  text-underline-offset: 3px;
  cursor: pointer;
}
.bench:hover { color: #3d342b; }
.head-info strong { font-size: 15px; font-weight: 650; }
.head-info span { overflow: hidden; color: #6f6256; font-size: 12px; text-overflow: ellipsis; white-space: nowrap; }

.change-lib {
  padding: 0;
  border: 0;
  background: none;
  color: #496552;
  font-size: 12px;
  text-decoration: underline;
  cursor: pointer;
}

.live {
  padding: 3px 9px;
  border-radius: 999px;
  background: #e2ecdf;
  color: #3f6a48;
  font-size: 11px;
}

.live.off { background: #f0e2df; color: #8a3b32; }

.feed {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 16px 18px;
  scroll-behavior: smooth;
}

.feed.choose { display: flex; flex-direction: column; }

.library-pick,
.feed.choose .welcome {
  flex: 1;
  display: flex;
  flex-direction: column;
  justify-content: center;
}

.library-pick {
  gap: 8px;
  padding: 28px 6px;
}

.library-pick h3 { margin: 0; font-size: 17px; }
.library-pick p { margin: 0 0 8px; color: #6f6256; font-size: 13px; line-height: 1.6; }

.library-choices { display: flex; flex-wrap: wrap; gap: 10px; }

.library-choices button {
  min-width: 108px;
  padding: 12px 18px;
  border: 1px solid #d4c6b4;
  border-radius: 2px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 15px;
  cursor: pointer;
}

.library-choices button:hover { border-color: #3f5748; background: #e2ecdf; }

.welcome { padding: 26px 6px; }
.welcome h3 { margin: 0 0 6px; font-size: 17px; }
.welcome p { margin: 0 0 14px; color: #6f6256; font-size: 13px; }
.suggestions { display: flex; flex-wrap: wrap; gap: 8px; }

.suggestions button {
  width: auto;
  padding: 6px 11px;
  border: 1px solid #d4c6b4;
  border-radius: 999px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 12.5px;
  cursor: pointer;
}

.suggestions button:hover { border-color: #a9b8a5; background: #f1ece1; }
.setup { margin-top: 16px; color: #8a3b32; }

.turn {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  margin-bottom: 14px;
}

.turn.user { flex-direction: row-reverse; }

.role {
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  flex: none;
  border-radius: 8px;
  background: #e5eadf;
  color: #496552;
  font-size: 10px;
  font-weight: 700;
}

.turn.user .role { background: #e8e0d4; color: #6f6256; }

.body {
  flex: 1;
  max-width: calc(100% - 40px);
  padding: 10px 12px;
  border-radius: 4px 12px 12px 12px;
  background: #f0ece3;
  overflow-wrap: anywhere;
}

.user-body {
  flex: 0 1 auto;
  max-width: 68%;
  border-radius: 12px 4px 12px 12px;
  background: #496552;
  color: #fff;
  white-space: pre-wrap;
  font-size: 13.5px;
  line-height: 1.65;
}

.shots { display: flex; flex-wrap: wrap; gap: 6px; }
.shots + div { margin-top: 6px; }
.shots img { max-width: 180px; max-height: 140px; border-radius: 6px; object-fit: cover; background: #fff; }

.working {
  display: flex;
  align-items: center;
  gap: 7px;
  color: #8a7d6f;
  font-size: 13px;
}

.working::before {
  content: '';
  width: 7px;
  height: 7px;
  flex: none;
  border-radius: 50%;
  background: #496552;
  animation: working-pulse 1.1s ease-in-out infinite;
}

@keyframes working-pulse {
  0%, 100% { opacity: 1; transform: scale(1); }
  50% { opacity: 0.35; transform: scale(0.7); }
}

@media (prefers-reduced-motion: reduce) {
  .working::before { animation: none; }
}

.error { margin: 0; padding: 8px 16px; color: #8a3b32; font-size: 12.5px; }

.resume-lib {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  margin: 10px 16px 0;
  color: #6f6256;
  font-size: 12.5px;
}

.resume-lib button {
  width: auto;
  padding: 4px 10px;
  border: 1px solid #d4c6b4;
  border-radius: 999px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 12.5px;
  cursor: pointer;
}

.resume-lib button:hover { border-color: #3f5748; background: #e2ecdf; }

.head-right { display: flex; align-items: center; gap: 8px; flex: none; }

.plan-dock { position: relative; }

.plan-chip {
  position: relative;
  z-index: 42;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  max-width: 280px;
  padding: 3px 4px 3px 10px;
  border: 1px solid #d4c6b4;
  border-radius: 999px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 12px;
  cursor: pointer;
}

.plan-chip:hover,
.plan-chip.on { border-color: #3f5748; background: #e2ecdf; }

.chip-title {
  min-width: 0;
  overflow: hidden;
  color: #6f6256;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.chip-badge {
  flex: none;
  padding: 2px 7px;
  border-radius: 999px;
  background: #efe8db;
  color: #6f6256;
  font-size: 11px;
}

.chip-badge.review { background: #e2ecdf; color: #3f6a48; }
.chip-badge.archived { background: #dfe4ea; color: #46566b; }

.plan-shade {
  position: fixed;
  inset: 0;
  z-index: 40;
  background: transparent;
}

.plan-pop {
  position: fixed;
  z-index: 41;
  width: min(460px, calc(100vw - 28px));
  overflow: auto;
  border: 1px solid #d4c6b4;
  border-radius: 4px;
  background: #f7f2e8;
  box-shadow: 0 12px 28px rgba(61, 52, 43, 0.16);
}

.plan-pop :deep(.plan-card) {
  margin: 0;
  border: 0;
  border-radius: 0;
  background: transparent;
}

.tabs {
  display: flex;
  flex: none;
  padding: 2px;
  border: 1px solid #d4c6b4;
  border-radius: 999px;
  background: #efe8db;
}

.tabs button {
  padding: 3px 12px;
  border: 0;
  border-radius: 999px;
  background: transparent;
  color: #6f6256;
  font-size: 12px;
  cursor: pointer;
}

.tabs button.on {
  background: #496552;
  color: #fff;
}

.lock {
  padding: 3px 9px;
  border: 1px solid #d4c6b4;
  border-radius: 999px;
  background: #efe8db;
  color: #6f6256;
  font-size: 11px;
}

.quota {
  max-width: 220px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: 3px 9px;
  border: 1px solid #c9d6cd;
  border-radius: 999px;
  background: #eef3ee;
  color: #4a6b57;
  font-size: 11px;
  cursor: pointer;
}

.quota.off { background: #f0eae2; border-color: #d4c6b4; color: #8a7d6f; }

.composer {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin: 12px 16px 0;
  padding: 6px 6px 6px 10px;
  border: 1px solid #d4c6b4;
  border-radius: 10px;
  background: #fdfaf3;
}

.slash, .model-menu {
  position: absolute;
  right: 0;
  bottom: calc(100% + 8px);
  left: 0;
  z-index: 5;
  max-height: 280px;
  overflow: auto;
  padding: 6px;
  border: 1px solid #d4c6b4;
  border-radius: 10px;
  background: #fdfaf3;
  box-shadow: 0 10px 28px rgba(61, 52, 43, 0.12);
}
.model-menu { left: auto; min-width: 220px; }
.slash-group {
  margin: 6px 8px 2px;
  color: #8a7d6f;
  font-size: 11px;
}
.slash button, .model-menu button {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 12px;
  width: 100%;
  padding: 7px 8px;
  border: 0;
  border-radius: 6px;
  background: transparent;
  color: #3d342b;
  text-align: left;
  cursor: pointer;
}
.slash button.on, .slash button:hover, .model-menu button.on, .model-menu button:hover { background: #efe8db; }
.slash button strong { font-size: 13px; font-weight: 650; }
.slash button span, .slash-empty { color: #8a7d6f; font-size: 12px; }
.slash-empty { margin: 6px 8px; }

.slash-btn, .model-btn {
  display: grid;
  place-items: center;
  flex: none;
  height: 34px;
  border: 1px solid #d4c6b4;
  border-radius: 8px;
  background: #fff;
  color: #3d342b;
  cursor: pointer;
}
.slash-btn { width: 34px; font-weight: 650; }
.model-btn {
  max-width: 180px;
  padding: 0 10px;
  overflow: hidden;
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.model-btn:disabled, .slash-btn:disabled { color: #b3a795; cursor: default; }

.composer-row { display: flex; align-items: flex-end; gap: 8px; }

.pending-shots { display: flex; flex-wrap: wrap; gap: 6px; }

.shot { position: relative; display: block; }
.shot img { display: block; width: 52px; height: 52px; object-fit: cover; border-radius: 4px; }
.shot.markdown {
  display: flex;
  align-items: center;
  max-width: 180px;
  height: 28px;
  padding: 0 16px 0 8px;
  border: 1px solid #d4c6b4;
  border-radius: 6px;
  background: #fff;
  font-size: 12px;
}
.shot.markdown .file-name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.docs { display: flex; flex-wrap: wrap; gap: 6px; }
.docs span {
  padding: 2px 8px;
  border: 1px solid #d4c6b4;
  border-radius: 6px;
  background: #fff;
  font-size: 12px;
}
.shot button {
  position: absolute;
  top: -4px;
  right: -4px;
  width: 16px;
  height: 16px;
  border: 0;
  border-radius: 8px;
  background: #3d342b;
  color: #fff;
  font-size: 12px;
  line-height: 1;
  cursor: pointer;
}

.attach {
  display: grid;
  place-items: center;
  width: 34px;
  height: 34px;
  flex: none;
  border: 1px solid #d4c6b4;
  border-radius: 8px;
  background: #efe8db;
  color: #4a4036;
  cursor: pointer;
}
.attach:disabled { color: #b3a795; cursor: default; }
.attach svg { width: 17px; height: 17px; fill: none; stroke: currentColor; stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }
.file { display: none; }

.composer textarea {
  flex: 1;
  min-height: 44px;
  max-height: 150px;
  padding: 4px 0;
  border: 0;
  outline: none;
  background: transparent;
  color: #3d342b;
  font: inherit;
  font-size: 13.5px;
  line-height: 1.6;
  resize: none;
}

.send {
  display: grid;
  place-items: center;
  width: 34px;
  height: 34px;
  flex: none;
  border: 0;
  border-radius: 8px;
  background: #496552;
  color: #fff;
  cursor: pointer;
}

.send:disabled { background: #cfc8ba; cursor: default; }
.send.stop { background: #8a4a42; }
.send svg { width: 17px; height: 17px; fill: none; stroke: currentColor; stroke-width: 1.8; stroke-linecap: round; stroke-linejoin: round; }

.foot { margin: 8px 16px 12px; color: #8a7d6f; font-size: 11px; }

@media (max-width: 900px) {
  .agent-page { height: 100%; grid-template-columns: 1fr; }
  .rail { max-height: 200px; }
  .chip-title { display: none; }
}
</style>
