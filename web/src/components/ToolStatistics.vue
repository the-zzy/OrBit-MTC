<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'

const days = ref(7)
const start = ref('')
const end = ref('')
const metric = ref('calls')
const colors = ['#26a6c6', '#48bd92', '#e6a44f', '#839aff', '#df79a6', '#a689df', '#aec65a', '#e0795d', '#67b5f4', '#c9a578']
const category = ref('全部')
const sort = ref('calls')
const report = ref(null)
const error = ref('')
const loading = ref(false)
let controller
const archive = ref(null)
const archiveError = ref('')
const archiveLoading = ref(false)
let archiveController

const archiveLabels = [
  ['matched', '有完整留档'], ['active', '执行中'], ['pending', '仅有占位'],
  ['removed', '有删除或清理记录'], ['writeFailed', '审计记录为写档失败'],
  ['missingFile', '缺会话文件'], ['missingTrace', '文件中无对应回合'],
  ['unreadable', '会话文件读取失败'], ['untraceable', '审计缺追踪编号'],
]

const resultColumns = [
  ['timeouts', '超时'], ['failures', '工具报错'], ['declined', '用户拒绝'], ['blocked', '执行拦截'],
]
const encodingColumn = ['encodingWarnings', '疑似乱码']
const encodingAvailable = computed(() => Array.isArray(report.value?.failureReasons))
const trendMetrics = computed(() => [
  ['calls', '调用'], ...resultColumns, ...(encodingAvailable.value ? [encodingColumn] : []),
])
const sorts = computed(() => [
  ...trendMetrics.value, ['totalMs', '累计耗时'], ['avgMs', '平均耗时'], ['maxMs', '最长耗时'],
])
const rows = computed(() => (report.value?.rows ?? [])
  .filter(row => category.value === '全部' || row.category === category.value)
  .sort((a, b) => {
    const value = row => sort.value.endsWith('Ms') && !row.timed ? -1 : (row[sort.value] ?? 0)
    return value(b) - value(a) || b.calls - a.calls || a.name.localeCompare(b.name)
  }))
const metrics = computed(() => [...trendMetrics.value, ['timed', '有耗时记录']]
  .map(([key, label]) => [label, rows.value.reduce((sum, row) => sum + (row[key] ?? 0), 0)]))

const categories = computed(() => [...new Set((report.value?.rows ?? []).map(row => row.category))].sort())
const groups = computed(() => categories.value.map(name => {
  const items = rows.value.filter(row => row.category === name)
  return { name, items, calls: items.reduce((sum, row) => sum + row.calls, 0) }
}).filter(group => group.items.length).sort((a, b) => b.calls - a.calls))
const totalCalls = computed(() => (report.value?.rows ?? []).reduce((total, row) => total + row.calls, 0))
const shares = computed(() => {
  let start = 0
  return categories.value.map(name => ({
    name, calls: report.value.rows.reduce((sum, row) => sum + (row.category === name ? row.calls : 0), 0),
  })).sort((a, b) => b.calls - a.calls).map((item, index) => {
    const share = 100 * item.calls / totalCalls.value
    const segment = { ...item, share, start, end: start + share, color: colors[index % colors.length] }
    start = segment.end
    return segment
  })
})
const ring = computed(() => shares.value.length
  ? `conic-gradient(${shares.value.map(item => `${item.color} ${item.start}% ${item.end}%`).join(', ')})`
  : 'none')

const trend = computed(() => {
  if (!report.value) return []
  const totals = new Map()
  for (const item of report.value.daily ?? []) {
    if (category.value !== '全部' && item.category !== category.value) continue
    totals.set(item.date, (totals.get(item.date) ?? 0) + (item[metric.value] ?? 0))
  }
  return Array.from({ length: report.value.days }, (_, index) => {
    const date = new Date(Date.parse(report.value.from) + index * 86400000).toISOString().slice(0, 10)
    return { date, count: totals.get(date) ?? 0 }
  })
})
const peak = computed(() => Math.max(1, ...trend.value.map(day => day.count)))
const hasTiming = computed(() => rows.value.some(row => row.timed > 0))
const failureReasons = computed(() => {
  const totals = new Map()
  for (const entry of report.value?.failureReasons ?? []) {
    if (category.value === '全部' || entry.category === category.value) {
      totals.set(entry.reason, (totals.get(entry.reason) ?? 0) + entry.count)
    }
  }
  return [...totals].sort(([labelA, countA], [labelB, countB]) =>
    countB - countA || labelA.localeCompare(labelB, 'zh-CN'))
})

