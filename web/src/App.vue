<script setup>
import DOMPurify from 'dompurify'
import { marked } from 'marked'
import { computed, defineAsyncComponent, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { AUTH_EVENT } from './api-guard.js'
import { functionPlants } from './functionPlants.js'
import AiAssistant from './AiAssistant.vue'
import LoginView from './components/LoginView.vue'
import SkillsMap from './components/SkillsMap.vue'
import StatusBar from './components/StatusBar.vue'
import WorkspaceLoading from './components/WorkspaceLoading.vue'
import { emptyFunctionRoute, functionPath, readFunctionRoute } from './utils/functionRoutes.js'

const preloads = new Map()

function workspace(id, importer) {
  let request
  function load() {
    request ??= importer().catch((error) => {
      request = undefined
      throw error
    })
    return request
  }
  preloads.set(id, load)
  return defineAsyncComponent({
    loader: load,
    delay: 0,
    loadingComponent: WorkspaceLoading,
    errorComponent: WorkspaceLoading,
  })
}

const FunctionsView = workspace('functions', () => import('./components/FunctionsView.vue'))
const MemoryGraphView = workspace('logic', () => import('./components/MemoryGraphView.vue'))
const SuperAgentView = workspace('agent', () => import('./components/SuperAgentView.vue'))
const AgentLobby = workspace('lobby', () => import('./components/AgentLobby.vue'))
const TasksView = workspace('tasks', () => import('./components/TasksView.vue'))
const ScheduledTasks = workspace('scheduled', () => import('./components/ScheduledTasks.vue'))
const ToolStatistics = workspace('tool-statistics', () => import('./components/ToolStatistics.vue'))

function preloadModule(id) {
  preloads.get(id)?.().catch(() => {})
}

marked.setOptions({ gfm: true, breaks: false })

const board = ref(null)
const error = ref('')
const skillDoc = ref(null)
const skillDocError = ref('')
const functionsPage = ref(null)
const auth = ref('checking')
const loginUser = ref('')
const loginRole = ref('')
const modules = [
  { id: 'workbench', label: 'Workbench 工作台', short: '工作台' },
  { id: 'layout', label: 'Architecture 架构', short: '架构' },
  { id: 'lobby', label: '任务大厅', short: '大厅' },
  { id: 'agent', label: 'super-agent', short: '助手' },
  { id: 'tasks', label: 'Tasks 任务', short: '任务' },
  { id: 'scheduled', label: '定时任务', short: '定时任务' },
  { id: 'tool-statistics', label: '工具统计', short: '工具统计' },
  { id: 'skills', label: 'Skills 技能', short: '技能' },
  { id: 'env', label: 'Environment 环境', short: '环境' },
  { id: 'functions', label: 'Functions 功能', short: '功能' },
  { id: 'logic', label: '功能逻辑', short: '逻辑' },
]
const moduleIds = new Set(modules.map((item) => item.id))
const visibleModules = computed(() => modules)

function readRoute() {
  const path = decodeURIComponent(window.location.pathname)
  const file = path.match(/^\/\.?claude\/skills\/([a-z0-9]+(?:-[a-z0-9]+)*)\/SKILL\.md$/i)
  const firstPlant = functionPlants[0].id
  if (file) return { menu: 'skills', skillId: file[1], plant: firstPlant }
  const parts = path.split('/').filter(Boolean)
  if (parts[0] === 'functions') {
    const functions = readFunctionRoute(parts, window.location.search)
    return {
      menu: 'functions',
      skillId: '',
      plant: functions.plant,
      functionRoute: functions.route,
    }
  }
  if (parts.length && moduleIds.has(parts[0])) {
    const skillId = parts[0] === 'skills' && /^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(parts[1] || '') ? parts[1] : ''
    return { menu: parts[0], skillId, plant: firstPlant }
  }
  return { menu: 'env', skillId: '', plant: firstPlant }
}

const route = readRoute()
const current = ref(route.menu)
// 助手整屏时右侧不留页面留白，左侧导航照样是窄栏。
const agentMode = computed(() => current.value === 'agent' || current.value === 'lobby')
const openSkillId = ref(route.skillId)
const pickedSkillId = ref(route.skillId)
const plant = ref(route.plant)
const functionRoute = ref(route.functionRoute || emptyFunctionRoute())
const functionsLoaded = ref(current.value === 'functions')
const desk = ref(null)
let pageTransition

function remember() {
  const skillId = current.value === 'skills' ? openSkillId.value : ''
  let next = skillId ? `/skills/${skillId}` : `/${current.value}`
  if (current.value === 'functions') next = functionPath(plant.value, functionRoute.value)
  if (window.location.pathname + window.location.search !== next) window.history.replaceState(null, '', next)
}

function updateFunctionRoute(next) {
  functionRoute.value = { ...next }
  remember()
}

function openPlant(id) {
  functionsLoaded.value = true
  const changed = plant.value !== id
  plant.value = id
  if (changed) functionRoute.value = emptyFunctionRoute()
  current.value = 'functions'
  remember()
}

function openModule(id) {
  pageTransition?.skipTransition()
  pageTransition = null
  if (id === current.value) return

  function showModule() {
    if (auth.value !== 'in' || id === current.value) return
    if (id === 'agent') capturePage()
    if (id === 'functions') openPlant(plant.value)
    else current.value = id
    return nextTick()
  }

  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    showModule()
    return
  }

  if (!document.startViewTransition) {
    showModule()
    desk.value?.getAnimations().filter((animation) => animation.id === 'module-entry')
      .forEach((animation) => animation.cancel())
    const animation = desk.value?.animate?.(
      [{ opacity: 0.6, clipPath: 'inset(0 0 0 2%)' }, { opacity: 1, clipPath: 'inset(0)' }],
      { duration: 240, easing: 'cubic-bezier(.2,.8,.2,1)' },
    )
    if (animation) animation.id = 'module-entry'
    return
  }

  const transition = document.startViewTransition(() => {
    if (pageTransition === transition) return showModule()
  })
  pageTransition = transition
  // 快速切换会让尚未开始的过渡取消，ready 随之拒绝。
  transition.ready.catch(() => {})
  function clearTransition() {
    if (pageTransition === transition) pageTransition = null
  }
  transition.finished.then(clearTransition, clearTransition)
}

