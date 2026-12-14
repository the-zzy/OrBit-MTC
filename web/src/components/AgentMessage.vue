<script setup>
import DOMPurify from 'dompurify'
import { marked } from 'marked'
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue'
import { highlightShell } from '../utils/shellHighlight'
import { deliverablesOf, isPreviewable } from '../utils/deliverables'
import OperationStatus from './OperationStatus.vue'

const props = defineProps({
  message: { type: Object, required: true },
  // 计划模式里，普通用户不看查库；Read、Bash、Edit 仍然显示。思考默认收起，点开才看正文。
  quiet: { type: Boolean, default: false },
  // 任务卡的 JSON 由卡片展示，对话里不重复贴出来。
  hideJson: { type: Boolean, default: false },
})

marked.setOptions({ gfm: true, breaks: true })

const root = ref(null)
const opened = ref({})
const grown = ref({})
const zoom = ref(null)
const zoomClose = ref(null)
const preview = ref(null)
const zipping = ref(false)
const zipError = ref('')
let summaryTimer = 0
const QUIET_NAMES = new Set(['Read', 'Bash', 'Edit', 'MultiEdit', 'Write'])
const PREVIEW_LINES = 3

function thoughtOpen(index) {
  return opened.value[index] === true
}

function toggleThought(index) {
  opened.value = { ...opened.value, [index]: !opened.value[index] }
}

function grownOpen(key) {
  return grown.value[key] === true
}

function toggleGrown(key) {
  grown.value = { ...grown.value, [key]: !grown.value[key] }
}

function textLines(text) {
  const value = String(text ?? '').replace(/\n$/, '')
  if (!value) return []
  return value.split('\n')
}

function clipText(text, open) {
  const rows = textLines(text)
  if (open || rows.length <= PREVIEW_LINES) return rows.join('\n')
  return rows.slice(0, PREVIEW_LINES).join('\n')
}

function extraLines(text) {
  return Math.max(0, textLines(text).length - PREVIEW_LINES)
}

// Bash 命令按关键字着色。原样插入的是我们自己的 span，尖括号已在分词器里转义。
function bashHtml(text) {
  return highlightShell(text)
}

function closeZoom() {
  zoom.value = null
}

async function openZoom(item) {
  if (!item) return
  zoom.value = item
  await nextTick()
  zoomClose.value?.focus()
}

function onZoomKey(event) {
  if (event.key !== 'Escape') return
  if (preview.value) closePreview()
  else closeZoom()
}

const writtenFiles = computed(() => deliverablesOf(props.message))
const checklistPath = computed(() => writtenFiles.value.find((item) => item.name === '00_交付清单.md')?.path)
const listedFiles = ref([])
watch(checklistPath, async (path, _, onCleanup) => {
  listedFiles.value = []
  if (!path) return
  const controller = new AbortController()
  onCleanup(() => controller.abort())
  try {
    const response = await fetch(`/api/files/core?path=${encodeURIComponent(path)}`, { signal: controller.signal })
    if (!response.ok) return
    const { paths } = await response.json()
    if (!controller.signal.aborted) {
      listedFiles.value = paths.map((path) => ({
        path, name: path.split('/').pop(), dir: path.slice(0, path.lastIndexOf('/')),
      }))
    }
  } catch {
    // Keep the files recorded in the conversation if the checklist cannot be read.
  }
}, { immediate: true })

const deliverables = computed(() => {
  const files = listedFiles.value.length
    ? [...writtenFiles.value.filter((item) => item.path === checklistPath.value), ...listedFiles.value]
    : writtenFiles.value
  return [...new Map(files.map((item) => [item.path, item])).values()]
})

function fileUrl(path) {
  return `/api/files?path=${encodeURIComponent(path)}`
}

async function openPreview(item) {
  if (!item) return
  preview.value = { ...item, text: '', loading: true, error: '', comparing: false, comparison: null }
  const panel = preview.value
  try {
    const response = await fetch(fileUrl(item.path))
    if (!response.ok) throw new Error(response.status === 404 ? '文件不在了' : '读不到文件')
    const text = await response.text()
    panel.text = text.length > 200000 ? `${text.slice(0, 200000)}\n…（只显示前 20 万字）` : text
  } catch (err) {
    panel.error = err instanceof Error ? err.message : '读不到文件'
  } finally {
    panel.loading = false
  }
}

async function showComparison() {
  const panel = preview.value
  panel.comparing = true
  if (panel.comparison) return
  panel.comparison = { loading: true, error: '', base: null, rows: [] }
  try {
    const response = await fetch(`/api/files/compare?path=${encodeURIComponent(panel.path)}`)
    const data = await response.json()
    if (!response.ok) throw new Error(data.detail || '读取对比失败')
    Object.assign(panel.comparison, data)
  } catch (err) {
    panel.comparison.error = err instanceof Error ? err.message : '读取对比失败'
  } finally {
    panel.comparison.loading = false
  }
}

function closePreview() {
  preview.value = null
}

async function downloadAll() {
  if (zipping.value) return
  zipping.value = true
  zipError.value = ''
  try {
    const response = await fetch('/api/files/zip', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ paths: deliverables.value.map((item) => item.path) }),
    })
    if (!response.ok) throw new Error('打包失败')
    const blob = await response.blob()
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `orbit-${Date.now()}.zip`
    link.click()
    URL.revokeObjectURL(url)
  } catch (err) {
    zipError.value = err instanceof Error ? err.message : '打包失败'
  } finally {
    zipping.value = false
  }
}

function onSummaryClick(event, item) {
  event.preventDefault()
  const details = event.currentTarget.parentElement
  window.clearTimeout(summaryTimer)
  if (event.detail >= 2) {
    openZoom(item)
    return
  }
  summaryTimer = window.setTimeout(() => {
    if (details) details.open = !details.open
  }, 220)
}

