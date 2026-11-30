<script setup>
import { computed, ref, watch } from 'vue'

const props = defineProps({
  plan: { type: Object, default: null },
  libraries: { type: Array, default: () => [] },
  busy: { type: Boolean, default: false },
  error: { type: String, default: '' },
  readonly: { type: Boolean, default: false },
})

const emit = defineEmits(['save', 'submit', 'reopen', 'complete'])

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

const libraryOptions = computed(() => (
  props.libraries.length ? props.libraries : MCP_NAMES.map((name) => ({ id: name, label: name }))
))

const LEAD_FIELDS = [
  { key: 'title', label: '标题（总结）', placeholder: '一句话总结这件事' },
  { key: 'functions', label: '涉及的功能', long: true, placeholder: '插件命令、界面名或功能名' },
  { key: 'procedures', label: '涉及存储过程', long: true, placeholder: '过程名，没有就写无' },
  { key: 'userWords', label: '用户描述的原话记录', long: true, placeholder: '照录用户怎么说的' },
  { key: 'coreRequest', label: '用户核心诉求', long: true, placeholder: '到底要什么' },
]
const SOLUTION_FIELDS = [
  { key: 'defaultSolution', label: '默认解决方案', long: true, placeholder: '不改代码时，现有功能能怎么做' },
  { key: 'impactScope', label: '默认解决方案影响的范围', long: true, placeholder: '影响到哪些界面、单据或人' },
]

function emptyDraft() {
  return {
    title: '',
    functions: '',
    procedures: '',
    userWords: '',
    coreRequest: '',
    reasonable: '',
    defaultSolution: '',
    impactScope: '',
    accepted: '',
    handoff: false,
    target: { mcp: '', category: 'dev', feature: '' },
  }
}

const draft = ref(emptyDraft())

function sync(next) {
  if (!next) {
    draft.value = emptyDraft()
    return
  }
  draft.value = {
    ...emptyDraft(),
    title: next.title || '',
    functions: next.functions || '',
    procedures: next.procedures || '',
    userWords: next.userWords || '',
    coreRequest: next.coreRequest || '',
    reasonable: next.reasonable || '',
    defaultSolution: next.defaultSolution || '',
    impactScope: next.impactScope || '',
    accepted: next.accepted || '',
    handoff: !!next.handoff,
    target: {
      mcp: next.target?.mcp || '',
      category: next.target?.category || 'dev',
      feature: next.target?.feature || '',
    },
  }
}

watch(() => props.plan, sync, { immediate: true, deep: false })

const status = computed(() => props.plan?.status || '')
const statusLabel = computed(() => {
  if (props.readonly && status.value === 'review') return '已交给管理员'
  return STATUS_LABELS[status.value] || '收集中'
})
const locked = computed(() => props.readonly || status.value === 'archived')
const libraryLabel = computed(() => {
  const id = draft.value.target.mcp
  return libraryOptions.value.find((item) => item.id === id)?.label || ''
})
const lastNote = computed(() => {
  const history = props.plan?.history || []
  return history.length ? history[history.length - 1].note || '' : ''
})

const READ_FIELDS = [
  { key: 'title', label: '标题（总结）' },
  { key: 'functions', label: '涉及的功能' },
  { key: 'procedures', label: '涉及存储过程' },
  { key: 'userWords', label: '用户描述的原话记录' },
  { key: 'coreRequest', label: '用户核心诉求' },
  { key: 'reasonable', label: '诉求是否合理' },
  { key: 'defaultSolution', label: '默认解决方案' },
  { key: 'impactScope', label: '默认解决方案影响的范围' },
  { key: 'accepted', label: '用户是否接受默认解决方案' },
]

const filledReading = computed(() => READ_FIELDS
  .map((item) => ({ label: item.label, value: String(draft.value[item.key] || '').trim() }))
  .filter((item) => item.value && item.value !== '未确认'))

function setHandoff(event) {
  draft.value.handoff = event.target.value === '是'
}
</script>

