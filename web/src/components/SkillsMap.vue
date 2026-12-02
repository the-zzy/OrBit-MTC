<script setup>
import { computed, onMounted, onUnmounted } from 'vue'

const props = defineProps({
  skills: { type: Array, default: () => [] },
  picked: { type: String, default: '' },
  error: { type: String, default: '' },
})
const emit = defineEmits(['open', 'pick'])

const LANES = [
  { key: 1, label: '入口', step: '1', hint: '用户敲 /dev 或 /ops 进这里，只做调度' },
  { key: 2, label: '先读', step: '2', hint: '定库和安全判定，两边都要先读' },
  { key: 3, label: '接着做', step: '3', hint: '具体干活的技能' },
]
const GROUP_LABEL = {
  dev: 'dev 下的',
  ops: 'ops 下的',
  shared: '通用的',
}

const model = computed(() => {
  const skills = props.skills || []
  const byId = new Map(skills.map((skill) => [skill.id, skill]))
  const lanes = LANES.map((lane) => ({ ...lane, groups: [] }))
  const incoming = new Map(skills.map((skill) => [skill.id, []]))

  for (const skill of skills) {
    const lane = lanes.find((item) => item.key === (skill.layer ?? 3)) || lanes[2]
    let group = lane.groups.find((item) => item.key === skill.group)
    if (!group) {
      group = { key: skill.group, label: GROUP_LABEL[skill.group] || '', skills: [] }
      lane.groups.push(group)
    }
    group.skills.push(skill)
  }

  for (const skill of skills) {
    for (const to of skill.reads || []) {
      if (!byId.has(to)) continue
      incoming.get(to).push(skill.id)
    }
  }

  return { byId, lanes, incoming }
})

const detail = computed(() => {
  const id = props.picked
  if (!id) return null
  const skill = model.value.byId.get(id)
  if (!skill) return null
  const reads = (skill.reads || []).filter((to) => model.value.byId.has(to))
  return { skill, reads, readBy: model.value.incoming.get(id) || [] }
})

function stationClass(id) {
  return { on: props.picked === id }
}

function onStation(skill, event) {
  event.stopPropagation()
  if (event.detail === 0 && props.picked === skill.id) {
    emit('open', skill)
    return
  }
  emit('pick', skill.id)
}

function onKey(event) {
  if (event.key === 'Escape' && props.picked) emit('pick', '')
}

onMounted(() => window.addEventListener('keydown', onKey))
onUnmounted(() => window.removeEventListener('keydown', onKey))
</script>

<template>
  <section class="skill-map">
    <p v-if="error" class="banner">{{ error }}</p>
    <p v-else-if="!skills.length" class="banner">还没有技能。</p>

    <div v-else class="layers">
      <section v-for="lane in model.lanes" :key="lane.key" class="layer">
        <header class="layer-head">
          <span class="step">{{ lane.step }}</span>
          <div class="head-text">
            <h2>{{ lane.label }}</h2>
            <p class="hint">{{ lane.hint }}</p>
          </div>
        </header>

        <div v-for="group in lane.groups" :key="group.key" class="group">
          <p v-if="group.label" class="group-label">{{ group.label }}</p>
          <div class="cards">
            <button
              v-for="skill in group.skills"
              :key="skill.id"
              type="button"
              class="station"
              :class="stationClass(skill.id)"
              :aria-pressed="props.picked === skill.id"
              @click="onStation(skill, $event)"
              @dblclick.stop="emit('open', skill)"
            >
              <span class="sid">{{ skill.title || skill.name }}</span>
              <span class="tid">{{ skill.id }}</span>
            </button>
          </div>
        </div>
      </section>
    </div>

    <footer class="band">
      <template v-if="detail">
        <div class="band-top">
          <div>
            <h2 class="picked-name">{{ detail.skill.title || detail.skill.name }}</h2>
            <p class="tid-line">{{ detail.skill.id }}</p>
            <p v-if="detail.skill.description" class="desc">{{ detail.skill.description }}</p>
          </div>
          <button type="button" class="open" @click="emit('open', detail.skill)">打开</button>
        </div>
        <div class="pair">
          <div>
            <h3>它先读</h3>
            <p v-if="!detail.reads.length" class="none">不引用其他技能</p>
            <p v-else class="names">
              <button
                v-for="id in detail.reads"
                :key="id"
                type="button"
                class="linkish"
                @click="emit('pick', id)"
              >{{ id }}</button>
            </p>
          </div>
          <div>
            <h3>谁先读它</h3>
            <p v-if="!detail.readBy.length" class="none">没有其他技能引用它</p>
            <p v-else class="names">
              <button
                v-for="id in detail.readBy"
                :key="id"
                type="button"
                class="linkish"
                @click="emit('pick', id)"
              >{{ id }}</button>
            </p>
          </div>
        </div>
      </template>

      <template v-else>
        <h2 class="band-title">三层怎么走</h2>
        <p class="lead">
          第一层 <code>dev</code> 和 <code>ops</code> 是入口，只做调度。第二层
          <code>mes-db</code> 定库、<code>sql-query-safety</code> 判安全，两边都要先读。第三层才是具体干活的技能。
          点任意一张卡片看它的关系，再点一次打开全文。
        </p>
      </template>
    </footer>
  </section>