function selectRange() {
  if (days.value === 'custom') {
    start.value ||= report.value?.from ?? ''
    end.value ||= report.value?.to ?? ''
  } else {
    load()
  }
}

async function load() {
  controller?.abort()
  archiveController?.abort()
  archive.value = null
  archiveError.value = ''
  const request = new AbortController()
  controller = request
  loading.value = true
  error.value = ''
  try {
    if (days.value === 'custom' && (!start.value || !end.value || start.value > end.value)) {
      throw new Error('请选择有效的起止日期')
    }
    const params = new URLSearchParams(days.value === 'custom' ? { start: start.value, end: end.value } : { days: days.value })
    const response = await fetch(`/api/tool-statistics?${params}`, { signal: request.signal })
    const data = await response.json()
    if (!response.ok) throw new Error(typeof data.detail === 'string' ? data.detail : `工具统计读取失败（${response.status}）`)
    if (controller === request) report.value = data
  } catch (cause) {
    if (!request.signal.aborted) error.value = cause.message
  } finally {
    if (controller === request) loading.value = false
  }
}

async function loadArchive() {
  if (!report.value || archiveLoading.value) return
  const request = new AbortController()
  archiveController = request
  archiveLoading.value = true
  archiveError.value = ''
  try {
    const params = new URLSearchParams({ start: report.value.from, end: report.value.to })
    const response = await fetch(`/api/agent/archive-coverage?${params}`, { signal: request.signal })
    const data = await response.json()
    if (!response.ok) throw new Error(typeof data.detail === 'string' ? data.detail : '留档对账失败')
    if (!request.signal.aborted) archive.value = data
  } catch (cause) {
    if (!request.signal.aborted) archiveError.value = cause.message
  } finally {
    if (archiveController === request) archiveLoading.value = false
  }
}

const number = new Intl.NumberFormat('zh-CN', { maximumFractionDigits: 2 })
function duration(ms) {
  if (ms == null) return '—'
  if (ms < 1000) return `${ms} ms`
  if (ms < 60000) return `${number.format(ms / 1000)} 秒`
  return `${number.format(ms / 60000)} 分钟`
}

onMounted(load)
onUnmounted(() => {
  controller?.abort()
  archiveController?.abort()
})
</script>