<template>
  <article class="plan-card" :class="{ empty: !plan }">
    <header class="head">
      <span class="role">计划</span>
      <strong>这张任务卡</strong>
      <span v-if="plan" class="badge" :class="status">{{ statusLabel }}</span>
      <span class="spacer" />
    </header>

    <p v-if="plan && lastNote && !readonly" class="note">{{ lastNote }}</p>

    <div v-if="!plan" class="blank">
      助手写好任务卡后，会出现在这里。
    </div>

    <div v-else class="body">
      <template v-if="readonly">
        <p class="handoff">{{ draft.handoff ? '已交给管理员处理。' : '上面的问题确认完，这张卡才会交给管理员。' }}</p>
        <p v-if="libraryLabel" class="where">库：{{ libraryLabel }}</p>
        <div v-for="item in filledReading" :key="item.label" class="read">
          <span>{{ item.label }}</span>
          <p>{{ item.value }}</p>
        </div>
      </template>

      <template v-else>
      <p v-if="libraryLabel" class="where">库：{{ libraryLabel }}</p>

      <label v-for="item in LEAD_FIELDS" :key="item.key" class="field">
        <span>{{ item.label }}</span>
        <textarea
          v-if="item.long"
          v-model="draft[item.key]"
          rows="3"
          :disabled="locked"
          :placeholder="item.placeholder"
        ></textarea>
        <input v-else v-model="draft[item.key]" type="text" :disabled="locked" :placeholder="item.placeholder" />
      </label>

      <label class="field">
        <span>诉求是否合理</span>
        <select v-model="draft.reasonable" :disabled="locked">
          <option value="">未确认</option>
          <option value="是">是</option>
          <option value="否">否</option>
        </select>
      </label>

      <label v-for="item in SOLUTION_FIELDS" :key="item.key" class="field">
        <span>{{ item.label }}</span>
        <textarea v-model="draft[item.key]" rows="3" :disabled="locked" :placeholder="item.placeholder"></textarea>
      </label>

      <div class="choices">
        <label class="field">
          <span>用户是否接受默认解决方案</span>
          <select v-model="draft.accepted" :disabled="locked">
            <option value="">未确认</option>
            <option value="是">是</option>
            <option value="否">否</option>
          </select>
        </label>
        <label class="field">
          <span>是否转接管理员</span>
          <select :value="draft.handoff ? '是' : '否'" :disabled="locked" @change="setHandoff">
            <option value="否">否</option>
            <option value="是">是</option>
          </select>
        </label>
      </div>

      <div v-if="!readonly" class="target">
        <label class="field">
          <span>归档类别</span>
          <select v-model="draft.target.category" :disabled="locked">
            <option v-for="name in CATEGORIES" :key="name" :value="name">{{ name }}</option>
          </select>
        </label>
        <label class="field grow">
          <span>归档功能名</span>
          <input v-model="draft.target.feature" type="text" :disabled="locked" placeholder="小写英文加连字符，定稿时用" />
        </label>
      </div>

      </template>

      <div v-if="!readonly" class="acts">
        <button type="button" class="primary" :disabled="busy || locked" @click="emit('save', draft)">保存</button>
        <button v-if="status === 'collecting'" type="button" :disabled="busy" @click="emit('submit', draft)">转接管理员</button>
        <button v-if="status === 'review'" type="button" :disabled="busy" @click="emit('reopen')">继续收集</button>
        <button v-if="status !== 'archived'" type="button" class="done" :disabled="busy" @click="emit('complete', draft)">定稿并归档</button>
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
  border: 1px solid var(--b-d4c6b4);
  border-radius: 4px 12px 12px 12px;
  background: var(--s-f0ece3);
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
  background: var(--s-e5eadf);
  color: var(--t-496552);
  font-size: 10px;
  font-weight: 700;
}

.badge {
  padding: 3px 9px;
  border-radius: 999px;
  background: var(--s-e5eadf);
  color: var(--t-3f6a48);
  font-size: 11px;
}