const actionName = {
  query: '查表',
  execute: '执行存储过程',
  write: '表增改',
  procwrite: '过程拉取更新',
}
const actions = ['query', 'execute', 'write', 'procwrite']

function allowed(env, action) {
  return env.tools.some((tool) => tool.endsWith(`-${action}`))
}

const title = computed(() => {
  const item = modules.find((entry) => entry.id === current.value)
  return item ? item.label.split('/')[0] : ''
})
const factories = [
  { id: 'jiban', label: '基板', match: (env) => env.id.startsWith('jiban-') },
  { id: 'zongzhuang', label: '总装', match: (env) => env.id.startsWith('zongzhuang-') },
  { id: 'tongxin', label: '通信', match: (env) => env.id.startsWith('tongxin-') },
  { id: 'shuma', label: '数码', match: (env) => env.id.startsWith('shuma-') },
  { id: 'guangyuan-mes', label: '光元MES', match: (env) => env.id.startsWith('guangyuan-mes-') },
  { id: 'guangyuan-wms', label: '光元WMS', match: (env) => env.id.startsWith('guangyuan-wms-') },
  { id: 'mexico', label: '墨西哥', match: (env) => env.id.startsWith('mexico-') },
  { id: 'vietnam', label: '越南', match: (env) => env.id.startsWith('vietnam-') },
]
const showPlaces = computed(() => current.value === 'workbench' || current.value === 'env')
const wide = computed(() => showPlaces.value || current.value === 'functions' || current.value === 'logic' || current.value === 'tasks')
const grouped = computed(() => {
  if (!board.value) return []
  const all = [...board.value.test, ...board.value.prod]
  return factories
    .map((factory) => ({
      ...factory,
      items: all
        .filter((env) => factory.match(env))
        .sort((a, b) => Number(a.kind !== 'test') - Number(b.kind !== 'test') || a.order - b.order),
    }))
    .filter((factory) => factory.items.length)
})

