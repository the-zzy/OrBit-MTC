<script setup>
import { computed, ref, watch } from 'vue'

const props = defineProps({
  plan: { type: Object, default: null },
  busy: { type: Boolean, default: false },
  error: { type: String, default: '' },
})

const emit = defineEmits(['save', 'submit', 'reopen', 'complete', 'remove', 'create'])

const MCP_NAMES = [
  'jiban-mes-prod',
  'jiban-mes-test',
  'zongzhuang-mes-prod',
  'zongzhuang-mes-test',
  'tongxin-mes-prod',
  'guangyuan-mes-prod',
  'guangyuan-wms-prod',
  'shuma-mes-prod',
]
const CATEGORIES = ['dev', 'flow', 'plugin', 'ops']
const STATUS_LABELS = {
  collecting: '收集中',
  review: '待优化',
  archived: '已归档',
}

const draft = ref({ title: '', summary: '', target: { mcp: '', category: 'dev', feature: '' }, steps: [] })

function sync(next) {
  if (!next) {
    draft.value = { title: '', summary: '', target: { mcp: '', category: 'dev', feature: '' }, steps: [] }
    return
  }
  draft.value = {
    title: next.title || '',
    summary: next.summary || '',
    target: {
      mcp: next.target?.mcp || '',
      category: next.target?.category || 'dev',
      feature: next.target?.feature || '',
    },
    steps: (next.steps || []).map((step) => ({
      id: step.id || '',
      title: step.title || '',
      detail: step.detail || '',
      done: !!step.done,
    })),
  }
}

watch(() => props.plan, sync, { immediate: true, deep: false })

const status = computed(() => props.plan?.status || '')
const statusLabel = computed(() => STATUS_LABELS[status.value] || '收集中')
const locked = computed(() => status.value === 'archived')
const lastNote = computed(() => {
  const history = props.plan?.history || []
  return history.length ? history[history.length - 1].note || '' : ''
})

function addStep() {
  draft.value.steps.push({ id: '', title: '', detail: '', done: false })
}

function removeStep(index) {
  draft.value.steps.splice(index, 1)
}
</script>

<template>
  <article class="plan-card" :class="{ empty: !plan }">
    <header class="head">
      <span class="role">计划</span>
      <strong>这张任务卡</strong>
      <span v-if="plan" class="badge" :class="status">{{ statusLabel }}</span>
      <span class="spacer" />
      <button v-if="!plan" type="button" class="ghost" :disabled="busy" @click="emit('create')">先开一张空计划</button>
    </header>

    <p v-if="plan && lastNote" class="note">{{ lastNote }}</p>

    <div v-if="!plan" class="blank">
      切到「计划」模式发一条需求，Agent 查完事实，计划会落在这张卡上，你直接改。
    </div>

    <div v-else class="body">
      <label class="field">
        <span>标题</span>
        <input v-model="draft.title" type="text" :disabled="locked" placeholder="这次要做什么" />
      </label>

      <label class="field">
        <span>说明</span>
        <textarea v-model="draft.summary" rows="3" :disabled="locked" placeholder="动到哪几套库和表、怎么验收"></textarea>
      </label>

      <div class="target">
        <label class="field">
          <span>库</span>
          <select v-model="draft.target.mcp" :disabled="locked">
            <option value="">选一个</option>
            <option v-for="name in MCP_NAMES" :key="name" :value="name">{{ name }}</option>
          </select>
        </label>
        <label class="field">
          <span>类别</span>
          <select v-model="draft.target.category" :disabled="locked">
            <option v-for="name in CATEGORIES" :key="name" :value="name">{{ name }}</option>
          </select>
        </label>
        <label class="field grow">
          <span>功能名</span>
          <input
            v-model="draft.target.feature"
            type="text"
            :disabled="locked"
            placeholder="小写英文加连字符"
          />
        </label>
      </div>

      <div class="steps-head">
        <span>步骤</span>
        <button type="button" class="link" :disabled="locked" @click="addStep">+ 加一步</button>
      </div>

      <ol class="steps">
        <li v-for="(step, index) in draft.steps" :key="index">
          <input v-model="step.done" type="checkbox" :disabled="locked" aria-label="完成" />
          <div class="step-body">
            <input v-model="step.title" type="text" :disabled="locked" placeholder="步骤标题" />
            <textarea v-model="step.detail" rows="2" :disabled="locked" placeholder="这一步查什么、改哪里、产出什么"></textarea>
          </div>
          <button type="button" class="drop" :disabled="locked" aria-label="删掉这一步" title="删掉这一步" @click="removeStep(index)">×</button>
        </li>
        <li v-if="!draft.steps.length" class="empty-step">还没有步骤。Agent 收集完会填上。</li>
      </ol>

      <div class="acts">
        <button type="button" class="primary" :disabled="busy || locked" @click="emit('save', draft)">保存</button>
        <button v-if="status === 'collecting'" type="button" :disabled="busy" @click="emit('submit', draft)">提交给我看</button>
        <button v-if="status === 'review'" type="button" :disabled="busy" @click="emit('reopen')">继续收集</button>
        <button v-if="status !== 'archived'" type="button" class="done" :disabled="busy" @click="emit('complete', draft)">定稿并归档</button>
        <button type="button" class="ghost" :disabled="busy" @click="emit('remove')">删掉</button>
      </div>

      <p v-if="error" class="error">{{ error }}</p>
      <p v-if="plan.archivePath" class="archived">已归档到 {{ plan.archivePath }}</p>
    </div>
  </article>
