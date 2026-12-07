<script setup>
import { onMounted, onUnmounted, ref } from 'vue'

defineProps({ admin: Boolean })
const task = ref(null)
const error = ref('')
const pending = ref(false)
const showReport = ref(false)
let timer

async function request(action = '') {
  if (pending.value) return
  pending.value = true
  try {
    const response = await fetch('/api/scheduled-tasks/daily' + (action ? '/' + action : ''), {
      method: action ? 'POST' : 'GET',
    })
    const data = await response.json()
    if (!response.ok) throw new Error(typeof data.detail === 'string' ? data.detail : '请求失败')
    task.value = data
    error.value = ''
  } catch (cause) {
    error.value = cause.message
  } finally {
    pending.value = false
  }
}

function formatTime(value) {
  return value ? new Intl.DateTimeFormat('zh-CN', {
    timeZone: 'Asia/Shanghai', dateStyle: 'short', timeStyle: 'short',
  }).format(new Date(value)) : '—'
}

onMounted(() => {
  request()
  timer = setInterval(() => request(), 5000)
})
onUnmounted(() => clearInterval(timer))
</script>

<template>
  <p v-if="error" role="alert">{{ error }}</p>
  <p v-else-if="!task" role="status">正在读取定时任务…</p>
  <section v-if="task" class="schedule-card" aria-label="每日任务归档与运行评价">
    <header>
      <h2>每日任务归档与运行评价</h2>
      <span>{{ task.enabled ? '已启用' : '已暂停' }}</span>
    </header>
    <dl>
      <div><dt>执行服务</dt><dd>OrBitMES 工作台</dd></div>
      <div><dt>计划</dt><dd>每天 18:00（北京时间）</dd></div>
      <div><dt>上次运行</dt><dd>{{ formatTime(task.lastRun) }} · {{ task.status }}</dd></div>
      <div v-if="task.enabled"><dt>下次运行</dt><dd>{{ formatTime(task.nextRun) }}</dd></div>
    </dl>
    <div v-if="admin" class="actions">
      <button type="button" :disabled="pending || task.running" @click="request('run')">立即运行</button>
      <button type="button" :disabled="pending" @click="request(task.enabled ? 'pause' : 'enable')">
        {{ task.enabled ? '暂停' : '启用' }}
      </button>
      <button v-if="task.report" type="button" :aria-expanded="showReport" @click="showReport = !showReport">
        {{ showReport ? '收起日报' : '查看日报' }}
      </button>
    </div>
    <pre v-if="showReport && task.report">{{ task.report }}</pre>
  </section>
</template>

<style scoped>
.schedule-card { max-width: 920px; padding: 24px; border: 1px solid var(--line, #a09d8c); border-radius: 12px; }
header, .actions { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
header { justify-content: space-between; }
h2 { margin: 0; font-size: 1.15rem; }
dl { display: grid; grid-template-columns: repeat(auto-fit, minmax(155px, 1fr)); gap: 14px; margin: 24px 0; }
dt { font-size: .85rem; opacity: .75; }
dd { margin: 6px 0 0; }
button { padding: 6px 12px; }
pre { white-space: pre-wrap; overflow-wrap: anywhere; margin: 20px 0 0; font: inherit; }
</style>