.badge.collecting { background: var(--s-efe8db); color: var(--t-6f6256); }
.badge.review { background: var(--s-e2ecdf); color: var(--t-3f6a48); }
.badge.archived { background: var(--s-dfe4ea); color: var(--t-46566b); }

.note { margin: 0 0 10px; color: var(--t-8a7d6f); font-size: 11.5px; line-height: 1.5; }
.blank { color: var(--t-6f6256); font-size: 12.5px; line-height: 1.6; }

.handoff { margin: 0; color: var(--t-3f6a48); font-size: 12.5px; line-height: 1.5; }
.where { margin: 0; color: var(--t-6f6256); font-size: 12px; }
.read { display: flex; flex-direction: column; gap: 2px; }
.read span { color: var(--t-6f6256); font-size: 11.5px; }
.read p { margin: 0; color: var(--t-3d342b); font-size: 13px; line-height: 1.6; white-space: pre-wrap; }
.choices { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }

.body { display: flex; flex-direction: column; gap: 10px; }

.field { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
.field > span { color: var(--t-6f6256); font-size: 11.5px; }
.field.grow { grid-column: 1 / -1; }

.field input, .field textarea, .field select, .step-body input, .step-body textarea {
  width: 100%;
  box-sizing: border-box;
  padding: 6px 8px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 3px;
  outline: none;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font: inherit;
  font-size: 12.5px;
  line-height: 1.55;
  resize: vertical;
}

.field input:focus, .field textarea:focus, .field select:focus,
.step-body input:focus, .step-body textarea:focus { border-color: var(--b-a9b8a5); }

.field input:disabled, .field textarea:disabled, .field select:disabled,
.step-body input:disabled, .step-body textarea:disabled { background: var(--s-f0ece3); color: var(--t-8a7d6f); }

.target { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }

.steps-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  color: var(--t-6f6256);
  font-size: 11.5px;
}

.link {
  padding: 0;
  border: 0;
  background: none;
  color: var(--t-496552);
  font-size: 11.5px;
  cursor: pointer;
}

.link:disabled { color: var(--t-b3a795); cursor: default; }

.steps { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 8px; }

.steps li { display: flex; align-items: flex-start; gap: 6px; }
.steps input[type='checkbox'] { margin-top: 4px; flex: none; accent-color: var(--t-496552); }
.step-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 4px; }

.drop {
  width: 22px;
  height: 22px;
  flex: none;
  border: 0;
  border-radius: 3px;
  background: none;
  color: var(--t-8a7d6f);
  font-size: 15px;
  line-height: 1;
  cursor: pointer;
}

.drop:hover:not(:disabled) { background: var(--s-d8cdbb); color: var(--t-7a352d); }
.drop:disabled { color: var(--t-cfc8ba); cursor: default; }

.empty-step { color: var(--t-8a7d6f); font-size: 12px; }

.acts { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; padding-top: 8px; border-top: 1px solid var(--b-e2d9c9); }

.acts button, .head .ghost {
  padding: 6px 11px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 3px;
  background: var(--s-fdfaf3);
  color: var(--t-3d342b);
  font-size: 12px;
  cursor: pointer;
}

.acts button:hover:not(:disabled), .head .ghost:hover:not(:disabled) { border-color: var(--b-a9b8a5); background: var(--s-f1ece1); }
.acts button:disabled { opacity: 0.55; cursor: default; }
.acts .primary { background: var(--s-496552); border-color: var(--b-3f5748); color: var(--t-ffffff); }
.acts .done { background: var(--s-3f5748); border-color: var(--b-33453a); color: var(--t-ffffff); }
.acts .ghost { background: none; color: var(--t-8a3b32); }

.archived { margin: 0; color: var(--t-46566b); font-size: 11.5px; }
.error { margin: 0; color: var(--t-8a3b32); font-size: 11.5px; line-height: 1.5; }
</style>