</template>

<style scoped>
.plan-card {
  margin: 4px 0 14px;
  padding: 12px 14px;
  border: 1px solid #d4c6b4;
  border-radius: 4px 12px 12px 12px;
  background: #f0ece3;
  overflow-wrap: anywhere;
}

.head {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 8px;
}

.head strong { font-size: 13.5px; font-weight: 650; }
.spacer { flex: 1; }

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

.badge {
  padding: 3px 9px;
  border-radius: 999px;
  background: #e5eadf;
  color: #3f6a48;
  font-size: 11px;
}

.badge.collecting { background: #efe8db; color: #6f6256; }
.badge.review { background: #e2ecdf; color: #3f6a48; }
.badge.archived { background: #dfe4ea; color: #46566b; }

.note { margin: 0 0 10px; color: #8a7d6f; font-size: 11.5px; line-height: 1.5; }
.blank { color: #6f6256; font-size: 12.5px; line-height: 1.6; }

.body { display: flex; flex-direction: column; gap: 10px; }

.field { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
.field > span { color: #6f6256; font-size: 11.5px; }
.field.grow { grid-column: 1 / -1; }

.field input, .field textarea, .field select, .step-body input, .step-body textarea {
  width: 100%;
  box-sizing: border-box;
  padding: 6px 8px;
  border: 1px solid #d4c6b4;
  border-radius: 3px;
  outline: none;
  background: #fdfaf3;
  color: #3d342b;
  font: inherit;
  font-size: 12.5px;
  line-height: 1.55;
  resize: vertical;
}

.field input:focus, .field textarea:focus, .field select:focus,
.step-body input:focus, .step-body textarea:focus { border-color: #a9b8a5; }

.field input:disabled, .field textarea:disabled, .field select:disabled,
.step-body input:disabled, .step-body textarea:disabled { background: #f0ece3; color: #8a7d6f; }

.target { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }

.steps-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  color: #6f6256;
  font-size: 11.5px;
}

.link {
  padding: 0;
  border: 0;
  background: none;
  color: #496552;
  font-size: 11.5px;
  cursor: pointer;
}

.link:disabled { color: #b3a795; cursor: default; }

.steps { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 8px; }

.steps li { display: flex; align-items: flex-start; gap: 6px; }
.steps input[type='checkbox'] { margin-top: 4px; flex: none; accent-color: #496552; }
.step-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 4px; }

.drop {
  width: 22px;
  height: 22px;
  flex: none;
  border: 0;
  border-radius: 3px;
  background: none;
  color: #8a7d6f;
  font-size: 15px;
  line-height: 1;
  cursor: pointer;
}

.drop:hover:not(:disabled) { background: #d8cdbb; color: #7a352d; }
.drop:disabled { color: #cfc8ba; cursor: default; }

.empty-step { color: #8a7d6f; font-size: 12px; }

.acts { display: flex; flex-wrap: wrap; gap: 6px; padding-top: 8px; border-top: 1px solid #e2d9c9; }

.acts button, .head .ghost {
  padding: 6px 11px;
  border: 1px solid #d4c6b4;
  border-radius: 3px;
  background: #fdfaf3;
  color: #3d342b;
  font-size: 12px;
  cursor: pointer;
}

.acts button:hover:not(:disabled), .head .ghost:hover:not(:disabled) { border-color: #a9b8a5; background: #f1ece1; }
.acts button:disabled { opacity: 0.55; cursor: default; }
.acts .primary { background: #496552; border-color: #3f5748; color: #fff; }
.acts .done { background: #3f5748; border-color: #33453a; color: #fff; }
.acts .ghost { background: none; color: #8a3b32; }

.archived { margin: 0; color: #46566b; font-size: 11.5px; }
.error { margin: 0; color: #8a3b32; font-size: 11.5px; line-height: 1.5; }
</style>
