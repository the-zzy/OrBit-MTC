<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import AgentMessage from './AgentMessage.vue'
import OperationStatus from './OperationStatus.vue'
import DeploymentReview from './DeploymentReview.vue'
import PlanCard from './PlanCard.vue'
import { useAgentChat, MAX_CONVERSATIONS } from '../composables/useAgentChat'
import { usePlan } from '../composables/usePlan'
import { takeAttachments, isTextFile, isExcelFile, ACCEPT } from '../utils/chatFiles'
import { useTheme } from '../composables/useTheme'

const props = defineProps({
  // 进助手前在看的那一页，提问时一起带给模型。
  getContext: { type: Function, default: () => ({}) },
})
const emit = defineEmits(['leave'])
const { dark, toggle: toggleTheme } = useTheme()
const planState = usePlan()
const { plan: currentPlan, busy: planBusy, error: planError } = planState

const chat = useAgentChat({
  getContext: () => props.getContext(),
  onPlan: (next) => planState.adopt(next),
})
const { messages, sending, error, status, mode, modes: modeTabs, source, runningCount, isRunning, openStates } = chat
const maxSlots = MAX_CONVERSATIONS

const conversations = ref([])
const archived = ref([])
// 归档或删掉的，本机这份先藏起来：归档完就该马上不见，不等服务器绕一圈。
const hiddenNow = ref(new Set())
const railView = ref('chat')
const listError = ref('')
const draft = ref('')
const attachments = ref([])
const fileInput = ref(null)
const scroller = ref(null)
const input = ref(null)
const deploymentReview = ref(null)

// 输入框高度：内容多了会自动长高，长到上限就自己滚动。
// 用户可以拖右上角的把手改高度，拖过的值记住，下次打开还在。
const COMPOSER_HEIGHT_KEY = 'orbit-agent-composer-height'
const DEFAULT_COMPOSER_HEIGHT = 150
const MIN_COMPOSER_HEIGHT = 60
// 0 表示没手动拖过，跟着内容走；大于 0 就是用户定死的高度。
const manualHeight = ref(0)
const composerMaxHeight = ref(DEFAULT_COMPOSER_HEIGHT)
let resizeState = null

function clampComposerHeight(value) {
  const cap = Math.max(240, Math.round(window.innerHeight * 0.6))
  return Math.min(cap, Math.max(MIN_COMPOSER_HEIGHT, Math.round(value)))
}

function loadComposerHeight() {
  try {
    const saved = Number(localStorage.getItem(COMPOSER_HEIGHT_KEY))
    if (saved > 0) {
      manualHeight.value = clampComposerHeight(saved)
      composerMaxHeight.value = manualHeight.value
    }
  } catch {
    manualHeight.value = 0
    composerMaxHeight.value = DEFAULT_COMPOSER_HEIGHT
  }
}

function saveComposerHeight() {
  try {
    localStorage.setItem(COMPOSER_HEIGHT_KEY, String(manualHeight.value))
  } catch {
    // 隐私模式下写不进去，忽略即可。
  }
}

// 内容多了自动长高，到上限为止；手动拖过高度就按用户定的来，超出的部分自己滚。
function autoGrowComposer() {
  const el = input.value
  if (!el) return
  if (manualHeight.value > 0) {
    el.style.height = `${manualHeight.value}px`
    return
  }
  el.style.height = 'auto'
  const next = Math.min(el.scrollHeight, composerMaxHeight.value)
  el.style.height = `${next}px`
}

function currentComposerHeight() {
  if (manualHeight.value > 0) return manualHeight.value
  return input.value?.offsetHeight || DEFAULT_COMPOSER_HEIGHT
}

function startComposerResize(event) {
  if (event.button !== 0) return
  event.preventDefault()
  resizeState = { startY: event.clientY, startHeight: currentComposerHeight() }
  window.addEventListener('pointermove', onComposerResize)
  window.addEventListener('pointerup', endComposerResize)
}

function onComposerResize(event) {
  if (!resizeState) return
  // 往上拖变高，往下拖变矮。
  manualHeight.value = clampComposerHeight(resizeState.startHeight - (event.clientY - resizeState.startY))
  composerMaxHeight.value = manualHeight.value
  autoGrowComposer()
}

function endComposerResize() {
  resizeState = null
  window.removeEventListener('pointermove', onComposerResize)
  window.removeEventListener('pointerup', endComposerResize)
  saveComposerHeight()
}

function nudgeComposerHeight(delta) {
  manualHeight.value = clampComposerHeight(currentComposerHeight() + delta)
  composerMaxHeight.value = manualHeight.value
  saveComposerHeight()
  autoGrowComposer()
}

// 双击把手：回到跟着内容走的样子。
function resetComposerHeight() {
  manualHeight.value = 0
  composerMaxHeight.value = DEFAULT_COMPOSER_HEIGHT
  saveComposerHeight()
  autoGrowComposer()
}
const deploymentMention = '@部署记录'
const matchesDeploymentMention = computed(() => {
  const query = draft.value.trim()
  return query.startsWith('@') && deploymentMention.startsWith(query)
})
const deploymentMentionOpen = computed(() => status.value.admin === true && matchesDeploymentMention.value)

function openDeploymentReview() {
  draft.value = ''
  deploymentReview.value?.show()
}

// 权限面板的图标：计划=清单，开发=代码括号，管理员开发=闪电。
const PERM_ICONS = {
  plan: 'M9 4h6a1 1 0 0 1 1 1v1H8V5a1 1 0 0 1 1-1zM6 7h12v13H6zM9 11h6M9 15h4',
  dev: 'M8 6 3 12l5 6M16 6l5 6-5 6',
  admin: 'M13 2 4 14h6l-1 8 9-12h-6l1-8z',
}