function markdownBody(text) {
  if (!text.startsWith('---')) return text
  const end = text.indexOf('\n---', 3)
  if (end < 0) return text
  return text.slice(end + 4).replace(/^\s+/, '')
}

const skillHtml = computed(() => {
  if (!skillDoc.value) return ''
  return DOMPurify.sanitize(marked.parse(markdownBody(skillDoc.value.text)))
})

function sortSkillIds(ids) {
  const skills = board.value?.skills || []
  const rank = new Map(skills.map((skill, index) => [skill.id, index]))
  return [...ids].sort((a, b) => (rank.get(a) ?? 999) - (rank.get(b) ?? 999) || a.localeCompare(b))
}

const skillTies = computed(() => {
  const skills = board.value?.skills || []
  const id = skillDoc.value?.id
  if (!id) return { reads: [], readBy: [] }
  const self = skills.find((skill) => skill.id === id)
  return {
    reads: self?.reads || [],
    readBy: sortSkillIds(skills.filter((skill) => (skill.reads || []).includes(id)).map((skill) => skill.id)),
  }
})

function closeSkill() {
  openSkillId.value = ''
  skillDoc.value = null
  skillDocError.value = ''
  remember()
}

async function openSkill(skill) {
  pickedSkillId.value = skill.id
  openSkillId.value = skill.id
  skillDocError.value = ''
  remember()
  try {
    const response = await fetch(`/api/skills/${encodeURIComponent(skill.id)}`)
    if (!response.ok) throw new Error(`接口 ${response.status}`)
    if (openSkillId.value !== skill.id) return
    skillDoc.value = await response.json()
  } catch (err) {
    if (openSkillId.value !== skill.id) return
    skillDoc.value = null
    skillDocError.value = err instanceof Error ? err.message : '文件没有打开'
  }
}

