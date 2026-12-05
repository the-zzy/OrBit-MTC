<script setup>
import { computed, ref } from 'vue'

const props = defineProps({
  source: { type: String, default: '' },
  preview: Boolean,
})
const open = ref(false)
const target = ref('')
const path = ref('')
const verification = ref('')
const result = ref(null)
const state = ref('locked')
const message = ref('')
const busy = computed(() => ['reviewing', 'releasing'].includes(state.value))
const labels = {
  locked: '上线锁定', reviewing: '正在审查 SQL', passed: '审查通过 · 待上线',
  blocked: '审查阻断', incomplete: '审查未完成', releasing: '正在上线', released: '已上线',
}

function show() {
  open.value = true
  if (!target.value && props.source?.endsWith('-prod')) target.value = props.source
}
defineExpose({ show })

async function request(action, body) {
  const response = await fetch(`/api/deployment/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
  const data = await response.json()
  if (!response.ok) throw new Error(typeof data.detail === 'string' ? data.detail : '请求失败')
  return data
}

function reset() {
  result.value = null
  state.value = 'locked'
  message.value = ''
}

async function review() {
  reset()
  state.value = 'reviewing'
  try {
    result.value = await request('review', {
      source: target.value.trim(), path: path.value.trim(), verification: verification.value.trim(),
    })
    state.value = result.value.status
    message.value = result.value.summary
  } catch (error) {
    state.value = 'incomplete'
    message.value = error.message
  }
}

async function release() {
  if (state.value !== 'passed' || !result.value?.reviewId) return
  if (!window.confirm(`确认上线到 ${result.value.source}？\n${result.value.path}`)) return
  state.value = 'releasing'
  try {
    const data = await request('release', { reviewId: result.value.reviewId })
    state.value = data.status
    message.value = `已提交到 ${data.source}`
  } catch (error) {
    state.value = 'incomplete'
    message.value = error.message
  }
}
</script>

<template>
  <section v-show="preview || open" class="deployment" :data-state="state" aria-label="部署审查">
    <div class="review-line">
      <span class="review-model">GPT‑6.2 Sol</span>
      <span class="track" aria-hidden="true"><i></i><i></i><i></i></span>
      <span class="state" role="status">{{ labels[state] }}</span>
      <svg class="watcher" viewBox="0 0 58 44" width="58" height="44" aria-hidden="true">
        <path d="M50 7v6m-3-3h6M7 14v4m-2-2h4" class="spark" />
        <g class="face" stroke="#30213e" stroke-width="1.1" stroke-linejoin="round">
          <path d="M19 27Q9 37 22 41l7-4 9 4q10-4 4-15Z" fill="#6554a5" />
          <path d="m38 13 2-10 3 5 6-2-3 7q5-1 7-5-1 9-10 11Z" fill="#e6d8ef" />
          <path d="M15 24Q12 7 25 5q2-3 6 0 15 0 16 17l2 11q-6 8-14 5l-14 1q-10-2-8-10Z" fill="#433750" />
          <path d="M18 23q5-11 12-10 11 0 13 11l-2 7q-3 7-12 7-10 0-12-9Z" fill="#ffe3dd" />
          <path d="M16 29q-5-10 4-18 9-8 18-3 9 5 8 19l-5 4-2-11-1 5-5-6 1 7-6-7-2 5-3-6-5 11Z" fill="#50425c" />
          <path d="m18 20 3 1-1 5-2-1m14-12 5 1 1 3-6-1" fill="#c7b9dc" stroke-width=".65" />
          <path d="M21 31h3m12 0h3" stroke="#eb9da8" stroke-linecap="round" />
          <g class="eyes" fill="none" stroke-linecap="round" stroke-width="1.25">
            <path v-if="state === 'passed' || state === 'released'" d="M22 28q2-3 4 0m8 0q2-3 4 0" />
            <path v-else d="M24 27v2m12-2v2" />
          </g>
          <path v-if="state === 'passed' || state === 'released'" d="M27 31h6q-2 5-6 0Z" fill="#ee96a8" />
          <path v-else d="M29 32h2" stroke-linecap="round" />
        </g>
      </svg>
    </div>
    <form v-if="open" class="review-form" @submit.prevent="review" @input="reset">
      <fieldset :disabled="busy">
        <label>正式环境 <input v-model="target" placeholder="jiban-mes-prod" required pattern="[a-z0-9\-]+\-prod"></label>
        <label>SQL 文件 <input v-model="path" placeholder="tasks/…/deploy.sql" required maxlength="500"></label>
        <label class="verification">测试结果与回滚准备 <textarea v-model="verification" rows="2" required maxlength="3000"></textarea></label>
        <div class="actions">
          <button type="submit">提交审查</button>
          <button type="button" :disabled="state !== 'passed'" @click="release">部署上线</button>
          <button type="button" @click="open = false">收起</button>
        </div>
      </fieldset>
      <p v-if="message" class="result" role="status">{{ message }}</p>
    </form>
  </section>
</template>

<style scoped>
.deployment {
  --review-color: #8faaa1;
  margin: 0 20px;
  border-top: 1px solid color-mix(in srgb, var(--review-color) 35%, transparent);
}
.deployment[data-state="reviewing"], .deployment[data-state="releasing"] { --review-color: #d8b675; }
.deployment[data-state="passed"], .deployment[data-state="released"] { --review-color: #61b890; }
.deployment[data-state="blocked"], .deployment[data-state="incomplete"] { --review-color: #d78079; }
.review-line { display: flex; align-items: center; gap: 12px; min-height: 44px; color: var(--review-color); }
.actions button {
  background: color-mix(in srgb, var(--review-color) 13%, transparent);
  border: 1px solid color-mix(in srgb, var(--review-color) 45%, transparent);
  color: inherit;
  padding: 4px 9px;
  border-radius: 6px;
  cursor: pointer;
}
.review-model, .state { font-size: 12px; white-space: nowrap; }
.track { display: flex; flex: 1; align-items: center; justify-content: space-between; min-width: 12px; height: 1px; background: currentColor; opacity: .65; }
.track i { width: 5px; height: 5px; border-radius: 50%; background: currentColor; }
.watcher { flex: none; overflow: visible; }
.eyes { transform-origin: 30px 28px; animation: blink 4s infinite; }
.spark { fill: none; stroke: currentColor; stroke-linecap: round; }
[data-state="reviewing"] .face, [data-state="releasing"] .face { animation: observe 1.4s ease-in-out infinite; }
@keyframes blink { 0%, 92%, 100% { transform: scaleY(1); } 95% { transform: scaleY(.12); } }
@keyframes observe { 50% { transform: translate(-3px, -2px); } }
.review-form { padding: 0 0 10px; }
fieldset { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 2fr); gap: 8px 12px; border: 0; padding: 0; margin: 0; }
label { display: grid; gap: 3px; font-size: 12px; }
input, textarea { min-width: 0; font: inherit; color: inherit; background: transparent; border: 1px solid #7778; border-radius: 5px; padding: 5px 7px; }
.verification, .actions { grid-column: 1 / -1; }
.actions { display: flex; gap: 8px; color: var(--review-color); }
.actions button:disabled { opacity: .45; cursor: default; }
.result { font-size: 12px; white-space: pre-wrap; overflow-wrap: anywhere; margin: 8px 0 0; max-height: 110px; overflow: auto; }
@media (max-width: 600px) { .review-model { display: none; } .review-line { gap: 6px; } }
@media (prefers-reduced-motion: reduce) { .eyes, .face { animation: none !important; } }
</style>