const activeId = computed(() => chat.conversationId.value)
const canChat = computed(() => chat.canChat.value)
const isPlan = computed(() => mode.value === 'plan')
const isDev = computed(() => mode.value === 'dev')
const isAdminDev = computed(() => mode.value === 'admin')
// 只有计划档必须先选一套正式库。
const needsLibrary = computed(() => isPlan.value)
const isRegular = computed(() => status.value.admin === false)
const archivedView = computed(() => railView.value === 'tasks')
// 归档区里的对话不在历史对话里显示。正在跑的那段还没落盘，
// 先归到本机这一份，等它跑完再进服务器列表。
const hiddenIds = computed(() => {
  const set = new Set(hiddenNow.value)
  archived.value.forEach((item) => set.add(item.id))
  return set
})
// 本机开着、还没落盘的对话（第一轮在跑）也要列出来，不然切不回去。
const localList = computed(() => {
  const known = new Set(conversations.value.map((item) => item.id))
  return openStates.value
    .filter((item) => !known.has(item.id) && !hiddenIds.value.has(item.id) && (item.turns > 0 || item.sending))
    .map((item) => ({ ...item, local: true, updatedAt: '' }))
})
const chatList = computed(() => [
  ...localList.value,
  ...conversations.value.filter((item) => !hiddenIds.value.has(item.id)),
])
const railList = computed(() => (archivedView.value ? archived.value : chatList.value))
const railTitle = computed(() => (archivedView.value ? '历史任务' : '历史对话'))
const currentMode = computed(() => modeTabs.value.find((item) => item.id === mode.value) || modeTabs.value[0])
const permOpen = ref(false)
const serverOptions = computed(() => status.value.libraries || [])
const quota = ref({ provider: '', label: '', kind: '', ok: false, headline: '', items: [], error: '' })
const gptQuota = ref({ label: 'GPT', ok: false, headline: '', items: [], error: '' })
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

// 切换到无需选库的档位时清空选择。
watch(mode, (value) => {
  if (value === 'dev' || value === 'admin') source.value = ''
})

function stamp(value) {
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return ''
  const now = new Date()
  const sameDay = date.toDateString() === now.toDateString()
  const pad = (number) => String(number).padStart(2, '0')
  return sameDay ? `${pad(date.getHours())}:${pad(date.getMinutes())}` : `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
}

async function loadQuota(force = false) {
  const suffix = force ? '?force=1' : ''
  await Promise.all([
    loadQuotaBadge(quota, '/api/agent/billing' + suffix, '额度'),
    loadQuotaBadge(gptQuota, '/api/agent/billing/gpt' + suffix, 'GPT'),
  ])
}

const quotaRequests = new WeakMap()

async function loadQuotaBadge(badge, url, label) {
  const force = url.endsWith('?force=1')
  if (!force && quotaRequests.has(badge)) return
  const request = Symbol()
  quotaRequests.set(badge, request)
  try {
    const response = await fetch(url)
    if (!response.ok) throw new Error('查不到额度')
    const result = await response.json()
    if (quotaRequests.get(badge) === request) badge.value = result
  } catch (err) {
    if (quotaRequests.get(badge) === request) {
      badge.value = { label, ok: false, headline: '', items: [], error: err instanceof Error ? err.message : '查不到额度' }
    }
  } finally {
    if (quotaRequests.get(badge) === request) quotaRequests.delete(badge)
  }
}

// 额度轮询：60 秒一次，页面藏起来就停，露出来立刻补一次。
const QUOTA_POLL_MS = 60_000
let quotaTimer = null

function startQuotaPolling() {
  stopQuotaPolling()
  quotaTimer = window.setInterval(() => {
    if (document.hidden) return
    loadQuota()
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
  loadQuota()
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

// 生成过程中用户可能往回翻内容。自动滚动只在「用户还贴着底部」时跟随，
// 否则每一段新内容都会把页面拽回去。
const NEAR_BOTTOM = 60
const atBottom = ref(true)
let programScroll = false

function isNearBottom() {
  const el = scroller.value
  if (!el) return true
  return el.scrollHeight - el.scrollTop - el.clientHeight <= NEAR_BOTTOM
}

function onFeedScroll() {
  // 程序自己滚的别算成用户操作。
  if (programScroll) return
  atBottom.value = isNearBottom()
}

function markProgramScroll() {
  programScroll = true
  requestAnimationFrame(() => {
    requestAnimationFrame(() => { programScroll = false })
  })
}

// force=true 用于「发消息」「打开对话」这类该跳到底的场合；
// 流式生成过程中不 force，只在用户本来就贴着底部时跟着滚。
async function scrollToEnd(force = false) {
  const follow = force || atBottom.value
  await nextTick()
  const el = scroller.value
  if (!el) return
  if (follow) {
    markProgramScroll()
    el.scrollTo({ top: el.scrollHeight, behavior: 'auto' })
    atBottom.value = true
  }
}

function jumpToBottom() {
  const el = scroller.value
  if (!el) return
  markProgramScroll()
  el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' })
  atBottom.value = true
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
  // 认不出（比如留档里记了个已不开放的测试库）就清掉，别把旧库名带进下一轮。
  source.value = next
  const modeIds = modeTabs.value.map((tab) => tab.id)
  if (opened.mode && modeIds.includes(opened.mode)) mode.value = opened.mode
  draft.value = ''
  attachments.value = []
  // 打开一段对话，直接看最新的一轮。
  await scrollToEnd(true)
}

// 归档只是把这段对话收起来，文件还在，历史任务里能放回来。
async function archive(id) {
  // 先藏起来：点了归档就该马上不见，不等服务器绕一圈。
  hiddenNow.value = new Set([...hiddenNow.value, id])
  try {
    const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}/archive`, { method: 'POST' })
    if (!response.ok) throw new Error('归档失败')
    chat.forget(id)
    if (id === activeId.value) startNew()
    await loadList()
  } catch (err) {
    hiddenNow.value = new Set([...hiddenNow.value].filter((one) => one !== id))
    listError.value = err instanceof Error ? err.message : '归档失败'
  }
}