function onSheetClick(event) {
  const link = event.target.closest('a')
  if (!link) return
  const href = link.getAttribute('href') || ''
  if (!href || /^(https?:|mailto:|tel:)/i.test(href)) return
  let url
  try {
    url = new URL(href, window.location.origin)
  } catch {
    return
  }
  if (url.origin !== window.location.origin) return
  const path = decodeURIComponent(url.pathname)
  const file = path.match(/^\/\.?claude\/skills\/([a-z0-9]+(?:-[a-z0-9]+)*)\/SKILL\.md$/i)
  if (!file && !/^\/\.?claude\//i.test(path)) return
  event.preventDefault()
  if (!file) return
  if (current.value !== 'skills') current.value = 'skills'
  openSkill({ id: file[1] })
}

// 助手整屏后看不到别的页面，这里记住进助手前在看的那一页，提问时一起带上。
const lastPage = ref({ title: '', url: '', text: '' })

function capturePage() {
  if (current.value === 'agent') return
  const functionsContext = current.value === 'functions' ? functionsPage.value?.getAiContext() : null
  let pageTitle = functionsContext?.title || title.value
  if (current.value === 'skills' && skillDoc.value) {
    pageTitle = `Skills / ${skillDoc.value.name || openSkillId.value}`
  }

  let text = ''
  if (functionsContext && !functionsContext.visibleText) {
    text = functionsContext.text
  } else {
    const visibleText = document.querySelector('main.desk')?.innerText.replace(/\n{3,}/g, '\n\n').trim() || ''
    text = [
      visibleText.slice(0, 6000),
      functionsContext?.code ? `\n当前 SQL 全文：\n${functionsContext.code.slice(0, 9000)}` : '',
    ].filter(Boolean).join('\n\n')
  }
  lastPage.value = {
    title: pageTitle.trim().slice(0, 300),
    url: window.location.pathname + window.location.search,
    text: text.slice(0, 16000),
  }
}

function aiPageContext() {
  return {
    ...lastPage.value,
    selection: (window.getSelection()?.toString() || '').trim().slice(0, 4000),
  }
}

function onKey(event) {
  if (event.key !== 'Escape') return
  if (functionsPage.value?.handleEscape()) return
  if (skillDoc.value) closeSkill()
}

watch(current, () => {
  openSkillId.value = ''
  skillDoc.value = null
  skillDocError.value = ''
  remember()
}, { flush: 'sync' })

async function loadBoard() {
  try {
    const response = await fetch('/api/workbench')
    if (!response.ok) throw new Error(`接口 ${response.status}`)
    board.value = await response.json()
  } catch (err) {
    error.value = err instanceof Error ? err.message : '工作台没有打开'
  }
}

async function enter(identity) {
  loginUser.value = identity?.user || ''
  loginRole.value = identity?.role || 'user'
  auth.value = 'in'
  if (openSkillId.value) openSkill({ id: openSkillId.value })
  else remember()
  await loadBoard()
}

async function leave() {
  try {
    await fetch('/api/logout', { method: 'POST' })
  } catch {
    // 退出只管本地状态，接口失败也不拦人。
  }
  auth.value = 'out'
  loginUser.value = ''
  loginRole.value = ''
  board.value = null
  error.value = ''
}

// 任一接口返回 401：统一退回登录页，不再靠整页刷新。
// 助手对话状态挂在模块级，重新登录后还能接着看；后台那一轮不会被掐。
function onUnauthorized() {
  if (auth.value !== 'in') return
  auth.value = 'out'
  loginUser.value = ''
  loginRole.value = ''
  board.value = null
}

onMounted(async () => {
  window.addEventListener('keydown', onKey)
  window.addEventListener(AUTH_EVENT, onUnauthorized)
  try {
    const response = await fetch('/api/session')
    const data = response.ok ? await response.json() : {}
    if (!data.authenticated) {
      auth.value = 'out'
      return
    }
    loginUser.value = data.user || ''
    loginRole.value = data.role || 'user'
    auth.value = 'in'
  } catch {
    auth.value = 'out'
    return
  }
  if (openSkillId.value) openSkill({ id: openSkillId.value })
  else remember()
  await loadBoard()
})

onUnmounted(() => {
  pageTransition?.skipTransition()
  pageTransition = null
  window.removeEventListener('keydown', onKey)
  window.removeEventListener(AUTH_EVENT, onUnauthorized)
})
</script>

<template>
  <LoginView v-if="auth !== 'in'" :checking="auth === 'checking'" @success="enter" />
  <div v-else class="shell" :class="{ 'with-workspace-status': agentMode }">
    <aside class="side">
      <p class="mark">OrBit</p>
      <nav>
          <button v-for="item in visibleModules" :key="item.id" type="button"
          :class="{ on: current === item.id }" :aria-current="current === item.id ? 'page' : undefined"
          :title="item.label" @pointerenter="preloadModule(item.id)"
          @focus="preloadModule(item.id)" @click="openModule(item.id)">
          <span class="short">{{ item.short }}</span>
        </button>
      </nav>
      <div class="who">
        <span class="who-name" :title="loginUser">
          {{ loginUser || '已登录' }}<template v-if="loginRole"> · {{ loginRole === 'admin' ? '管理员' : '用户' }}</template>
        </span>
        <button type="button" class="leave" @click="leave">退出</button>
      </div>
    </aside>

    <StatusBar :class="{ 'workspace-status': agentMode }" />
    <main ref="desk" class="desk" :class="{ fill: wide, slim: agentMode, reading: current === 'skills' && skillDoc, spread: (current === 'skills' && !skillDoc) || current === 'tool-statistics' }">
      <header v-if="!wide && !agentMode" class="top"><h1>{{ title }}</h1></header>

      <SuperAgentView v-if="current === 'agent'" :get-context="aiPageContext" @leave="openModule('workbench')" />
      <AgentLobby v-else-if="current === 'lobby'" :user="loginUser" :admin="loginRole === 'admin'" />
      <ScheduledTasks v-else-if="current === 'scheduled'" :admin="loginRole === 'admin'" />
      <ToolStatistics v-else-if="current === 'tool-statistics'" />

      <template v-else>
        <FunctionsView
          v-if="functionsLoaded"
          v-show="current === 'functions'"
          ref="functionsPage"
          :active="current === 'functions'"
          :plant="plant"
          :initial-route="functionRoute"
          @route-change="updateFunctionRoute"
          @plant-change="openPlant"
        />

        <p v-if="current !== 'functions' && error" class="banner">{{ error }}</p>
        <p v-else-if="current !== 'functions' && !board" class="banner">正在读取…</p>

        <MemoryGraphView v-else-if="current === 'logic'" />

        <template v-else-if="current === 'layout'">
          <ul class="rows">
            <li v-for="item in board.layout" :key="item.path">
              <strong>{{ item.label }}</strong>
              <code>{{ item.path }}</code>
            </li>
          </ul>
        </template>

        <TasksView v-else-if="current === 'tasks'" />

        <template v-else-if="current === 'skills'">
          <template v-if="skillDoc">
            <div class="reader-bar">
              <button type="button" class="back" @click="closeSkill">返回</button>
              <code>{{ skillDoc.path }}</code>
            </div>
            <div v-if="skillTies.reads.length || skillTies.readBy.length" class="reader-ties">
              <p v-if="skillTies.reads.length">
                <span>先读</span>
                <button
                  v-for="id in skillTies.reads"
                  :key="id"
                  type="button"
                  class="jump"
                  @click="openSkill({ id })"
                >{{ id }}</button>
              </p>
              <p v-if="skillTies.readBy.length">
                <span>会读它</span>
                <button
                  v-for="id in skillTies.readBy"
                  :key="id"
                  type="button"
                  class="jump"
                  @click="openSkill({ id })"
                >{{ id }}</button>
              </p>
            </div>
            <article class="sheet" v-html="skillHtml" @click="onSheetClick"></article>
          </template>
          <SkillsMap
            v-else
            :skills="board.skills"
            :picked="pickedSkillId"
            :error="skillDocError"
            @pick="pickedSkillId = $event"
            @open="openSkill"
          />
        </template>

        <template v-else-if="showPlaces">
          <div class="places">
            <article v-for="factory in grouped" :key="factory.id" class="card factory" :class="factory.id">
              <header><h3>{{ factory.label }}</h3></header>
              <div class="stages">
                <section v-for="env in factory.items" :key="env.id" :class="env.kind">
                  <div class="copy">
                    <h4 class="environment-label">
                      <span class="environment-stage">{{ env.kind === 'test' ? '测试环境' : '正式环境' }}</span>
                      <span>{{ env.id.includes('-wms-') ? 'WMS' : 'MES' }}</span>
                    </h4>
                    <p class="ip">{{ env.host }}</p>
                    <p class="where">{{ env.machine }} {{ env.database }}</p>
                    <p v-if="env.account || env.port" class="acct">
                      <span v-if="env.account"><em>账号</em><code>{{ env.account }}</code></span>
                      <span v-if="env.port"><em>端口</em><code>{{ env.port }}</code></span>
                    </p>
                  </div>
                  <ul class="acts">
                    <li v-for="action in actions" :key="action" :class="{ yes: allowed(env, action) }">
                      <svg viewBox="0 0 24 24" aria-hidden="true">
                        <path v-if="action === 'query'" d="M4 5h16v14H4zM4 10h16M4 15h16M10 5v14" />
                        <path v-else-if="action === 'write'" d="M4 19.5l4.5-1L19.5 7.5 16.5 4.5 5.5 15.5 4 19.5zM14.5 6.5l3 3" />
                        <path v-else-if="action === 'procwrite'" d="M9 6l-5 6 5 6M15 6l5 6-5 6" />
                        <path v-else d="M8 6.2v11.6L18 12 8 6.2z" />
                      </svg>
                      <span>{{ actionName[action] }}</span>
                      <i />
                    </li>
                  </ul>
                </section>
              </div>
            </article>
          </div>
        </template>
      </template>
    </main>
    <div class="module-scan" aria-hidden="true"></div>
    <AiAssistant v-if="!agentMode" @open-agent="openModule('agent')" />
  </div>
</template>

<style scoped src="./styles/app.css"></style>