<template>
  <section class="tool-report" aria-label="工具执行报表">
    <div class="filters">
      <label>时间 <select v-model="days" aria-label="时间" @change="selectRange">
        <option :value="1">今天</option><option :value="7">近 7 天</option>
        <option :value="30">近 30 天</option><option :value="90">近 90 天</option>
        <option value="custom">自选日期</option>
      </select></label>
      <template v-if="days === 'custom'">
        <label>开始 <input v-model="start" type="date" :max="end || undefined"></label>
        <label>结束 <input v-model="end" type="date" :min="start || undefined"></label>
      </template>
      <label>工具类型 <select v-model="category">
        <option v-for="item in new Set(['全部', ...categories, category])" :key="item">{{ item }}</option>
      </select></label>
      <label>排名依据 <select v-model="sort">
        <option v-for="[key, label] in sorts" :key="key" :value="key">{{ label }}</option>
      </select></label>
      <button type="button" :disabled="loading" @click="load">{{ days === 'custom' ? '应用日期' : '刷新' }}</button>
    </div>
    <p v-if="error" role="alert">{{ error }}</p>
    <p v-else-if="loading" role="status">正在统计工具执行记录…</p>
    <template v-else-if="report">
      <dl class="metrics">
        <div v-for="[label, total] in metrics" :key="label"><dt>{{ label }}</dt><dd>{{ number.format(total) }}</dd></div>
      </dl>
      <p class="note">{{ report.from }} 至 {{ report.to }}（北京时间）。结果按留档中的工具返回识别。缺少耗时的记录显示「—」。</p>
      <div class="charts">
        <section class="chart">
          <header><h2>每日趋势</h2><label>指标 <select v-model="metric">
            <option v-for="[key, label] in trendMetrics" :key="key" :value="key">{{ label }}</option>
          </select></label></header>
          <div class="trend">
            <div v-for="(day, index) in trend" :key="day.date" class="day" :title="`${day.date} · ${day.count} 次`">
              <div class="bar" :style="{ height: `${100 * day.count / peak}%` }">
                <b v-if="trend.length <= 14">{{ number.format(day.count) }}</b>
              </div>
              <span v-if="index % Math.ceil(trend.length / 7) === 0">{{ day.date.slice(5) }}</span>
            </div>
          </div>
        </section>
        <section class="chart">
          <h2>工具调用占比</h2>
          <div v-if="shares.length" class="distribution">
            <div class="ring">
              <div class="ring-fill" :style="{ background: ring }" aria-hidden="true"></div>
              <div class="ring-label"><strong>{{ number.format(totalCalls) }}</strong><span>总调用</span></div>
            </div>
            <div class="legend" role="group" aria-label="工具类型图例">
              <button v-for="item in shares" :key="item.name" type="button" class="category"
                :aria-pressed="category === item.name" @click="category = category === item.name ? '全部' : item.name">
                <i :style="{ background: item.color }"></i>
                <span>{{ item.name }}</span><span>{{ number.format(item.calls) }}</span>
                <strong>{{ item.share.toFixed(1) }}%</strong>
              </button>
            </div>
          </div>
          <p v-if="shares.length > 8" class="legend-note">共 {{ shares.length }} 类，滚动图例可查看更多</p>
          <p v-if="!shares.length">暂无调用记录</p>
        </section>
      </div>
      <section v-if="failureReasons.length" aria-labelledby="failure-reasons-title">
        <h2 id="failure-reasons-title" class="detail-title">工具报错原因</h2>
        <p class="note">根据工具返回匹配原因。疑似乱码单独计数，可能出现在成功或失败的输出中。</p>
        <div class="table-wrap">
          <table>
            <thead><tr><th scope="col">报错原因</th><th scope="col">次数</th></tr></thead>
            <tbody>
              <tr v-for="[label, count] in failureReasons" :key="label">
                <th scope="row">{{ label }}</th><td>{{ number.format(count) }}</td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>
      <h2 class="detail-title">各类型工具明细</h2>
      <p v-if="rows.length && !hasTiming" class="note">所选记录暂无耗时样本。耗时列会在有记录时显示。</p>
      <div v-if="rows.length" class="table-wrap">
        <table>
          <thead><tr><th scope="col">工具</th><th scope="col">调用</th><th scope="col">成功</th>
            <th v-for="[key, label] in resultColumns" :key="key" scope="col">{{ label }}</th>
            <th scope="col">结果未知</th><th v-if="encodingAvailable" scope="col">{{ encodingColumn[1] }}</th>
            <template v-if="hasTiming"><th scope="col">耗时样本</th><th scope="col">累计耗时</th>
              <th scope="col">平均耗时</th><th scope="col">最长耗时</th></template></tr></thead>
          <tbody v-for="group in groups" :key="group.name">
            <tr class="group"><th scope="rowgroup" :colspan="4 + resultColumns.length + (encodingAvailable ? 1 : 0) + (hasTiming ? 4 : 0)">{{ group.name }} · {{ number.format(group.calls) }} 次</th></tr>
            <tr v-for="row in group.items" :key="row.name">
              <th scope="row">{{ row.name }}</th>
              <td>{{ row.calls }}</td><td>{{ row.successes }}</td>
              <td v-for="[key] in resultColumns" :key="key">{{ row[key] ?? 0 }}</td>
              <td>{{ row.unknown }}</td><td v-if="encodingAvailable">{{ row.encodingWarnings }}</td>
              <template v-if="hasTiming"><td>{{ row.timed }}</td><td>{{ duration(row.timed ? row.totalMs : null) }}</td>
                <td>{{ duration(row.avgMs) }}</td><td>{{ duration(row.maxMs) }}</td></template>
            </tr>
          </tbody>
        </table>
      </div>
      <p v-else>所选时间和工具类型没有执行记录。</p>
      <section v-if="report.canCheckArchives" aria-labelledby="archive-coverage-title">
        <h2 id="archive-coverage-title" class="detail-title">会话留档对账</h2>
        <p class="note">按当前日期范围核对全部会话，使用会话编号和追踪编号匹配执行审计与留档。</p>
        <button type="button" :disabled="archiveLoading" @click="loadArchive">
          {{ archiveLoading ? '正在对账…' : archive ? '重新对账' : '检查留档' }}
        </button>
        <p v-if="archiveError" role="alert">{{ archiveError }}</p>
        <template v-if="archive">
          <p v-if="!archive.auditAvailable" role="status">未找到执行审计文件。</p>
          <dl class="metrics">
            <div><dt>审计执行</dt><dd>{{ number.format(archive.audited) }}</dd></div>
            <div v-for="[key, label] in archiveLabels" :key="key">
              <dt>{{ label }}</dt><dd>{{ number.format(archive.totals[key]) }}</dd>
            </div>
            <div><dt>占位缺审计</dt><dd>{{ number.format(archive.orphanPending) }}</dd></div>
          </dl>
        </template>
      </section>
    </template>
  </section>