</template>

<style scoped>
.skill-map {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.layers {
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.layer {
  background: var(--s-f4efe4);
  border: 1px solid var(--b-d4c6b4);
  padding: 16px 18px 18px;
}

.layer-head {
  display: flex;
  align-items: center;
  gap: 10px;
  margin: 0 0 14px;
}

.step {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex: none;
  width: 24px;
  height: 24px;
  border-radius: 50%;
  background: var(--s-3d342b);
  color: var(--t-f4efe4);
  font-size: 12px;
  font-weight: 650;
}

.head-text {
  display: flex;
  align-items: baseline;
  gap: 12px;
  flex-wrap: wrap;
}

.layer-head h2 {
  margin: 0;
  color: var(--t-3d342b);
  font-size: 15px;
  font-weight: 650;
}

.hint {
  margin: 0;
  font-size: 12px;
  line-height: 1.4;
  color: var(--t-6f6256);
}

.group + .group { margin-top: 14px; }

.group-label {
  margin: 0 0 8px;
  font-size: 12px;
  font-weight: 650;
  color: var(--t-8a7b6a);
  letter-spacing: 0.02em;
}

.cards {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(230px, 1fr));
  gap: 10px 14px;
}

button.station {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 2px;
  width: 100%;
  margin: 0;
  padding: 9px 12px;
  border: 1px solid var(--b-e4d9c8);
  border-radius: 4px;
  background: var(--s-fbf7ee);
  color: var(--t-3d342b);
  text-align: left;
  white-space: normal;
}

button.station:hover {
  border-color: var(--b-a9b8a5);
  background: var(--s-efe6d6);
}

button.station.on {
  border-color: var(--s-3d342b);
  background: var(--s-3d342b);
  color: var(--t-f4efe4);
}

.sid {
  font-size: 14px;
  font-weight: 650;
  line-height: 1.3;
}

.tid {
  font-family: "Cascadia Mono", Consolas, monospace;
  font-size: 11px;
  color: var(--t-8a7b6a);
  letter-spacing: -0.02em;
}

button.station.on .tid { color: var(--t-d8cfbe); }

.band {
  position: relative;
  border: 1px solid var(--b-d4c6b4);
  background: var(--s-f4efe4);
  padding: 16px 18px 18px;
}

.band-title,
.picked-name {
  margin: 0;
  color: var(--t-3d342b);
  font-size: 18px;
  font-weight: 650;
}

.tid-line {
  margin: 4px 0 0;
  font-family: "Cascadia Mono", Consolas, monospace;
  font-size: 12px;
  color: var(--t-6f6256);
}

.lead,
.desc {
  margin: 8px 0 0;
  max-width: 78ch;
  font-size: 14px;
  line-height: 1.55;
  color: var(--t-3d342b);
}

.lead code {
  font-family: "Cascadia Mono", Consolas, monospace;
  font-size: 13px;
  background: var(--s-e9e0cf);
  padding: 1px 5px;
  border-radius: 3px;
}

.band-top {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 20px;
}

.pair {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 14px 32px;
  margin-top: 14px;
}

.band h3 {
  margin: 0 0 6px;
  font-size: 13px;
  font-weight: 650;
  color: var(--t-6f6256);
}

.none {
  margin: 0;
  color: var(--t-6f6256);
  font-size: 13px;
}

.names {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 12px;
  margin: 0;
}

button.linkish {
  display: inline-flex;
  width: auto;
  padding: 0 0 1px;
  border: 0;
  border-bottom: 1px solid var(--b-8a7b6a);
  border-radius: 0;
  background: transparent;
  color: var(--t-3d342b);
  font-family: "Cascadia Mono", Consolas, monospace;
  font-size: 13px;
  white-space: nowrap;
}

button.open {
  display: inline-flex;
  width: auto;
  flex: none;
  padding: 7px 14px;
  border: 0;
  border-radius: 2px;
  background: var(--s-3d342b);
  color: var(--t-f4efe4);
}

button.open:hover { background: var(--s-2c261f); }

@media (max-width: 860px) {
  .cards { grid-template-columns: 1fr; }
  .pair { grid-template-columns: 1fr; }
}
</style>