async function restore(id) {
  try {
    const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}/unarchive`, { method: 'POST' })
    if (!response.ok) throw new Error('恢复失败')
    hiddenNow.value = new Set([...hiddenNow.value].filter((one) => one !== id))
    await loadList()
  } catch (err) {
    listError.value = err instanceof Error ? err.message : '恢复失败'
  }
}

// 删除是真的删掉这份留档，删了找不回来，先问一句。
async function remove(id) {
  const item = railList.value.find((one) => one.id === id)
  const title = item ? item.title : '这段对话'
  if (!window.confirm(`删除「${title}」？删掉就找不回来了。`)) return
  try {
    const response = await fetch(`/api/agent/conversations/${encodeURIComponent(id)}`, { method: 'DELETE' })
    if (!response.ok) {
      let detail = '删除失败'
      try {
        const data = await response.json()
        if (data && data.detail) detail = String(data.detail)
      } catch (err) {
        // 不是 JSON 就用默认话
      }
      throw new Error(detail)
    }
    chat.forget(id)
    hiddenNow.value = new Set([...hiddenNow.value, id])
    if (id === activeId.value) startNew()
    await loadList()
  } catch (err) {
    listError.value = err instanceof Error ? err.message : '删除失败'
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
  const usable = files.some((file) => String(file.type || '').startsWith('image/') || isTextFile(file) || isExcelFile(file))
  if (!usable) return
  event.preventDefault()
  addFiles(files)
}

function removeAttachment(index) {
  attachments.value.splice(index, 1)
}

const modelPreferences = ref({})
function preferencesFor(id) {
  const current = modelPreferences.value[id]
  if (current) return current
  try {
    return JSON.parse(localStorage.getItem(`orbit-agent-model:${id}`)) || {}
  } catch {
    return {}
  }
}
function saveModelPreferences(changes) {
  const id = activeId.value
  if (!id) return
  const next = { ...preferencesFor(id), ...changes }
  modelPreferences.value[id] = next
  try {
    localStorage.setItem(`orbit-agent-model:${id}`, JSON.stringify(next))
  } catch {
    // 当前页面仍保留选择。
  }
}
const pickedModel = computed(() => {
  const saved = preferencesFor(activeId.value).model
  const options = models.value
  if (options.includes(saved)) return saved
  return messages.value.findLast(message => options.includes(message.model))?.model
    || (options.includes(status.value.model) ? status.value.model : options[0]) || ''
})
const effortLabels = { low: '低', medium: '中', high: '高', xhigh: '很高', max: '最高' }
const modelEfforts = computed(() => status.value.reasoningEfforts?.[pickedModel.value] || [])
const defaultEffortLabel = computed(() => effortLabels[status.value.defaultReasoningEfforts?.[pickedModel.value]])
const pickedEffort = computed({
  get: () => {
    const effort = preferencesFor(activeId.value).efforts?.[pickedModel.value]
    return modelEfforts.value.includes(effort) ? effort : ''
  },
  set: effort => saveModelPreferences({
    efforts: { ...preferencesFor(activeId.value).efforts, [pickedModel.value]: effort },
  }),
})
const modelOpen = ref(false)
const slashIndex = ref(0)
const slashFolded = ref(false)
const models = computed(() => {
  const list = status.value.models || []
  const available = list.length ? list : [status.value.model].filter(Boolean)
  return available.filter(name => !/^minimax[-\s]/i.test(name) || isVisibleMiniMaxModel(name))
})
function isVisibleMiniMaxModel(name) {
  return /^(?:minimax[-\s][mv](?:3(?:\.1)?|4)-flash|minimax-m4)$/i.test(name)
}
// DeepSeek-Flash 走 MiniMax 订阅端点，归到 MiniMax 组；不接 DeepSeek 自家模型。
function isMiniMaxHostedModel(name) {
  return isVisibleMiniMaxModel(name) || /^DeepSeek-Flash$/i.test(name)
}
const modelGroups = computed(() => [
  { label: 'MiniMax', items: models.value.filter(isMiniMaxHostedModel) },
  { label: 'GPT', items: models.value.filter(name => /^GPT-/i.test(name)) },
  { label: '其他模型', items: models.value.filter(name => !isMiniMaxHostedModel(name) && !/^GPT-/i.test(name)) },
].filter(group => group.items.length))
const slashQuery = computed(() => {
  if (!draft.value.startsWith('/') || draft.value.includes('\n')) return null
  return draft.value.slice(1).trim().toLowerCase()
})
const slashOpen = computed(() => slashQuery.value !== null && !slashFolded.value)
const compacting = ref(false)
const compactNotice = ref('')
watch([activeId, mode, source], () => { compactNotice.value = '' })

async function compactContext() {
  if (compacting.value || sending.value) return
  const id = activeId.value
  const scope = { mode: mode.value, source: source.value, model: pickedModel.value }
  const sameScope = () => id === activeId.value && scope.mode === mode.value
    && scope.source === source.value && scope.model === pickedModel.value
  compacting.value = true
  compactNotice.value = ''
  error.value = ''
  try {
    const response = await fetch(`/api/agent/conversations/${id}/compact`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(scope),
    })
    const data = await response.json()
    if (!response.ok) throw new Error(data.detail || '压缩上下文失败')
    if (sameScope()) {
      if (data.native) compactNotice.value = 'Codex 已压缩当前线程上下文。'
      else if (data.summary) compactNotice.value = data.turns
        ? `MiniMax 已将 ${data.turns} 轮对话纳入上下文摘要。`
        : '上下文摘要已是最新。'
      else compactNotice.value = `上下文已压缩，保留最近 ${data.turns} 轮摘录。`
    }
  } catch (err) {
    if (sameScope()) error.value = err instanceof Error ? err.message : '压缩上下文失败'
  } finally {
    compacting.value = false
  }
}

const slashItems = computed(() => {
  const items = [
    { id: 'new', group: '对话', label: '新对话', note: '另起一段，不接上文', run: startNew },
  ]
  if (needsLibrary.value) {
    items.push({ id: 'library', group: '对话', label: '换库', note: '重新选这一轮要查的库', run: () => { source.value = '' } })
  }
  if (messages.value.length && activeId.value) {
    if (sending.value) {
      items.push({ id: 'stop', group: '对话', label: '停止生成', note: '/stop', run: stop })
    } else if (!compacting.value) {
      items.push({ id: 'compact', group: '对话', label: '压缩上下文', note: '/compact · 压缩当前对话的上下文', run: compactContext })
    }
    items.push({ id: 'archive', group: '对话', label: '归档', note: '把这段对话收进历史任务', run: () => archive(activeId.value) })
    items.push({ id: 'delete', group: '对话', label: '删除', note: '删掉这段对话，删了找不回来', run: () => remove(activeId.value) })
    items.push({ id: 'export', group: '对话', label: '导出', note: '把这段对话存成 Markdown', run: exportChat })
  }
  items.push({ id: 'quota', group: '额度', label: '刷新额度', note: '/quota · 刷新顶部额度', run: () => loadQuota(true) })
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
  return items.filter((item) => `${item.id} ${item.group} ${item.label} ${item.note}`.toLowerCase().includes(query))
})

watch(slashQuery, (value) => {
  slashIndex.value = 0
  if (value !== null) modelOpen.value = false
})

watch(draft, () => {
  slashFolded.value = false
  nextTick(autoGrowComposer)
})

function onComposerFocus() {
  if (draft.value.startsWith('/') && !draft.value.includes('\n')) slashFolded.value = false
}

function onPagePointer(event) {
  const target = event.target
  if (target instanceof Element && target.closest('.composer')) return
  if (target instanceof Element && target.closest('.perm')) return
  slashFolded.value = true
  modelOpen.value = false
  permOpen.value = false
}

function pickModel(name) {
  saveModelPreferences({ model: name })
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
  if (event.isComposing) return
  if (deploymentMentionOpen.value && (event.key === 'Tab' || (event.key === 'Enter' && !event.shiftKey))) {
    event.preventDefault()
    openDeploymentReview()
    return
  }
  if (deploymentMentionOpen.value && event.key === 'Escape') {
    event.preventDefault()
    draft.value = ''
    return
  }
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
  if (deploymentMentionOpen.value) {
    openDeploymentReview()
    return
  }
  const pending = attachments.value.slice()
  const shots = pending.filter((item) => item.kind !== 'file')
  const docs = pending.filter((item) => item.kind === 'file')
  if ((!text && !pending.length) || sending.value || compacting.value) return
  if (needsLibrary.value && !source.value) {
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
  // 自己刚发的消息，一定看得到：从底部开始跟。
  await scrollToEnd(true)
  // 后台那段在流式输出时，别把当前这段的滚动位置拽走。
  const targetId = chat.conversationId.value
  await chat.send(text, () => {
    if (chat.conversationId.value === targetId) scrollToEnd()
  }, shots, docs, pickedModel.value, pickedEffort.value)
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
  loadComposerHeight()
  nextTick(autoGrowComposer)
  await chat.loadStatus()
  await loadList()
  loadQuota()
  startQuotaPolling()
  // 刷新页面后回到上一段对话，别让人以为正在做的事丢了。
  const restored = await chat.restoreSession()
  if (restored) await afterOpen(restored, chat.conversationId.value)
  // 这段对话可能还有一轮在后台跑（切走时没掐掉），接回去接着看。
  chat.reattach(chat.conversationId.value)
})
</script>

<template>
  <section class="agent-page">
    <aside class="rail">
      <button type="button" class="new" @click="startNew">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14" /></svg>
        新对话
      </button>
      <p class="rail-slots" :class="{ full: runningCount >= maxSlots }">
        {{ runningCount ? `${runningCount} 段在跑 · 最多 ${maxSlots} 段` : `同时最多 ${maxSlots} 段` }}
      </p>
      <p class="rail-title">{{ railTitle }}</p>
      <div class="rail-list">
        <button
          v-for="item in railList"
          :key="item.id"
          type="button"
          class="entry"
          :class="{ on: item.id === activeId }"
          @click="open(item.id)"
        >
          <strong>{{ item.title }}</strong>
          <span v-if="item.local" class="entry-meta">本机 · {{ item.turns }} 轮</span>
          <span v-else class="entry-meta">{{ archivedView ? `归档于 ${stamp(item.archivedAt)}` : stamp(item.updatedAt) }} · {{ item.turns }} 轮</span>
          <span v-if="item.running || isRunning(item.id)" class="entry-run"><i />运行中</span>
          <span v-else-if="item.pending" class="entry-run pending"><i />没跑完</span>
          <span v-if="!item.local" class="entry-acts">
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
            <span
              class="entry-act del"
              role="button"
              title="删除这段对话"
              @click.stop="remove(item.id)"
            >删除</span>
          </span>
        </button>
        <p v-if="!railList.length" class="rail-empty">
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
          <span>{{ pickedModel || status.model || '模型未接入' }} · {{ pickedLibrary ? pickedLibrary.label : (needsLibrary ? '请先选库' : '全部库') }}</span>
          <button v-if="pickedLibrary && needsLibrary" type="button" class="change-lib" @click="source = ''">换库</button>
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
          <button
            type="button"
            class="theme-toggle"
            :title="dark ? '切到暖色（太阳）' : '切到暗色（月亮）'"
            :aria-label="dark ? '切到暖色' : '切到暗色'"
            :aria-pressed="dark"
            @click="toggleTheme"
          >
            <svg v-if="!dark" viewBox="0 0 24 24" aria-hidden="true">
              <circle cx="12" cy="12" r="4.2" />
              <path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M18.4 5.6 17 7M7 17l-1.4 1.4" />
            </svg>
            <svg v-else viewBox="0 0 24 24" aria-hidden="true">
              <path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z" />
            </svg>
          </button>
          <span class="lock" :title="currentMode.note">{{ currentMode.label }}</span>
          <button
            type="button"
            class="quota"
            :class="{ off: !quota.ok }"
            :title="quotaTitle"
            @click="loadQuota(true)"
          >
            {{ quotaText }}
          </button>
          <button
            type="button"
            class="quota"
            :class="{ off: !gptQuota.ok }"
            :title="gptQuota.error || gptQuota.headline || '读取 GPT 额度'"
            @click="loadQuotaBadge(gptQuota, '/api/agent/billing/gpt?force=1', 'GPT')"
          >
            {{ gptQuota.headline || (gptQuota.error ? 'GPT 额度未知' : 'GPT 额度…') }}
          </button>
          <span class="live" :class="{ off: !canChat }">{{ canChat ? '可用' : '未接入' }}</span>
        </div>
      </header>

      <div ref="scroller" class="feed" :class="{ choose: !messages.length }" aria-live="polite" @scroll.passive="onFeedScroll">
        <div v-if="needsLibrary && !pickedLibrary && !messages.length" class="library-pick">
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
          <template v-if="isAdminDev">
            <h3>自动权限</h3>
            <p>Claude 可读写项目文件。Claude 和 Codex 均可查询已接入数据库的数据、表结构和存储过程定义。</p>
            <div class="suggestions">
              <button type="button" @click="ask('按管理员开发，先看一下 server/ 和 web/ 现在的结构')">改工作台</button>
              <button type="button" @click="ask('按管理员开发，检查 .claude/skills 里哪些技能需要更新')">优化技能</button>
              <button type="button" @click="ask('看一下当前分支和未提交改动，告诉我有哪些风险')">看 git 状态</button>
            </div>
          </template>
          <template v-else-if="isDev">
            <h3>要开发什么？</h3>
            <p>MES 开发档：只走 ops 和 dev 两个大模块，不动工作台本体。能改交付物、跑命令、查库，交付物写进 tasks/。</p>
            <div class="suggestions">
              <button type="button" @click="ask('按 /dev 新建一个标准元对象，先告诉我需要哪些信息')">做新功能</button>
              <button type="button" @click="ask('按 /dev 改一个存储过程，先问我要过程名和改动点')">改过程</button>
              <button type="button" @click="ask('看一下 tasks/ 里还没做完的任务，列出来让我挑')">处理任务</button>
            </div>
          </template>
          <template v-else-if="isPlan && isRegular">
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
            <AgentMessage :message="message" :quiet="isRegular && isPlan" :hide-json="isPlan" />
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
      <button
        v-show="!atBottom && messages.length"
        type="button"
        class="to-bottom"
        title="回到最新"
        aria-label="回到最新"
        @click="jumpToBottom"
      >
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M6 13l6 6 6-6" /></svg>
      </button>

      <OperationStatus v-if="error" class="request-status" state="error">{{ error }}</OperationStatus>
      <OperationStatus v-else-if="sending" class="request-status" state="busy">助手正在处理请求…</OperationStatus>
      <p v-if="compacting || compactNotice" class="compact-status" role="status">{{ compacting ? '正在压缩上下文…' : compactNotice }}</p>

      <div v-if="messages.length && !pickedLibrary && needsLibrary" class="resume-lib">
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

      <DeploymentReview v-if="status.admin === true" :key="activeId" ref="deploymentReview" :conversation="activeId" />
      <div class="composer">
        <div v-if="deploymentMentionOpen" class="slash" aria-label="@ 候选">
          <button type="button" class="on" @mousedown.prevent @click="openDeploymentReview">
            <strong>{{ deploymentMention }}</strong>
            <span>查看 Agent 提交的发布记录</span>
          </button>
        </div>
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
        <div v-if="attachments.length" class="pending-shots">
          <span v-for="(item, index) in attachments" :key="index" class="shot" :class="{ markdown: item.kind === 'file' }">
            <img v-if="item.kind !== 'file'" :src="item.preview" alt="" />
            <span v-else class="file-name">{{ item.name }}</span>
            <button type="button" :aria-label="item.kind === 'file' ? '移除文件' : '移除图片'" title="移除" @click="removeAttachment(index)">×</button>
          </span>
        </div>
        <div class="composer-row">
          <div class="composer-grow">
            <button
              type="button"
              class="composer-grip"
              title="拖动调整输入框高度，双击还原"
              aria-label="调整输入框高度"
              @pointerdown="startComposerResize"
              @dblclick="resetComposerHeight"
              @keydown.up.prevent="nudgeComposerHeight(24)"
              @keydown.down.prevent="nudgeComposerHeight(-24)"
            ></button>
            <textarea
              ref="input"
              v-model="draft"
              rows="2"
              :placeholder="!pickedLibrary && needsLibrary ? '先在中间选一个库' : status.admin === true ? '问点什么，输入 / 或 @' : '问点什么，输入 / 打开命令'"
              :disabled="sending || (needsLibrary && !source)"
              @paste="onPaste"
              @focus="onComposerFocus"
              @keydown="onComposerKey"
            ></textarea>
          </div>
          <div class="composer-bar">
            <div class="bar-left">
              <button type="button" class="slash-btn" title="命令" aria-label="命令" @click="openCommands">/</button>
              <button v-if="status.admin === true" type="button" class="slash-btn" title="@ 候选" aria-label="打开 @ 候选" :disabled="sending || (!!draft.trim() && !matchesDeploymentMention)" @click="draft = '@'; input?.focus()">@</button>
              <div class="model-pick">
                <button type="button" class="model-btn" :aria-expanded="modelOpen" :disabled="!models.length || sending" @click="modelOpen = !modelOpen; permOpen = false">
                  {{ pickedModel || '模型' }}
                </button>
                <div v-if="modelOpen" class="model-menu" aria-label="选择模型" @keydown.esc.stop="modelOpen = false">
                  <section v-for="group in modelGroups" :key="group.label" class="model-group" :aria-label="group.label">
                    <p>{{ group.label }}</p>
                    <div class="model-grid">
                      <button
                        v-for="name in group.items"
                        :key="name"
                        type="button"
                        :class="{ on: name === pickedModel }"
                        :aria-pressed="name === pickedModel"
                        @click="pickModel(name)"
                      >
                        <span>{{ name }}</span>
                        <span v-if="name === pickedModel" class="model-check" aria-hidden="true">✓</span>
                      </button>
                    </div>
                  </section>
                </div>
              </div>
              <label v-if="modelEfforts.length" class="effort-pick">
                <span>思考</span>
                <select v-model="pickedEffort" aria-label="思考强度" :disabled="sending">
                  <option value="">{{ defaultEffortLabel ? `默认（${defaultEffortLabel}）` : '默认' }}</option>
                  <option v-for="effort in modelEfforts" :key="effort" :value="effort">{{ effortLabels[effort] }}</option>
                </select>
              </label>
            </div>
            <div class="bar-right">
              <div class="perm">
                <button
                  type="button"
                  class="perm-btn"
                  :class="{ on: permOpen }"
                  :aria-expanded="permOpen"
                  :title="currentMode.note"
                  @click="permOpen = !permOpen; modelOpen = false"
                >
                  <svg viewBox="0 0 24 24" aria-hidden="true"><path :d="PERM_ICONS[currentMode.id] || PERM_ICONS.readonly" /></svg>
                  <span>{{ currentMode.label }}</span>
                  <span class="perm-caret" aria-hidden="true">▾</span>
                </button>
                <div v-show="permOpen" class="perm-menu" role="menu">
                  <p class="perm-title">权限</p>
                  <button
                    v-for="tab in modeTabs"
                    :key="tab.id"
                    type="button"
                    role="menuitemradio"
                    :aria-checked="mode === tab.id"
                    :class="{ on: mode === tab.id }"
                    @click="setMode(tab.id); permOpen = false"
                  >
                    <svg viewBox="0 0 24 24" aria-hidden="true"><path :d="PERM_ICONS[tab.id] || PERM_ICONS.readonly" /></svg>
                    <span class="perm-text">
                      <strong>{{ tab.label }}</strong>
                      <em>{{ tab.note }}</em>
                    </span>
                    <span v-if="mode === tab.id" class="perm-tick" aria-hidden="true">✓</span>
                  </button>
                </div>
              </div>
              <button type="button" class="attach" :disabled="sending || (needsLibrary && !source)" aria-label="添加图片或文件" title="添加图片或文件" @click="fileInput?.click()">
                <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="5" width="16" height="14" rx="2" /><circle cx="9" cy="10" r="1.4" /><path d="m8 16 2.5-2.5 2 2L16 12l4 4" /></svg>
              </button>
              <input ref="fileInput" class="file" type="file" :accept="ACCEPT" multiple @change="addFiles($event.target.files); $event.target.value = ''" />
              <button v-if="sending" type="button" class="send stop" aria-label="停止" title="停止" @click="stop">
                <svg viewBox="0 0 24 24" aria-hidden="true"><rect x="7" y="7" width="10" height="10" rx="1" /></svg>
              </button>
              <button v-else type="button" class="send" :disabled="(!draft.trim() && !attachments.length) || (needsLibrary && !source)" aria-label="发送" title="发送" @click="send">
                <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m4 4 17 8-17 8 3-8zM7 12h14" /></svg>
              </button>
            </div>
          </div>
        </div>
      </div>
      <p class="foot">/ 打开命令 · Enter 发送</p>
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
  background: var(--s-e7e0d2);
}

.rail {
  display: flex;
  flex-direction: column;
  min-height: 0;
  padding: 12px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-f4efe4);
}

.new {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 8px 10px;
  border: 1px solid var(--b-3f5748);
  border-radius: 2px;
  background: var(--s-496552);
  color: var(--t-ffffff);
  font-size: 13px;
  cursor: pointer;
}

.new svg { width: 14px; height: 14px; fill: none; stroke: currentColor; stroke-width: 2; stroke-linecap: round; }

.rail-title {
  margin: 14px 4px 6px;
  color: var(--t-6f6256);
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
  color: var(--t-3d342b);
  text-align: left;
  cursor: pointer;
}

.entry:hover { background: var(--s-ece4d7); }
.entry.on { background: var(--s-e4dccd); }

.entry strong {
  min-width: 0;
  overflow: hidden;
  font-size: 12.5px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.entry-meta { color: var(--t-8a7d6f); font-size: 11px; }

.entry-run {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  color: var(--t-3f6a48);
  font-size: 10.5px;
}

.entry-run i {
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: var(--t-3f6a48);
  animation: run-pulse 1.1s ease-in-out infinite;
}

/* 没跑完：上一轮被服务重启打断了，标出来别让人以为答完了。 */
.entry-run.pending { color: var(--t-805414); }

.entry-run.pending i {
  background: var(--t-805414);
  animation: none;
}

@keyframes run-pulse {
  0%, 100% { opacity: 0.25; }
  50% { opacity: 1; }
}

.rail-slots {
  margin: 6px 4px 2px;
  color: var(--t-8a7d6f);
  font-size: 11px;
  line-height: 1.5;
}

.rail-slots.full { color: var(--t-8a3b32); }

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
  border: 1px solid var(--b-d4c6b4);
  border-radius: 3px;
  background: var(--s-fdfaf3);
  color: var(--t-6f6256);
  font-size: 10.5px;
  line-height: 1.5;
  cursor: pointer;
}

.entry-act:hover { border-color: var(--b-a9b8a5); background: var(--s-e2ecdf); color: var(--t-3f6a48); }

.entry-act.del:hover { border-color: var(--b-c9a89c); background: var(--s-f6e6e2); color: var(--t-8a3b32); }

.rail-empty, .rail-error { margin: 6px 4px; color: var(--t-8a7d6f); font-size: 12px; line-height: 1.5; }
.rail-error { color: var(--t-8a3b32); }

.rail-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  margin-top: 8px;
  padding: 7px 9px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 12.5px;
  cursor: pointer;
}

.rail-foot:hover { border-color: var(--b-a9b8a5); background: var(--s-f1ece1); }
.rail-foot.on { border-color: var(--b-3f5748); background: var(--s-496552); color: var(--t-ffffff); }

.rail-foot .count {
  padding: 1px 7px;
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  font-size: 11px;
}

.rail-foot.on .count { background: var(--s-3f5748); color: var(--t-ffffff); }

.main {
  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 0;
  overflow: hidden;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-f7f2e8);
}

.to-bottom {
  position: absolute;
  right: 26px;
  bottom: 116px;
  z-index: 8;
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-496552);
  box-shadow: 0 4px 12px rgba(var(--shadow-rgb), 0.16);
  cursor: pointer;
}
.to-bottom svg {
  width: 16px;
  height: 16px;
  fill: none;
  stroke: currentColor;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.to-bottom:hover { border-color: var(--b-496552); background: var(--s-e2ecdf); }

.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--b-e2d9c9);
}

.head-info { display: flex; align-items: baseline; gap: 10px; min-width: 0; }
.bench {
  flex: none;
  padding: 0;
  border: 0;
  background: none;
  color: var(--t-6f6256);
  font-size: 12px;
  text-decoration: underline;
  text-underline-offset: 3px;
  cursor: pointer;
}
.bench:hover { color: var(--t-3d342b); }
.head-info strong { font-size: 15px; font-weight: 650; }
.head-info span { overflow: hidden; color: var(--t-6f6256); font-size: 12px; text-overflow: ellipsis; white-space: nowrap; }

.change-lib {
  padding: 0;
  border: 0;
  background: none;
  color: var(--t-496552);
  font-size: 12px;
  text-decoration: underline;
  cursor: pointer;
}

.live {
  padding: 3px 9px;
  border-radius: 999px;
  background: var(--s-e2ecdf);
  color: var(--t-3f6a48);
  font-size: 11px;
}

.live.off { background: var(--s-f0e2df); color: var(--t-8a3b32); }

.feed {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 16px 18px;
  /* 滚动行为由脚本按场景指定（跟随用 auto，跳回用 smooth），这里不要全局设 smooth。 */
  scroll-behavior: auto;
  overscroll-behavior: contain;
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
.library-pick p { margin: 0 0 8px; color: var(--t-6f6256); font-size: 13px; line-height: 1.6; }

.library-choices { display: flex; flex-wrap: wrap; gap: 10px; }

.library-choices button {
  min-width: 108px;
  padding: 12px 18px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 15px;
  cursor: pointer;
}

.library-choices button:hover { border-color: var(--b-3f5748); background: var(--s-e2ecdf); }

.welcome { padding: 26px 6px; }
.welcome h3 { margin: 0 0 6px; font-size: 17px; }
.welcome p { margin: 0 0 14px; color: var(--t-6f6256); font-size: 13px; }
.suggestions { display: flex; flex-wrap: wrap; gap: 8px; }

.suggestions button {
  width: auto;
  padding: 6px 11px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 12.5px;
  cursor: pointer;
}

.suggestions button:hover { border-color: var(--b-a9b8a5); background: var(--s-f1ece1); }
.setup { margin-top: 16px; color: var(--t-8a3b32); }

.turn {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  margin-bottom: 10px;
}

.turn.user { flex-direction: row-reverse; }

.role {
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  flex: none;
  border-radius: 8px;
  background: var(--s-e5eadf);
  color: var(--t-496552);
  font-size: 10px;
  font-weight: 700;
}

.turn.user .role { background: var(--s-e8e0d4); color: var(--t-6f6256); }

.body {
  flex: 1;
  max-width: calc(100% - 40px);
  padding: 9px 12px;
  border: 1px solid var(--b-e3d9c6);
  border-radius: 4px 12px 12px 12px;
  background: var(--s-fdfaf3);
  box-shadow: 0 1px 2px rgba(var(--shadow-rgb), 0.06);
  overflow-wrap: anywhere;
}

.user-body {
  flex: 0 1 auto;
  max-width: 68%;
  border-radius: 12px 4px 12px 12px;
  background: var(--s-496552);
  color: var(--t-ffffff);
  white-space: pre-wrap;
  font-size: 13.5px;
  line-height: 1.55;
}

.shots { display: flex; flex-wrap: wrap; gap: 6px; }
.shots + div { margin-top: 6px; }
.shots img { max-width: 180px; max-height: 140px; border-radius: 6px; object-fit: cover; background: var(--s-ffffff); }

.working {
  display: flex;
  align-items: center;
  gap: 7px;
  color: var(--t-8a7d6f);
  font-size: 13px;
}

.working::before {
  content: '';
  width: 7px;
  height: 7px;
  flex: none;
  border-radius: 50%;
  background: var(--s-496552);
  animation: working-pulse 1.1s ease-in-out infinite;
}

@keyframes working-pulse {
  0%, 100% { opacity: 1; transform: scale(1); }
  50% { opacity: 0.35; transform: scale(0.7); }
}

@media (prefers-reduced-motion: reduce) {
  .working::before { animation: none; }
}

.request-status { padding: 8px 16px; }
.compact-status { margin: 0; padding: 8px 16px; color: var(--t-8a7d6f); font-size: 12.5px; }

.resume-lib {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  margin: 10px 16px 0;
  color: var(--t-6f6256);
  font-size: 12.5px;
}

.resume-lib button {
  width: auto;
  padding: 4px 10px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 12.5px;
  cursor: pointer;
}

.resume-lib button:hover { border-color: var(--b-3f5748); background: var(--s-e2ecdf); }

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
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 12px;
  cursor: pointer;
}

.plan-chip:hover,
.plan-chip.on { border-color: var(--b-3f5748); background: var(--s-e2ecdf); }

.chip-title {
  min-width: 0;
  overflow: hidden;
  color: var(--t-6f6256);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.chip-badge {
  flex: none;
  padding: 2px 7px;
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  font-size: 11px;
}

.chip-badge.review { background: var(--s-e2ecdf); color: var(--t-3f6a48); }
.chip-badge.archived { background: var(--s-dfe4ea); color: var(--t-46566b); }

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
  border: 1px solid var(--b-d4c6b4);
  border-radius: 4px;
  background: var(--s-f7f2e8);
  box-shadow: 0 12px 28px rgba(var(--shadow-rgb), 0.16);
}

.plan-pop :deep(.plan-card) {
  margin: 0;
  border: 0;
  border-radius: 0;
  background: transparent;
}

.perm {
  position: relative;
  flex: none;
}

.perm-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  height: 28px;
  padding: 0 10px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-3d342b);
  font-size: 12px;
  cursor: pointer;
}
.perm-btn.on { border-color: var(--b-496552); background: var(--s-e2ecdf); }
.perm-btn svg {
  width: 13px;
  height: 13px;
  flex: none;
  fill: none;
  stroke: var(--t-496552);
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.perm-caret { color: var(--t-8a7d6f); font-size: 10px; }

.perm-menu {
  position: absolute;
  bottom: calc(100% + 8px);
  right: 0;
  z-index: 20;
  width: 280px;
  padding: 6px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 10px;
  background: var(--s-fdfaf3);
  box-shadow: 0 10px 28px rgba(var(--shadow-rgb), 0.16);
}

.perm-title {
  margin: 2px 6px 6px;
  color: var(--t-8a7d6f);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.08em;
}

.perm-menu button {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  width: 100%;
  padding: 8px;
  border: 0;
  border-radius: 8px;
  background: transparent;
  color: var(--t-3d342b);
  text-align: left;
  cursor: pointer;
}
.perm-menu button:hover { background: var(--s-f1ece1); }
.perm-menu button.on { background: var(--s-e2ecdf); }
.perm-menu button svg {
  width: 16px;
  height: 16px;
  flex: none;
  margin-top: 2px;
  fill: none;
  stroke: var(--t-496552);
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
}
.perm-text { display: grid; gap: 2px; min-width: 0; }
.perm-text strong { font-size: 13px; font-weight: 650; }
.perm-text em { color: var(--t-8a7d6f); font-size: 11.5px; font-style: normal; line-height: 1.5; }
.perm-tick { margin-left: auto; align-self: center; color: var(--t-3f6a48); font-size: 13px; }

.lock {
  padding: 3px 9px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  font-size: 11px;
}

.theme-toggle {
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  flex: none;
  padding: 0;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  cursor: pointer;
}
.theme-toggle:hover {
  border-color: var(--b-496552);
  color: var(--t-496552);
}
.theme-toggle svg {
  width: 15px;
  height: 15px;
  fill: none;
  stroke: currentColor;
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.quota {
  max-width: 220px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: 3px 9px;
  border: 1px solid var(--b-c9d6cd);
  border-radius: 999px;
  background: var(--s-eef3ee);
  color: var(--t-4a6b57);
  font-size: 11px;
  cursor: pointer;
}

.quota.off { background: var(--s-f0eae2); border-color: var(--b-d4c6b4); color: var(--t-8a7d6f); }

.composer {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin: 12px 16px 0;
  padding: 8px 8px 6px 10px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 10px;
  background: var(--s-fdfaf3);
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
  border: 1px solid var(--b-d4c6b4);
  border-radius: 10px;
  background: var(--s-fdfaf3);
  box-shadow: 0 10px 28px rgba(var(--shadow-rgb), 0.12);
}
.model-pick { position: relative; }
.effort-pick {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  padding-left: 8px;
  min-height: 28px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-ffffff);
  color: var(--t-3d342b);
  font-size: 12px;
  white-space: nowrap;
}
.effort-pick select {
  border: 0;
  margin: 0 5px 0 0;
  background: var(--s-ffffff);
  color: inherit;
  font: inherit;
  cursor: pointer;
}
.model-menu {
  right: auto;
  width: min(330px, calc(100vw - 86px));
  max-height: min(340px, 55vh);
  padding: 7px;
  scrollbar-width: thin;
  scrollbar-color: var(--b-d4c6b4) transparent;
}
.model-group + .model-group {
  margin-top: 6px;
  padding-top: 5px;
  border-top: 1px solid var(--b-d4c6b4);
}
.model-group p {
  margin: 3px 7px 4px;
  color: var(--t-8a7d6f);
  font-size: 11px;
  font-weight: 650;
}
.model-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 2px;
}
.slash-group {
  margin: 6px 8px 2px;
  color: var(--t-8a7d6f);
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
  color: var(--t-3d342b);
  text-align: left;
  cursor: pointer;
}
.slash button.on, .slash button:hover, .model-menu button.on, .model-menu button:hover { background: var(--s-efe8db); }
.model-menu button { align-items: center; gap: 4px; padding: 5px 7px; min-height: 29px; font-size: 12px; }
.model-check { color: var(--t-3d342b); font-weight: 700; }
.slash button strong { font-size: 13px; font-weight: 650; }
.slash button span, .slash-empty { color: var(--t-8a7d6f); font-size: 12px; }
.slash-empty { margin: 6px 8px; }

.slash-btn, .model-btn {
  display: grid;
  place-items: center;
  flex: none;
  height: 28px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 8px;
  background: var(--s-ffffff);
  color: var(--t-3d342b);
  cursor: pointer;
}
.slash-btn { width: 28px; font-weight: 650; }
.model-btn {
  max-width: 180px;
  padding: 0 10px;
  border-radius: 999px;
  overflow: hidden;
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.model-btn:disabled, .slash-btn:disabled { color: var(--t-b3a795); cursor: default; }

.composer-row { display: flex; flex-direction: column; gap: 6px; }

/* 文本区外层：把手压在右上角，文本区本身按内容或用户设定的高度长。 */
.composer-grow { position: relative; }
.composer-grip {
  position: absolute;
  top: 0;
  right: 0;
  z-index: 2;
  width: 18px;
  height: 12px;
  padding: 0;
  border: 0;
  border-radius: 4px;
  background: transparent;
  cursor: ns-resize;
}
.composer-grip::before {
  content: '';
  position: absolute;
  top: 3px;
  right: 4px;
  width: 10px;
  height: 6px;
  background-image: radial-gradient(circle, var(--t-b3a795) 1px, transparent 1.2px);
  background-size: 4px 4px;
  opacity: 0.7;
}
.composer-grip:hover::before { opacity: 1; }

/* 工具栏一行：左边命令和模型，右边权限、附件、发送。
   跟 VS Code 的输入框一致，上面是整宽文本区，下面一条对齐的按钮行。 */
.composer-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding-top: 6px;
  border-top: 1px solid var(--b-e8e0d2);
}
.bar-left,
.bar-right { display: flex; align-items: center; gap: 6px; }

.pending-shots { display: flex; flex-wrap: wrap; gap: 6px; }

.shot { position: relative; display: block; }
.shot img { display: block; width: 52px; height: 52px; object-fit: cover; border-radius: 4px; }
.shot.markdown {
  display: flex;
  align-items: center;
  max-width: 180px;
  height: 28px;
  padding: 0 16px 0 8px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 6px;
  background: var(--s-ffffff);
  font-size: 12px;
}
.shot.markdown .file-name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.docs { display: flex; flex-wrap: wrap; gap: 6px; }
.docs span {
  padding: 2px 8px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 6px;
  background: var(--s-ffffff);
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
  background: var(--s-3d342b);
  color: var(--t-ffffff);
  font-size: 12px;
  line-height: 1;
  cursor: pointer;
}

.attach {
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  flex: none;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 8px;
  background: var(--s-efe8db);
  color: var(--t-4a4036);
  cursor: pointer;
}
.attach:disabled { color: var(--t-b3a795); cursor: default; }
.attach svg { width: 15px; height: 15px; fill: none; stroke: currentColor; stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }
.file { display: none; }

.composer textarea {
  display: block;
  width: 100%;
  min-height: 38px;
  max-height: none;
  overflow-y: auto;
  padding: 2px 22px 2px 2px;
  border: 0;
  outline: none;
  background: transparent;
  color: var(--t-3d342b);
  font: inherit;
  font-size: 13.5px;
  line-height: 1.6;
  resize: none;
}

.send {
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  flex: none;
  border: 0;
  border-radius: 8px;
  background: var(--s-496552);
  color: var(--t-ffffff);
  cursor: pointer;
}

.send:disabled { background: var(--s-cfc8ba); cursor: default; }
.send.stop { background: var(--s-8a4a42); }
.send svg { width: 15px; height: 15px; fill: none; stroke: currentColor; stroke-width: 1.8; stroke-linecap: round; stroke-linejoin: round; }

.foot { margin: 8px 16px 12px; color: var(--t-8a7d6f); font-size: 11px; }

@media (max-width: 900px) {
  .agent-page { height: 100%; grid-template-columns: 1fr; }
  .rail { max-height: 200px; }
  .chip-title { display: none; }
}
</style>