</template>

<style scoped>
.filters { display: flex; align-items: center; flex-wrap: wrap; gap: 14px; }
.filters label { display: flex; align-items: center; gap: 6px; min-width: 0; white-space: nowrap; }
.filters select { min-width: 0; }
button, select, input { padding: 5px 8px; }
.metrics { display: grid; grid-template-columns: repeat(auto-fit, minmax(115px, 1fr)); gap: 10px; margin: 20px 0; }
.metrics div { padding: 12px; border: 1px solid var(--line, #58616a); border-radius: 8px; }
dd { margin: 4px 0 0; font-size: 1.35rem; font-weight: 700; }
.note { font-size: .85rem; opacity: .8; }
.table-wrap { overflow: auto; }
table { width: 100%; border-collapse: collapse; font-variant-numeric: tabular-nums; }
th, td { padding: 9px 8px; border-bottom: 1px solid var(--line, #58616a); text-align: right; white-space: nowrap; }
th:first-child { text-align: left; }
.charts { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 300px), 1fr)); gap: 12px; margin: 16px 0; }
.chart { padding: 14px; min-width: 0; border: 1px solid var(--line, #58616a); border-radius: 8px; }
.chart header { display: flex; justify-content: space-between; align-items: center; gap: 8px; }
.chart h2 { margin: 0 0 10px; font-size: 1rem; }
.trend { display: flex; gap: 4px; height: 196px; margin: 30px 0 22px; border-bottom: 1px solid var(--line, #58616a); }
.day { flex: 1; min-width: 0; position: relative; display: flex; align-items: end; }
.day span { position: absolute; top: 100%; left: 0; padding-top: 3px; font-size: 10px; white-space: nowrap; }
.bar, .track i { background: #3d9fbe; border-radius: 3px 3px 0 0; }
.bar { width: 100%; position: relative; }
.bar b { position: absolute; bottom: 100%; left: 50%; transform: translateX(-50%); font-size: .75rem; white-space: nowrap; }
.distribution { display: grid; grid-template-columns: minmax(120px, 180px) minmax(0, 1fr); align-items: center; gap: 18px; }
.ring { position: relative; aspect-ratio: 1; display: grid; place-items: center; }
.ring-fill { position: absolute; inset: 0; border-radius: 50%; mask: radial-gradient(circle, transparent 54%, #000 55%); }
.ring-label { display: grid; text-align: center; gap: 2px; }
.ring-label strong { font-size: 1.3rem; }
.ring-label span { font-size: .8rem; opacity: .8; }
.legend { max-height: 250px; overflow: auto; }
.legend-note { margin: 8px 0 0; font-size: .75rem; opacity: .8; }
.category { display: grid; grid-template-columns: 9px minmax(0, 1fr) auto 52px; gap: 8px; align-items: center; width: 100%; border: 0; background: transparent; color: inherit; text-align: left; }
.category:hover, .category[aria-pressed="true"] { background: #3d9fbe24; }
.category i { width: 9px; height: 9px; border-radius: 50%; }
.category span { overflow-wrap: anywhere; }
.category strong { text-align: right; }
.detail-title { font-size: 1.05rem; }
@media (max-width: 680px) {
  .distribution { grid-template-columns: 1fr; }
  .ring { width: 145px; justify-self: center; }
}
.group th { background: #3d9fbe16; }
</style>
