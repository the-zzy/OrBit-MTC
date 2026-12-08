<script setup>
import { onUnmounted, ref } from 'vue'

const props = defineProps({
  conversation: { type: String, default: '' },
})
const open = ref(false)
const entries = ref([])
const error = ref('')
const showAll = ref(false)
let timer
const labels = {
  queued: '待执行', publishing: '正在部署', released: '已部署',
  blocked: '部署阻断', unconfirmed: '执行待核对',
  // 旧版审查流程留下的记录，保留显示。
  reviewing: '正在审查', passed: '审查通过', incomplete: '审查未完成', releasing: '正在部署',
}

async function load() {
  const query = new URLSearchParams()
  if (!showAll.value && props.conversation) query.set('conversation', props.conversation)
  try {
    const response = await fetch(`/api/deployment/submissions?${query}`)
    if (!response.ok) throw new Error('无法读取部署记录')
    entries.value = await response.json()
    error.value = ''
  } catch (failure) {
    error.value = failure.message
  }
}

async function refresh() {
  await load()
  if (open.value) timer = setTimeout(refresh, 3000)
}
function show() {
  if (open.value) return
  open.value = true
  refresh()
}
function close() {
  open.value = false
  clearTimeout(timer)
}
onUnmounted(close)
defineExpose({ show })
</script>

<template>
  <section v-if="open" class="deployment" aria-label="部署记录">
    <header>
      <strong>部署记录</strong>
      <label><input v-model="showAll" type="checkbox" @change="load"> 全部会话</label>
      <button type="button" @click="close">收起</button>
    </header>
    <p v-if="error" role="alert">{{ error }}</p>
    <p v-else-if="!entries.length">暂无提交。可在对话中让 Agent 把 SQL 发布到正式库。</p>
    <details v-for="entry in entries" :key="entry.id">
      <summary>{{ labels[entry.status] || entry.status }} · {{ entry.source }} · {{ entry.intent }}</summary>
      <p>提交编号 <code>{{ entry.id }}</code></p>
      <p v-if="entry.summary">{{ entry.summary }}</p>
      <p v-if="entry.error" role="alert">{{ entry.error }}</p>
      <ol>
        <li v-for="file in entry.files" :key="file.path">
          {{ file.role === 'sql' ? '执行' : '材料' }} · {{ file.path }}
          <br><code>{{ file.sha256 }}</code>
        </li>
      </ol>
    </details>
  </section>
</template>

<style scoped>
.deployment { margin: 0 20px; padding: 10px 0; border-top: 1px solid #809c90; max-height: 260px; overflow: auto; font-size: 13px; }
header { display: flex; align-items: center; gap: 12px; }
header strong { flex: 1; }
button { color: inherit; background: transparent; border: 1px solid #809c90; border-radius: 5px; padding: 3px 9px; cursor: pointer; }
details { margin-top: 8px; overflow-wrap: anywhere; }
summary { cursor: pointer; }
p { white-space: pre-wrap; }
</style>