watch(() => zoom.value || preview.value, (item) => {
  if (item) window.addEventListener('keydown', onZoomKey)
  else window.removeEventListener('keydown', onZoomKey)
})

onBeforeUnmount(() => {
  window.clearTimeout(summaryTimer)
  window.removeEventListener('keydown', onZoomKey)
})

watch(
  () => (props.message.timeline || [])
    .map((item, index) => (item.kind === 'thinking' && thoughtOpen(index) ? item.text?.length || 0 : 0))
    .join(','),
  async (signature) => {
    if (!signature || /^0(,0)*$/.test(signature)) return
    await nextTick()
    root.value?.querySelectorAll('.thought.open .thought-text').forEach((node) => {
      node.scrollTop = node.scrollHeight
    })
  },
)

function spokenText(text) {
  let value = String(text || '')
  if (props.hideJson || props.quiet) {
    value = value.replace(/```json[\s\S]*?```/gi, '').replace(/```json[\s\S]*$/gi, '')
  }
  if (props.quiet) {
    value = value
      .split(/\n{2,}/)
      .filter((part) => !/library\/|先从这里看/.test(part))
      .join('\n\n')
  }
  return value.trim()
}

function markdown(text) {
  return DOMPurify.sanitize(marked.parse(spokenText(text)))
}

function toolKind(item) {
  const name = String(item.rawName || '')
  if (name.endsWith('__query')) return 'query'
  if (name.endsWith('__execute')) return 'execute'
  if (name.endsWith('__procedure')) return 'read'
  if (name === 'Edit' || name === 'MultiEdit') return 'edit'
  if (name === 'Write') return 'write'
  if (name === 'Bash') return 'bash'
  if (name === 'Read') return 'read'
  if (name === 'Grep' || name === 'Glob') return 'search'
  return 'other'
}

function toolVisible(item) {
  if (item.kind === 'text' || item.kind === 'thinking') return false
  if (!props.quiet) return true
  return QUIET_NAMES.has(String(item.rawName || ''))
}

function seconds(ms) {
  return Math.max(0.1, Math.round((ms || 0) / 100) / 10)
}

function pathOf(item) {
  const input = item.input || {}
  return String(input.file_path || input.notebook_path || '')
}

function diffRows(item) {
  const input = item.input || {}
  const before = String(input.old_string ?? input.old_source ?? '').replace(/\n$/, '')
  const after = String(input.new_string ?? input.new_source ?? '').replace(/\n$/, '')
  return buildDiff(before.split('\n'), after.split('\n'))
}

function buildDiff(a, b) {
  if (!a.length && !b.length) return []
  if (a.length * b.length > 60000) {
    return [
      ...a.map((text) => ({ sign: '-', text })),
      ...b.map((text) => ({ sign: '+', text })),
    ]
  }
  const m = a.length
  const n = b.length
  const table = Array.from({ length: m + 1 }, () => new Uint32Array(n + 1))
  for (let i = m - 1; i >= 0; i -= 1) {
    for (let j = n - 1; j >= 0; j -= 1) {
      table[i][j] = a[i] === b[j] ? table[i + 1][j + 1] + 1 : Math.max(table[i + 1][j], table[i][j + 1])
    }
  }
  const rows = []
  let i = 0
  let j = 0
  while (i < m && j < n) {
    if (a[i] === b[j]) {
      rows.push({ sign: ' ', text: a[i] })
      i += 1
      j += 1
    } else if (table[i + 1][j] >= table[i][j + 1]) {
      rows.push({ sign: '-', text: a[i] })
      i += 1
    } else {
      rows.push({ sign: '+', text: b[j] })
      j += 1
    }
  }
  while (i < m) rows.push({ sign: '-', text: a[i++] })
  while (j < n) rows.push({ sign: '+', text: b[j++] })
  return trimContext(rows)
}

function changeStat(item) {
  const kind = toolKind(item)
  if (kind !== 'edit' && kind !== 'write') return ''
  const rows = kind === 'write' ? writeRows(item) : diffRows(item)
  const added = rows.filter((row) => row.sign === '+').length
  const removed = rows.filter((row) => row.sign === '-').length
  const parts = []
  if (added) parts.push(`增加 ${added} 行`)
  if (removed) parts.push(`删除 ${removed} 行`)
  return parts.join('，')
}

function trimContext(rows) {
  const keep = new Array(rows.length).fill(false)
  rows.forEach((row, index) => {
    if (row.sign === ' ') return
    for (let k = Math.max(0, index - 2); k <= Math.min(rows.length - 1, index + 2); k += 1) keep[k] = true
  })
  const out = []
  let skipped = 0
  rows.forEach((row, index) => {
    if (keep[index]) {
      if (skipped) {
        out.push({ sign: '…', text: `省略 ${skipped} 行`, muted: true })
        skipped = 0
      }
      out.push(row)
    } else {
      skipped += 1
    }
  })
  if (skipped) out.push({ sign: '…', text: `省略 ${skipped} 行`, muted: true })
  return out
}

function writeRows(item) {
  const content = String((item.input || {}).content || '').replace(/\n$/, '')
  return content.split('\n').map((text) => ({ sign: '+', text }))
}

function sideRows(item) {
  const rows = toolKind(item) === 'write' ? writeRows(item) : diffRows(item)
  const pairs = []
  let index = 0
  while (index < rows.length) {
    const row = rows[index]
    if (row.sign !== '-' && row.sign !== '+') {
      pairs.push({ left: row, right: { ...row } })
      index += 1
      continue
    }
    const removed = []
    const added = []
    while (index < rows.length && (rows[index].sign === '-' || rows[index].sign === '+')) {
      if (rows[index].sign === '-') removed.push(rows[index])
      else added.push(rows[index])
      index += 1
    }
    const count = Math.max(removed.length, added.length)
    for (let line = 0; line < count; line += 1) {
      pairs.push({
        left: removed[line] || { sign: ' ', text: '', empty: true },
        right: added[line] || { sign: ' ', text: '', empty: true },
      })
    }
  }
  return pairs
}

function shownSideRows(item, index) {
  const rows = sideRows(item)
  if (grownOpen(`${index}:diff`) || rows.length <= PREVIEW_LINES) return rows
  return rows.slice(0, PREVIEW_LINES)
}

function querySql(item) {
  const input = item.input || {}
  return String(input.sql || input.query || input.statement || '')
}

function shownQueryRows(item, index) {
  const data = parseQuery(item)
  if (!data) return []
  if (grownOpen(`${index}:out`) || data.rows.length <= PREVIEW_LINES) return data.rows
  return data.rows.slice(0, PREVIEW_LINES)
}

function sideClass(cell) {
  if (!cell || cell.empty) return 'pad'
  if (cell.muted || cell.sign === '…') return 'gap'
  if (cell.sign === '-') return 'del'
  if (cell.sign === '+') return 'add'
  return 'ctx'
}

function procedureDiffId(item) {
  if (!item.rawName?.endsWith('orbit-local-sql__update_local_procedure') || item.isError) return ''
  function find(data) {
    if (typeof data === 'string') {
      try { return find(JSON.parse(data)) } catch { return '' }
    }
    if (Array.isArray(data)) return data.map(find).find(Boolean) || ''
    if (!data || typeof data !== 'object') return ''
    if (/^[a-f0-9]{32}$/.test(data.procedureDiffId || '')) return data.procedureDiffId
    return find(data.structuredContent) || find(data.structured_content) || find(data.content) || find(data.text)
  }
  return find(item.result)
}

async function openProcedureDiff(item) {
  const panel = { name: '存储过程差异', summary: item.input?.path, procedureDiff: true, loading: true, compact: false }
  zoom.value = panel
  const activePanel = zoom.value
  await nextTick()
  zoomClose.value?.focus()
  try {
    const response = await fetch(`/api/agent/procedure-diffs/${procedureDiffId(item)}`)
    if (!response.ok) throw new Error()
    const comparison = await response.json()
    if (zoom.value === activePanel) {
      zoom.value = { ...panel, loading: false, comparison, summary: `${comparison.database} / ${comparison.procedure}` }
    }
  } catch {
    if (zoom.value === activePanel) {
      zoom.value = { ...panel, loading: false, error: true }
    }
  }
}

const procedureDiffs = computed(() => (props.message.timeline || []).filter(procedureDiffId))
const procedureRows = computed(() => {
  const rows = zoom.value?.comparison?.rows || []
  if (!zoom.value?.compact) return rows
  return trimContext(rows.map((row) => ({ ...row, sign: row.changed ? '+' : ' ' })))
})

function parseQuery(item) {
  try {
    const data = JSON.parse(item.result || '')
    if (!Array.isArray(data.columns) || !Array.isArray(data.rows)) return null
    return data
  } catch {
    return null
  }
}

function cell(value) {
  if (value === null || value === undefined) return 'NULL'
  if (typeof value === 'object') return JSON.stringify(value)
  return String(value)
}

const meta = computed(() => props.message.meta)
const outcomeLabels = {
  cancelled: '本轮已停止',
  interrupted: '本轮中断，留档中只有用户请求',
  incomplete: '本轮结束时未收到完整回复',
  overloaded: '模型服务繁忙',
  rate_limited: '模型服务限流',
  certificate_error: '模型服务证书校验失败',
  policy_blocked: '执行被策略拦截',
  worker_failed: '工作台执行异常',
  process_failed: '助手进程执行失败',
  unknown_error: '助手执行失败',
  archive_failed: '本轮留档失败',
}
const turnStatus = computed(() => {
  const result = meta.value
  if (result?.outcome === 'cancelled' || result?.outcome === 'interrupted') {
    return { state: 'info', text: outcomeLabels[result.outcome] }
  }
  const error = result?.failureMessage || props.message.error || outcomeLabels[result?.outcome]
    || (result?.exitCode ? `助手请求失败 · 退出码 ${result.exitCode}` : '')
  if (error) return { state: 'error', text: error }
  if (result?.outcome === 'completed') {
    const hasReply = props.message.timeline?.some((step) => step.kind === 'text' && step.text?.trim())
    return hasReply ? { state: 'success', text: '助手已结束本轮回复' }
      : { state: 'info', text: '本轮已结束，模型未返回正文' }
  }
  return null
})

// token 一律按 M（百万）单位显示，三位有效数字。
// 长对话里缓存命中会堆到几千万，原始数字又长又占地方。
function tokens(usage) {
  if (!usage || typeof usage !== 'object') return ''
  const input = Number(usage.input_tokens || 0)
  const output = Number(usage.output_tokens || 0)
  const cacheRead = Number(usage.cache_read_input_tokens || 0)
  const cacheWrite = Number(usage.cache_creation_input_tokens || 0)
  const total = input + output + cacheRead + cacheWrite
  if (!total) return ''
  const scaled = total / 1000000
  const text = scaled >= 1 ? scaled.toFixed(2) : scaled.toPrecision(3)
  return `${text}M`
}

function money(cost) {
  if (!cost || typeof cost !== 'object') return ''
  const amount = Number(cost.total || 0)
  if (!amount) return ''
  const text = amount < 0.01 ? amount.toFixed(6) : amount.toFixed(4)
  return `¥${text}`
}
</script>

<template>
  <div ref="root" class="transcript">
    <template v-for="(item, index) in message.timeline" :key="index">
      <div v-if="item.kind === 'thinking'" class="thought" :class="{ live: item.running, open: thoughtOpen(index) }">
        <button type="button" class="thought-bar" :aria-expanded="thoughtOpen(index)" @click="toggleThought(index)">
          <span class="chev" aria-hidden="true"></span>
          <span class="dot thought-dot" aria-hidden="true"></span>
          <span v-if="item.running">正在思考…</span>
          <span v-else-if="item.ms">思考了 {{ seconds(item.ms) }}s</span>
          <span v-else>思考摘要</span>
        </button>
        <div class="thought-body">
          <div class="thought-clip">
            <p class="thought-text">{{ item.text || (item.running ? '' : '没有留下思考内容。') }}<span v-if="item.running && thoughtOpen(index)" class="caret" aria-hidden="true"></span></p>
          </div>
        </div>
      </div>

      <div v-else-if="item.kind === 'text' && spokenText(item.text)" class="markdown" v-html="markdown(item.text)"></div>

      <p v-else-if="item.kind === 'notice'" class="notice-line">{{ item.text }}</p>

      <details v-else-if="toolVisible(item) && !procedureDiffId(item)" class="tool" :class="[toolKind(item), { failed: item.isError }]" :open="item.open ?? (toolKind(item) === 'edit' || toolKind(item) === 'write' || toolKind(item) === 'bash' || toolKind(item) === 'query')">
        <summary @click="onSummaryClick($event, item)">
          <svg class="tool-icon" viewBox="0 0 24 24" aria-hidden="true">
            <path v-if="toolKind(item) === 'bash'" d="M5 7l4 5-4 5M12 17h7" />
            <path v-else-if="toolKind(item) === 'edit' || toolKind(item) === 'write'" d="M5 3h10l4 4v14H5zM14 3v5h5M8 14l2 2 5-5" />
            <path v-else-if="toolKind(item) === 'query'" d="M4 6c0-2 16-2 16 0s-16 2-16 0zM4 6v12c0 2 16 2 16 0V6M4 12c0 2 16 2 16 0" />
            <path v-else d="M5 3h10l4 4v14H5zM14 3v5h5" />
          </svg>
          <strong class="tool-title">{{ item.name }}</strong>
          <span class="tool-summary">{{ item.summary }}</span>
          <span v-if="changeStat(item)" class="tool-state">{{ changeStat(item) }}</span>
          <OperationStatus v-if="item.running" inline state="busy">{{ toolKind(item) === 'query' ? '查询中…' : '执行中…' }}</OperationStatus>
          <OperationStatus v-else-if="item.isError" inline state="error">执行失败</OperationStatus>
          <OperationStatus v-else-if="item.result" inline state="success">{{ toolKind(item) === 'query' ? '查询完成' : '执行完成' }}</OperationStatus>
        </summary>

        <div v-if="toolKind(item) === 'bash'" class="tool-body io" @dblclick="openZoom(item)">
          <div class="io-part">
            <div class="io-label">IN</div>
            <div class="io-content">
              <pre class="bash-in" v-html="bashHtml(clipText((item.input || {}).command, grownOpen(index + ':in')))"></pre>
              <button v-if="extraLines((item.input || {}).command)" type="button" class="more" @click.stop="toggleGrown(index + ':in')" @dblclick.stop>
                {{ grownOpen(index + ':in') ? '收起' : `还有 ${extraLines((item.input || {}).command)} 行` }}
              </button>
            </div>
          </div>
          <div class="io-part">
            <div class="io-label">OUT</div>
            <div class="io-content">
              <pre v-if="item.result">{{ clipText(item.result, grownOpen(index + ':out')) }}</pre>
              <p v-else-if="item.running" class="hint">正在执行…</p>
              <p v-else class="hint">没有输出。</p>
              <button v-if="item.result && extraLines(item.result)" type="button" class="more" @click.stop="toggleGrown(index + ':out')" @dblclick.stop>
                {{ grownOpen(index + ':out') ? '收起' : `还有 ${extraLines(item.result)} 行` }}
              </button>
            </div>
          </div>
        </div>

        <div v-else-if="toolKind(item) === 'edit' || toolKind(item) === 'write'" class="tool-body split" :class="{ tall: grownOpen(index + ':diff') }" @dblclick="openZoom(item)">
          <div class="split-head">
            <span>原来</span>
            <span>改后</span>
          </div>
          <div v-for="(pair, line) in shownSideRows(item, index)" :key="line" class="split-row">
            <div class="split-cell" :class="sideClass(pair.left)">{{ pair.left.text || ' ' }}</div>
            <div class="split-cell" :class="sideClass(pair.right)">{{ pair.right.text || ' ' }}</div>
          </div>
          <p v-if="!sideRows(item).length" class="hint">没有可显示的改动。</p>
          <button v-if="sideRows(item).length > PREVIEW_LINES" type="button" class="more" @click.stop="toggleGrown(index + ':diff')" @dblclick.stop>
            {{ grownOpen(index + ':diff') ? '收起' : `还有 ${sideRows(item).length - PREVIEW_LINES} 行` }}
          </button>
        </div>

        <div v-else-if="toolKind(item) === 'query'" class="tool-body io" @dblclick="openZoom(item)">
          <div class="io-part">
            <div class="io-label">IN</div>
            <div class="io-content">
              <pre class="sql">{{ clipText(querySql(item), grownOpen(index + ':in')) || '（没有 SQL）' }}</pre>
              <button v-if="extraLines(querySql(item))" type="button" class="more" @click.stop="toggleGrown(index + ':in')" @dblclick.stop>
                {{ grownOpen(index + ':in') ? '收起' : `还有 ${extraLines(querySql(item))} 行` }}
              </button>
            </div>
          </div>
          <div class="io-part">
            <div class="io-label">OUT</div>
            <div class="io-content">
              <template v-if="parseQuery(item)">
                <div class="table-wrap" tabindex="0" role="region" aria-label="查询结果预览">
                  <table class="data-pane" aria-label="SQL 查询结果">
                    <thead>
                      <tr><th v-for="column in parseQuery(item).columns" :key="column">{{ column }}</th></tr>
                    </thead>
                    <tbody>
                      <tr v-for="(row, r) in shownQueryRows(item, index)" :key="r">
                        <td v-for="(cellValue, c) in row" :key="c">{{ cell(cellValue) }}</td>
                      </tr>
                    </tbody>
                  </table>
                </div>
                <p class="hint">共 {{ parseQuery(item).rows.length }} 行<span v-if="parseQuery(item).source"> · {{ parseQuery(item).source }}</span></p>
                <button v-if="parseQuery(item).rows.length > PREVIEW_LINES" type="button" class="more" @click.stop="toggleGrown(index + ':out')" @dblclick.stop>
                  {{ grownOpen(index + ':out') ? '收起' : `还有 ${parseQuery(item).rows.length - PREVIEW_LINES} 行` }}
                </button>
              </template>
              <template v-else>
                <pre v-if="item.result">{{ clipText(item.result, grownOpen(index + ':out')) }}</pre>
                <p v-else-if="item.running" class="hint">正在查询…</p>
                <p v-else class="hint">没有输出。</p>
                <button v-if="item.result && extraLines(item.result)" type="button" class="more" @click.stop="toggleGrown(index + ':out')" @dblclick.stop>
                  {{ grownOpen(index + ':out') ? '收起' : `还有 ${extraLines(item.result)} 行` }}
                </button>
              </template>
            </div>
          </div>
        </div>

        <div v-else class="tool-body" @dblclick="openZoom(item)">
          <pre v-if="item.result">{{ clipText(item.result, grownOpen(index + ':out')) }}</pre>
          <p v-else-if="item.running" class="hint">运行中…</p>
          <p v-else class="hint">没有输出。</p>
          <button v-if="item.result && extraLines(item.result)" type="button" class="more" @click.stop="toggleGrown(index + ':out')" @dblclick.stop>
            {{ grownOpen(index + ':out') ? '收起' : `还有 ${extraLines(item.result)} 行` }}
          </button>
        </div>
      </details>
    </template>

    <div v-if="deliverables.length" class="deliv">
      <div class="deliv-head">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6h6l2 2h8v10H4z" /></svg>
        <strong>核心文件</strong>
        <span class="deliv-count">{{ deliverables.length }} 个</span>
        <button type="button" class="deliv-zip" :disabled="zipping" @click="downloadAll">
          {{ zipping ? '打包中…' : '打包下载' }}
        </button>
      </div>
      <div v-for="item in deliverables" :key="item.path" class="deliv-row">
        <span class="deliv-name" :title="item.path">{{ item.name }}</span>
        <span class="deliv-dir">{{ item.dir }}</span>
        <button v-if="isPreviewable(item.name)" type="button" class="deliv-act" @click="openPreview(item)">预览</button>
        <a class="deliv-act" :href="fileUrl(item.path)" :download="item.name">下载</a>
      </div>
      <p v-if="zipError" class="deliv-error">{{ zipError }}</p>
    </div>

    <Teleport to="body">
      <div v-if="zoom" class="zoom-back" @mousedown.self="closeZoom">
        <div class="zoom-panel" role="dialog" aria-modal="true" :aria-label="zoom.name || '全部内容'">
          <div class="zoom-bar">
            <strong>{{ zoom.name }}</strong>
            <span>{{ zoom.summary }}</span>
            <button v-if="zoom.comparison" type="button" class="zoom-close" :aria-pressed="zoom.compact" @click="zoom.compact = !zoom.compact">
              {{ zoom.compact ? '显示全部 SQL' : '省略未修改行' }}
            </button>
            <button ref="zoomClose" type="button" class="zoom-close" @click="closeZoom">关闭</button>
          </div>
          <div class="zoom-body">
            <template v-if="zoom.procedureDiff">
              <p v-if="zoom.loading" class="hint" role="status">正在加载差异…</p>
              <p v-else-if="zoom.error" class="hint" role="alert">无法加载差异，请关闭后重试。</p>
              <div v-else class="split flat procedure-comparison" tabindex="0" aria-label="存储过程代码对照">
                <div class="split-head"><span>原代码（库内）</span><span>修改后</span></div>
                <p v-if="!zoom.comparison.rows.some(row => row.changed)" class="hint">原代码和修改后代码一致，没有差异。</p>
                <template v-for="(row, line) in procedureRows" :key="line">
                  <div v-if="row.muted" class="split-cell gap procedure-gap">{{ row.text }}未修改</div>
                  <div v-else class="split-row">
                    <div class="split-cell procedure-line" :class="row.left ? (row.changed ? 'del' : 'ctx') : 'pad'"><span>{{ row.left?.[0] }}</span><code>{{ row.left?.[1] || ' ' }}</code></div>
                    <div class="split-cell procedure-line" :class="row.right ? (row.changed ? 'add' : 'ctx') : 'pad'"><span>{{ row.right?.[0] }}</span><code>{{ row.right?.[1] || ' ' }}</code></div>
                  </div>
                </template>
              </div>
            </template>
            <div v-else-if="toolKind(zoom) === 'bash'" class="tool-body io flat">
              <div class="io-part">
                <div class="io-label">IN</div>
                <div class="io-content">
                  <pre class="bash-in" v-html="bashHtml((zoom.input || {}).command)"></pre>
                </div>
              </div>
              <div class="io-part">
                <div class="io-label">OUT</div>
                <div class="io-content">
                  <pre v-if="zoom.result">{{ zoom.result }}</pre>
                  <p v-else class="hint">没有输出。</p>
                </div>
              </div>
            </div>
            <div v-else-if="toolKind(zoom) === 'edit' || toolKind(zoom) === 'write'" class="tool-body split flat">
              <div class="split-head">
                <span>原来</span>
                <span>改后</span>
              </div>
              <div v-for="(pair, line) in sideRows(zoom)" :key="line" class="split-row">
                <div class="split-cell" :class="sideClass(pair.left)">{{ pair.left.text || ' ' }}</div>
                <div class="split-cell" :class="sideClass(pair.right)">{{ pair.right.text || ' ' }}</div>
              </div>
            </div>
            <div v-else-if="toolKind(zoom) === 'query'" class="tool-body io flat">
              <div class="io-part">
                <div class="io-label">IN</div>
                <div class="io-content">
                  <pre class="sql">{{ querySql(zoom) || '（没有 SQL）' }}</pre>
                </div>
              </div>
              <div class="io-part">
                <div class="io-label">OUT</div>
                <div class="io-content">
                  <div v-if="parseQuery(zoom)" class="table-wrap" tabindex="0" role="region" aria-label="完整查询结果">
                    <table class="data-pane" aria-label="SQL 查询结果">
                      <thead>
                        <tr><th v-for="column in parseQuery(zoom).columns" :key="column">{{ column }}</th></tr>
                      </thead>
                      <tbody>
                        <tr v-for="(row, r) in parseQuery(zoom).rows" :key="r">
                          <td v-for="(cellValue, c) in row" :key="c">{{ cell(cellValue) }}</td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                  <pre v-else-if="zoom.result">{{ zoom.result }}</pre>
                  <p v-else class="hint">没有输出。</p>
                </div>
              </div>
            </div>
            <div v-else class="tool-body flat">
              <pre v-if="zoom.result">{{ zoom.result }}</pre>
              <p v-else class="hint">没有输出。</p>
            </div>
          </div>
        </div>
      </div>
    </Teleport>

    <Teleport to="body">
      <div v-if="preview" class="zoom-back" @mousedown.self="closePreview">
        <div class="zoom-panel" role="dialog" aria-modal="true" :aria-label="preview.name">
          <div class="zoom-bar">
            <strong>{{ preview.name }}</strong>
            <span>{{ preview.path }}</span>
            <a class="deliv-act" :href="fileUrl(preview.path)" :download="preview.name">下载</a>
            <button type="button" class="zoom-close" @click="closePreview">关闭</button>
          </div>
          <div class="zoom-body">
            <div class="file-modes" role="group" aria-label="文件查看方式">
              <button type="button" class="deliv-act" :aria-pressed="!preview.comparing" @click="preview.comparing = false">当前版本</button>
              <button type="button" class="deliv-act" :aria-pressed="preview.comparing" @click="showComparison">版本对比</button>
            </div>
            <template v-if="preview.comparing">
              <p v-if="preview.comparison.loading" class="hint">读取对比中…</p>
              <p v-else-if="preview.comparison.error" class="hint">{{ preview.comparison.error }}</p>
              <template v-else>
                <p class="hint">{{ preview.comparison.base ? `上一个版本 ${preview.comparison.base.slice(0, 7)} → 当前版本` : '没有上一个版本，当前内容为新增' }}</p>
                <pre v-if="preview.comparison.rows.length" class="file-preview file-diff"><span v-for="(line, index) in preview.comparison.rows" :key="index" :class="{ removed: line.startsWith('-'), added: line.startsWith('+'), position: line.startsWith('@@') }">{{ line + '\n' }}</span></pre>
                <p v-else class="hint">文件内容没有差异。</p>
              </template>
            </template>
            <p v-else-if="preview.loading" class="hint">读取中…</p>
            <p v-else-if="preview.error" class="hint">{{ preview.error }}</p>
            <pre v-else class="file-preview">{{ preview.text || '（空文件）' }}</pre>
          </div>
        </div>
      </div>
    </Teleport>

    <OperationStatus v-for="(item, index) in procedureDiffs" :key="procedureDiffId(item)" state="success">
      存储过程变更记录 <button type="button" class="procedure-diff-link" @click="openProcedureDiff(item)">查看差异{{ procedureDiffs.length > 1 ? ` ${index + 1}` : '' }}</button>
    </OperationStatus>
    <OperationStatus v-if="turnStatus" :state="turnStatus.state">
      {{ turnStatus.text }}
    </OperationStatus>
    <OperationStatus v-if="meta?.archived === false && meta.outcome !== 'archive_failed'" state="error">本轮留档失败</OperationStatus>
    <details v-if="message.stderr" class="tool-stderr">
      <summary>进程 stderr</summary>
      <pre>{{ message.stderr }}</pre>
    </details>
    <p v-if="meta && !quiet" class="tool-meta">
      <span v-if="meta.turns !== undefined">{{ meta.turns }} 轮 · {{ seconds(meta.durationMs) }}s</span>
      <span v-if="money(meta.cost)" :title="'按 ' + (meta.cost.basis || '') + ' 折算'"> · {{ money(meta.cost) }}</span>
      <span v-if="tokens(meta.usage)"> · {{ tokens(meta.usage) }}</span>
      <span v-if="meta.traceId" class="trace-id" :title="'trace ' + meta.traceId"> · trace {{ meta.traceId.slice(0, 8) }}</span>
      <span v-if="meta.exitCode" class="tool-error-code"> · 退出码 {{ meta.exitCode }}</span>
    </p>
  </div>
</template>

<style scoped src="../styles/agent-markdown.css"></style>

<style scoped>
.transcript { display: flex; flex-direction: column; gap: 8px; }
/* 正文主体留卡片底色，思考条和结尾句共用浅底色带，形成上中下三块 */
.markdown :deep(p:last-of-type) {
  margin: 3px 0 0;
  padding: 6px 9px;
  border-radius: 8px;
  background: var(--s-f1ede2);
}

.thought {
  padding: 5px 10px;
  border-left: 2px solid var(--b-cfc4b2);
  border-radius: 8px;
  background: var(--s-f1ede2);
}
.thought.live { border-left-color: var(--b-7d9a84); }
.thought-bar {
  display: flex; align-items: center; gap: 7px;
  padding: 0; border: 0; background: none; color: var(--t-8a7f71);
  font: inherit; font-size: 12px; cursor: pointer;
}
.chev {
  width: 0; height: 0;
  border-top: 3.5px solid transparent;
  border-bottom: 3.5px solid transparent;
  border-left: 5px solid var(--b-b3a795);
  transition: transform 0.18s ease;
}
.thought.open .chev { transform: rotate(90deg); }
.thought-dot { background: var(--s-b3a795); }
.thought.live .thought-dot {
  background: var(--s-496552);
  animation: thought-pulse 1.1s ease-in-out infinite;
}
.thought-body { display: grid; grid-template-rows: 0fr; transition: grid-template-rows 0.22s ease; }
.thought.open .thought-body { grid-template-rows: 1fr; }
.thought-clip { min-height: 0; overflow: hidden; }
.thought-text {
  margin: 6px 0 2px; max-height: 140px; overflow: auto;
  color: var(--t-8a7f71); font-size: 12.5px; line-height: 1.65; font-style: italic; white-space: pre-wrap;
}
.caret {
  display: inline-block; width: 6px; height: 0.95em; margin-left: 2px;
  background: var(--s-7d9a84); vertical-align: text-bottom; animation: thought-blink 1s steps(1) infinite;
}
@keyframes thought-pulse {
  0%, 100% { opacity: 1; transform: scale(1); }
  50% { opacity: 0.35; transform: scale(0.7); }
}
@keyframes thought-blink { 50% { opacity: 0; } }
@media (prefers-reduced-motion: reduce) {
  .thought.live .thought-dot, .caret, .chev, .thought-body { animation: none; transition: none; }
}

.tool {
  border: 1px solid var(--b-ded4c4); border-radius: 9px; overflow: hidden; background: var(--s-f8f4ea);
}
.tool.failed { border-color: var(--b-d3a49e); }
.tool summary {
  display: flex; align-items: center; gap: 8px;
  padding: 7px 10px; background: var(--s-f1ebe0); cursor: pointer; list-style: none;
}
.tool summary::-webkit-details-marker { display: none; }
.tool-icon { width: 14px; height: 14px; flex: none; fill: none; stroke: var(--t-7d7264); stroke-width: 1.7; stroke-linecap: round; stroke-linejoin: round; }
.tool-title { flex: none; color: var(--t-3f5748); font-size: 12.5px; font-weight: 650; }
.tool-summary {
  flex: 1; min-width: 0; overflow: hidden; color: var(--t-8a7f71); font-size: 11.5px;
  font-family: ui-monospace, Consolas, monospace; text-overflow: ellipsis; white-space: nowrap;
}
.tool-state { flex: none; color: var(--t-8a7f71); font-size: 11px; }
.tool-state.bad { color: var(--t-a3423a); }
.tool-body { border-top: 1px solid var(--b-ded4c4); cursor: zoom-in; }
.tool-body.flat { cursor: auto; border-top: 0; }

.tool-body pre {
  margin: 0; padding: 9px 11px; max-height: 260px; overflow: auto;
  font-family: ui-monospace, Consolas, monospace; font-size: 11.5px; line-height: 1.55;
  white-space: pre-wrap; word-break: break-word; color: var(--t-3f3a33);
}
.tool-body pre.sql { background: var(--s-f4efe5); }

.io-part {
  display: grid;
  grid-template-columns: 56px minmax(0, 1fr);
  align-items: start;
}
.io-part + .io-part { border-top: 1px solid var(--b-e0d6c6); }
.io-label {
  padding: 11px 10px 0 12px;
  border-right: 1px solid var(--b-e0d6c6);
  color: var(--t-6d6458);
  font-size: 10.5px;
  font-weight: 700;
  letter-spacing: 0.08em;
  white-space: nowrap;
}
.io-content { min-width: 0; }
.bash-in {
  background: var(--s-2f3330);
  color: var(--t-e8e4da);
}
/* 命令块底色固定是深色，配色不跟主题翻转，直接写死一套高对比颜色。 */
.sh-cmd { color: #7fd6a3; font-weight: 600; }
.sh-kw { color: #6ba4ee; }
.sh-str { color: #d9a441; }
.sh-var { color: #c58af9; }
.sh-op { color: #9aa4aa; font-weight: 600; }
.sh-flag { color: #e8e4da; }
.sh-comment { color: #7d7a74; font-style: italic; }
.more {
  display: block;
  width: 100%;
  padding: 4px 11px 6px;
  border: 0;
  background: transparent;
  color: var(--t-6d6458);
  font: inherit;
  font-size: 11.5px;
  text-align: left;
  cursor: pointer;
}
.more:hover { color: var(--t-3f5748); }

.split.tall { max-height: 360px; overflow: auto; }
.split-head, .split-row { display: grid; grid-template-columns: 1fr 1fr; }
.split-head {
  position: sticky; top: 0; z-index: 1;
  background: var(--s-efe8db); color: var(--t-5c5347); font-size: 11px; font-weight: 650;
}
.split-head span { padding: 4px 8px; }
.split-head span + span, .split-cell + .split-cell { border-left: 1px solid var(--b-e0d6c6); }
.split-cell {
  padding: 1px 8px; min-width: 0;
  font-family: ui-monospace, Consolas, monospace; font-size: 11.5px; line-height: 1.55;
  white-space: pre-wrap; word-break: break-word; color: var(--t-3f3a33);
}
.split-cell.del { background: var(--s-f6d4ce); color: var(--t-8d2f28); text-decoration: line-through; }
.split-cell.add { background: var(--s-d5efd2); color: var(--t-1d6a32); }
.split-cell.gap { color: var(--t-a49a8c); font-style: italic; }
.split-cell.pad { background: var(--s-f7f3eb); }

.table-wrap {
  max-height: 280px;
  overflow: auto;
  scrollbar-width: thin;
  scrollbar-color: var(--b-d4c6b4) transparent;
}
table { width: 100%; border-collapse: collapse; font-size: 11.5px; }
th, td { padding: 5px 9px; border-bottom: 1px solid var(--b-e8e0d2); text-align: left; white-space: nowrap; }
th { position: sticky; top: 0; background: var(--s-efe8db); color: var(--t-5c5347); font-weight: 600; }
td { font-family: ui-monospace, Consolas, monospace; color: var(--t-3f3a33); }

.hint { margin: 8px 11px; color: var(--t-8a7f71); font-size: 11.5px; }
.tool-meta { margin: 2px 0 0; color: var(--t-8a7f71); font-size: 11px; }
.trace-id { font-family: ui-monospace, SFMono-Regular, Consolas, monospace; }
.notice-line { margin: 2px 0; padding: 5px 9px; border-left: 2px solid var(--b-c8a45c); background: var(--s-f7f1e2); color: var(--t-6f6256); font-size: 12px; }
.tool-error-code { color: var(--t-a4453c); }
.tool-stderr { margin: 4px 0 0; font-size: 11px; color: var(--t-8a7f71); }
.tool-stderr summary { cursor: pointer; }
.tool-stderr pre { margin: 4px 0 0; padding: 6px 8px; background: var(--s-f6f1e8); border-radius: 4px; white-space: pre-wrap; word-break: break-all; }
.dot { width: 7px; height: 7px; border-radius: 50%; display: inline-block; }

.deliv {
  border: 1px solid var(--b-ded4c4);
  border-radius: 9px;
  overflow: hidden;
  background: var(--s-f8f4ea);
}
.deliv-head {
  display: flex;
  align-items: center;
  gap: 7px;
  padding: 6px 10px;
  background: var(--s-f1ebe0);
  border-bottom: 1px solid var(--b-ded4c4);
}
.deliv-head svg {
  width: 14px;
  height: 14px;
  flex: none;
  fill: none;
  stroke: var(--t-7d9a84);
  stroke-width: 1.6;
  stroke-linejoin: round;
}
.deliv-head strong { color: var(--t-3f5748); font-size: 12.5px; font-weight: 650; }
.deliv-count { color: var(--t-8a7f71); font-size: 11px; }
.deliv-zip {
  margin-left: auto;
  padding: 2px 9px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-496552);
  font: inherit;
  font-size: 11px;
  cursor: pointer;
}
.deliv-zip:hover:not(:disabled) { border-color: var(--b-496552); background: var(--s-e2ecdf); }
.deliv-zip:disabled { color: var(--t-b3a795); cursor: default; }
.deliv-row {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 10px;
  border-top: 1px solid var(--b-e8e0d2);
}
.deliv-head + .deliv-row { border-top: 0; }
.deliv-name {
  max-width: 45%;
  overflow: hidden;
  color: var(--t-3d342b);
  font-family: ui-monospace, Consolas, monospace;
  font-size: 12px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.deliv-dir {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  color: var(--t-8a7f71);
  font-family: ui-monospace, Consolas, monospace;
  font-size: 11px;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.deliv-act {
  flex: none;
  padding: 2px 9px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-fdfaf3);
  color: var(--t-496552);
  font: inherit;
  font-size: 11px;
  text-decoration: none;
  cursor: pointer;
}
.deliv-act:hover { border-color: var(--b-496552); background: var(--s-e2ecdf); }
.deliv-error { margin: 4px 10px 8px; color: var(--t-a3423a); font-size: 11.5px; }
.file-modes { display: flex; gap: 6px; padding: 8px 12px; }
.file-modes button[aria-pressed="true"] { font-weight: 700; border-color: var(--b-496552); }
.file-diff span { display: block; min-width: max-content; }
.file-diff .removed { background: var(--s-f6d4ce); color: var(--t-8d2f28); }
.file-diff .added { background: var(--s-d5efd2); color: var(--t-1d6a32); }
.file-diff .position { opacity: .65; }
.file-preview {
  margin: 0;
  padding: 12px 14px;
  color: var(--t-3f3a33);
  font-family: ui-monospace, Consolas, monospace;
  font-size: 12px;
  line-height: 1.6;
  white-space: pre-wrap;
  word-break: break-word;
}

.zoom-back {
  position: fixed;
  inset: 0;
  z-index: 200;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 28px 18px;
  background: rgba(var(--shadow-rgb), 0.46);
}
.zoom-panel {
  display: flex;
  flex-direction: column;
  width: min(960px, 100%);
  max-height: min(86vh, 900px);
  overflow: hidden;
  background: var(--s-f8f4ea);
  border: 1px solid var(--b-ded4c4);
  border-radius: 12px;
  box-shadow: 0 18px 50px rgba(var(--shadow-rgb), 0.28);
}
.zoom-bar {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  background: var(--s-f1ebe0);
  border-bottom: 1px solid var(--b-ded4c4);
}
.zoom-bar strong { flex: none; color: var(--t-3f5748); font-size: 13px; }
.zoom-bar span {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  color: var(--t-8a7f71);
  font-family: ui-monospace, Consolas, monospace;
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.zoom-close {
  flex: none;
  padding: 4px 8px;
  border: 0;
  background: transparent;
  color: var(--t-5c5347);
  font: inherit;
  font-size: 12.5px;
  cursor: pointer;
}
.zoom-close:hover { color: var(--t-3f5748); }
.zoom-body { min-height: 0; overflow: auto; }
.procedure-diff-link { color: inherit; font: inherit; background: transparent; border: 0; padding: 0; cursor: pointer; text-decoration: underline; text-underline-offset: 3px; }
.procedure-gap { text-align: center; }
.procedure-comparison .split-head { position: sticky; top: 0; z-index: 1; background: var(--s-e2ecdf); }
.procedure-comparison .split-row, .procedure-comparison .split-head { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.procedure-comparison .procedure-line { display: grid; grid-template-columns: 3.5em minmax(0, 1fr); gap: 10px; }
.procedure-line > span { text-align: right; opacity: .65; user-select: none; }
.procedure-line code { white-space: pre-wrap; overflow-wrap: anywhere; font: inherit; }
.zoom-body .tool-body pre,
.zoom-body .table-wrap,
.zoom-body .split.tall { max-height: none; }
</style>
