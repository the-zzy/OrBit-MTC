<script setup>
import DOMPurify from 'dompurify'
import { marked } from 'marked'
import { computed, nextTick, onMounted, onUnmounted, ref } from 'vue'
import OperationStatus from './OperationStatus.vue'

marked.setOptions({ gfm: true, breaks: false })

const data = ref(null)
const error = ref('')
const picked = ref('')
const loading = ref(false)
const refreshed = ref(false)
const readerClose = ref(null)
let ticketTrigger

const columns = computed(() =>
  (data.value?.statuses || []).map((status) => ({
    status,
    items: (data.value?.tasks || []).filter((task) => task.status === status),
  })),
)

const selected = computed(() => (data.value?.tasks || []).find((task) => task.id === picked.value) || null)

const html = computed(() =>
  selected.value ? DOMPurify.sanitize(marked.parse(selected.value.text || '')) : '',
)

function summary(text) {
  const line =
    (text || '')
      .split('\n')
      .map((item) => item.trim())
      .find((item) => item && !/^[#>|\-\d]/.test(item)) || ''
  return line.length > 68 ? `${line.slice(0, 68)}…` : line
}

async function load() {
  if (loading.value) return
  const refreshing = Boolean(data.value)
  loading.value = true
  refreshed.value = false
  error.value = ''
  try {
    const response = await fetch('/api/tasks')
    if (!response.ok) throw new Error(`接口 ${response.status}`)
    data.value = await response.json()
    if (picked.value && !selected.value) picked.value = ''
    refreshed.value = refreshing
  } catch (err) {
    error.value = err instanceof Error ? err.message : '任务没有读出来'
  } finally {
    loading.value = false
  }
}

function closeTicket() {
  picked.value = ''
  ticketTrigger?.focus()
}

async function openTicket(id, event) {
  if (picked.value === id) {
    closeTicket()
    return
  }
  ticketTrigger = event.currentTarget
  picked.value = id
  await nextTick()
  readerClose.value?.focus()
}

function onKey(event) {
  if (event.key === 'Escape' && picked.value) closeTicket()
}

onMounted(() => {
  load()
  window.addEventListener('keydown', onKey)
})

onUnmounted(() => {
  window.removeEventListener('keydown', onKey)
})
</script>

<template>
  <div class="tasks" :class="{ reading: selected }">
    <header class="head">
      <div>
        <h2>任务</h2>
        <p>
          <template v-if="data">{{ data.tasks.length }} 条需求<template v-for="column in columns" :key="column.status"> · {{ column.status }} {{ column.items.length }}</template></template>
          <template v-else>需求池</template>
        </p>
      </div>
      <button type="button" class="refresh" :disabled="loading" @click="load">刷新</button>
    </header>

    <OperationStatus v-if="error" state="error">任务读取失败 · {{ error }}</OperationStatus>
    <OperationStatus v-else-if="loading" state="busy">{{ data ? '正在刷新任务…' : '正在读取任务…' }}</OperationStatus>
    <OperationStatus v-else-if="refreshed" state="success">任务已刷新</OperationStatus>

    <div v-if="data" class="board" :aria-busy="loading">
      <section v-for="column in columns" :key="column.status" class="col">
        <header>
          <h3>{{ column.status }}</h3>
          <span>{{ column.items.length }}</span>
        </header>
        <article
          v-for="task in column.items"
          :key="task.id"
          class="ticket"
          :class="{ on: picked === task.id }"
        >
          <h4><button type="button" class="ticket-open" :aria-expanded="picked === task.id"
            @click="openTicket(task.id, $event)">{{ task.title }}</button></h4>
          <p class="meta">
            <span v-if="task.type">{{ task.type }}</span>
            <span v-if="task.library">{{ task.library }}</span>
          </p>
          <p v-if="task.note" class="meta"><span>{{ task.note }}</span></p>
          <p v-if="summary(task.text)" class="note">{{ summary(task.text) }}</p>
        </article>
        <p v-if="!column.items.length" class="empty">暂无</p>
      </section>
    </div>

    <div v-if="selected" class="backdrop" @click="closeTicket" />
    <aside v-if="selected" class="reader">
      <div class="reader-bar">
        <button ref="readerClose" type="button" class="back" @click="closeTicket">关闭</button>
        <code>{{ selected.path }}</code>
      </div>
      <article class="sheet" v-html="html" />
    </aside>
  </div>
</template>

<style scoped>
.tasks {
  display: flex;
  flex-direction: column;
  gap: 16px;
  height: 100%;
  min-height: 0;
  padding: 22px 26px 26px;
}

.head {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 16px;
}

.head h2 {
  margin: 0;
  font-size: 20px;
  font-weight: 650;
  color: var(--t-3d342b);
}

.head p {
  margin: 4px 0 0;
  font-size: 13px;
  color: var(--t-6f6256);
}

.refresh {
  width: auto;
  padding: 6px 14px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-f4efe4);
  color: var(--t-3d342b);
  font-size: 13px;
}

.refresh:hover {
  background: var(--s-efe6d6);
}

.banner {
  margin: 0;
  padding: 10px 14px;
  background: var(--s-f4efe4);
  color: var(--t-6f6256);
  font-size: 13px;
}

.board {
  display: grid;
  grid-template-columns: repeat(3, minmax(220px, 1fr));
  gap: 14px;
  align-items: start;
  min-height: 0;
  overflow: auto;
}

.col {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 12px;
  background: var(--s-e4d9c8);
  border: 1px solid var(--b-d4c6b4);
  min-height: 120px;
}

.col > header {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  padding: 0 2px 6px;
  border-bottom: 1px solid var(--b-cfc3b0);
}

.col h3 {
  margin: 0;
  font-size: 13px;
  font-weight: 650;
  letter-spacing: 0.04em;
  color: var(--t-3d342b);
}

.col > header span {
  font-size: 12px;
  color: var(--t-6f6256);
}

.col:first-child h3 { color: var(--t-8a3b32); }
.col:nth-child(2) h3 { color: var(--t-496552); }

.ticket {
  position: relative;
  padding: 10px 12px;
  background: var(--s-fdfaf3);
  border: 1px solid var(--b-d4c6b4);
  border-left: 3px solid var(--b-8a7b6a);
  cursor: pointer;
}

.col:first-child .ticket { border-left-color: var(--b-a9762f); }
.col:nth-child(2) .ticket { border-left-color: var(--b-496552); }
.col:nth-child(3) .ticket { border-left-color: var(--b-a9b8a5); }

.ticket:hover {
  background: var(--s-f4efe4);
}

.ticket.on {
  background: var(--s-e4d9c4);
  outline: 2px solid var(--armor-accent);
  outline-offset: -2px;
}

.ticket-open {
  padding: 0;
  border: 0;
  background: transparent;
  color: inherit;
  font: inherit;
  text-align: start;
  cursor: pointer;
}

.ticket-open::after { content: ""; position: absolute; inset: 0; }
.ticket:has(.ticket-open:focus-visible) { outline: 2px solid var(--armor-accent); outline-offset: 2px; }

.ticket h4 {
  margin: 0;
  font-size: 14px;
  font-weight: 600;
  line-height: 1.4;
  color: var(--t-3d342b);
}

.ticket .meta {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin: 6px 0 0;
  font-size: 11px;
  color: var(--t-6f6256);
}

.ticket .meta span {
  padding: 1px 6px;
  background: var(--s-efe8db);
  border-radius: 2px;
}

.ticket .note {
  margin: 6px 0 0;
  font-size: 12px;
  line-height: 1.5;
  color: var(--t-8a7d6f);
}

.empty {
  margin: 4px 2px;
  font-size: 12px;
  color: var(--t-8a7f71);
}

.backdrop {
  position: fixed;
  inset: 0;
  background: rgba(var(--shadow-rgb), 0.25);
}

.reader {
  position: fixed;
  top: 0;
  right: 0;
  bottom: 0;
  z-index: 2;
  display: flex;
  flex-direction: column;
  width: min(560px, 92vw);
  background: var(--s-fdfaf3);
  border-left: 1px solid var(--b-d4c6b4);
  box-shadow: -8px 0 24px rgba(var(--shadow-rgb), 0.12);
  overflow: auto;
}

.reader-bar {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px 20px;
  border-bottom: 1px solid var(--b-e4d9c8);
  background: var(--s-f4efe4);
  position: sticky;
  top: 0;
}

.reader-bar .back {
  width: auto;
  padding: 4px 12px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 2px;
  background: var(--s-fdfaf3);
  font-size: 13px;
  color: var(--t-3d342b);
}

.reader-bar code {
  font-size: 12px;
  color: var(--t-8a7d6f);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.sheet {
  padding: 18px 24px 40px;
  font-size: 14px;
  line-height: 1.65;
  color: var(--t-3d342b);
}

.sheet :deep(h1) {
  font-size: 18px;
  margin: 0 0 14px;
}

.sheet :deep(h2) {
  font-size: 15px;
  margin: 20px 0 8px;
  padding-bottom: 4px;
  border-bottom: 1px solid var(--b-e4d9c8);
}

.sheet :deep(table) {
  width: 100%;
  border-collapse: collapse;
  font-size: 13px;
}

.sheet :deep(th),
.sheet :deep(td) {
  padding: 6px 8px;
  border: 1px solid var(--b-e4d9c8);
  text-align: left;
  vertical-align: top;
}

.sheet :deep(th) {
  background: var(--s-f4efe4);
  font-weight: 600;
  white-space: nowrap;
}

.sheet :deep(code) {
  font-size: 12px;
  background: var(--s-efe8db);
  padding: 1px 4px;
}

.sheet :deep(blockquote) {
  margin: 12px 0;
  padding: 8px 12px;
  border-left: 3px solid var(--b-a9b8a5);
  background: var(--s-f4efe4);
  color: var(--t-6f6256);
  font-size: 13px;
}

.sheet :deep(pre) {
  padding: 10px 12px;
  background: var(--s-f4efe4);
  border: 1px solid var(--b-e4d9c8);
  overflow: auto;
  font-size: 12px;
}

.sheet :deep(a) {
  color: var(--t-496552);
}
</style>
