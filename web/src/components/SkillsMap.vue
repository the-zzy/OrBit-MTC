<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'

const props = defineProps({
  skills: { type: Array, default: () => [] },
  picked: { type: String, default: '' },
  error: { type: String, default: '' },
})
const emit = defineEmits(['open', 'pick'])

const LANES = [
  { key: 1, label: '入口', hint: '用户敲 /dev 或 /ops 进这里' },
  { key: 2, label: '先读', hint: '定库和安全判定，两边都要' },
  { key: 3, label: '接着做', hint: '具体干活的技能' },
]
const GROUP_LABEL = {
  dev: 'dev 下的',
  ops: 'ops 下的',
  shared: '通用的',
}

const hoverId = ref('')
const frame = ref(null)
const cardEls = new Map()
const wires = ref([])
const frameBox = ref({ width: 0, height: 0 })

const model = computed(() => {
  const skills = props.skills || []
  const byId = new Map(skills.map((skill) => [skill.id, skill]))
  const lanes = LANES.map((lane) => ({ ...lane, groups: [] }))
  const laneOf = new Map()
  const edges = []
  const incoming = new Map(skills.map((skill) => [skill.id, []]))
  const outgoing = new Map(skills.map((skill) => [skill.id, []]))

  for (const skill of skills) {
    const lane = lanes.find((item) => item.key === (skill.layer ?? 3)) || lanes[2]
    let group = lane.groups.find((item) => item.key === skill.group)
    if (!group) {
      group = { key: skill.group, label: GROUP_LABEL[skill.group] || '', skills: [] }
      lane.groups.push(group)
    }
    group.skills.push(skill)
    laneOf.set(skill.id, lane.key)
  }

  for (const skill of skills) {
    for (const to of skill.reads || []) {
      if (!byId.has(to)) continue
      const edge = { from: skill.id, to }
      edges.push(edge)
      incoming.get(to).push(skill.id)
      outgoing.get(skill.id).push(to)
    }
  }

  return { byId, lanes, laneOf, edges, incoming, outgoing }
})

const focusId = computed(() => hoverId.value || props.picked)

const neighbors = computed(() => {
  const id = focusId.value
  if (!id) return new Set()
  const set = new Set([id])
  for (const edge of model.value.edges) {
    if (edge.from === id) set.add(edge.to)
    if (edge.to === id) set.add(edge.from)
  }
  return set
})

// 主干：入口指向底座。没有选中任何技能时，图上就只留这几根。
const spine = computed(() => model.value.edges.filter((edge) => {
  const from = model.value.byId.get(edge.from)
  const to = model.value.byId.get(edge.to)
  return from?.layer === 1 && to?.layer === 2
}))

const drawnEdges = computed(() => {
  const focus = focusId.value
  if (!focus) return spine.value
  const set = new Map()
  for (const edge of model.value.edges) {
    if (edge.from === focus || edge.to === focus) set.set(`${edge.from}>${edge.to}`, edge)
  }
  return [...set.values()]
})

// 同一张卡上有多条线时，出入口各错开一点，线不叠在一起。
function ports(edges, key, rects) {
  const grouped = new Map()
  for (const edge of edges) {
    const id = edge[key]
    if (!grouped.has(id)) grouped.set(id, [])
    grouped.get(id).push(edge)
  }
  const slot = new Map()
  for (const [id, list] of grouped) {
    list.sort((a, b) => (rects.get(a[key === 'from' ? 'to' : 'from'])?.top ?? 0) - (rects.get(b[key === 'from' ? 'to' : 'from'])?.top ?? 0))
    list.forEach((edge, index) => {
      const offset = (index - (list.length - 1) / 2) * 11
      slot.set(edge, offset)
    })
  }
  return slot
}

function measure() {
  const box = frame.value?.getBoundingClientRect()
  if (!box) return
  frameBox.value = { width: box.width, height: box.height }

  const rects = new Map()
  for (const [id, el] of cardEls) {
    const r = el.getBoundingClientRect()
    rects.set(id, { left: r.left - box.left, right: r.right - box.left, top: r.top - box.top, mid: r.top + r.height / 2 - box.top })
  }

  const edges = drawnEdges.value.filter((edge) => rects.has(edge.from) && rects.has(edge.to))
  const outSlot = ports(edges, 'from', rects)
  const inSlot = ports(edges, 'to', rects)

  wires.value = edges
    .map((edge) => {
      const a = rects.get(edge.from)
      const b = rects.get(edge.to)
      const sameColumn = Math.abs(a.left - b.left) < 40
      if (sameColumn) {
        // 同一栏：从右边绕出去再绕回来。
        const sx = a.right
        const sy = a.mid
        const tx = b.right
        const ty = b.mid
        const bulge = Math.max(30, Math.abs(ty - sy) * 0.35)
        return { ...edge, d: `M ${sx} ${sy} C ${sx + bulge} ${sy}, ${tx + bulge} ${ty}, ${tx} ${ty}` }
      }
      const forward = b.left > a.left
      const x1 = forward ? a.right : a.left
      const y1 = a.mid + (outSlot.get(edge) || 0)
      const x2 = forward ? b.left : b.right
      const y2 = b.mid + (inSlot.get(edge) || 0)
      const bend = Math.max(22, Math.abs(x2 - x1) * 0.5) * (forward ? 1 : -1)
      return { ...edge, d: `M ${x1} ${y1} C ${x1 + bend} ${y1}, ${x2 - bend} ${y2}, ${x2} ${y2}` }
    })
    .filter(Boolean)
}

function registerCard(id, el) {
  if (el) cardEls.set(id, el)
  else cardEls.delete(id)
}

watch(
  () => [props.skills, props.picked, focusId.value],
  async () => {
    await nextTick()
    measure()
  },
  { deep: false },
)

watch(() => props.skills, async () => {
  await nextTick()
  measure()
}, { deep: true })

let observer = null
onMounted(async () => {
  await nextTick()
  measure()
  if (window.ResizeObserver && frame.value) {
    observer = new ResizeObserver(() => measure())
    observer.observe(frame.value)
  }
  window.addEventListener('resize', measure)
})
onUnmounted(() => {
  observer?.disconnect()
  window.removeEventListener('resize', measure)
})

const detail = computed(() => {
  const id = focusId.value
  if (!id) return null
  const skill = model.value.byId.get(id)
  if (!skill) return null
  const reads = (skill.reads || []).filter((to) => model.value.byId.has(to))
  const readBy = [...(model.value.incoming.get(id) || [])]
  return { skill, reads, readBy }
})

function stationClass(id) {
  const focus = focusId.value
  if (!focus) return {}
  return {
    on: props.picked === id,
    near: neighbors.value.has(id) && focus !== id,
    dim: !neighbors.value.has(id),
  }
}

function onStation(skill, event) {
  event.stopPropagation()
  if (event.detail === 0 && props.picked === skill.id) {
    emit('open', skill)
    return
  }
  emit('pick', skill.id)
}

function onColumnsClick(event) {
  if (!event.target.closest('button')) emit('pick', '')
}

function onKey(event) {
  if (event.key === 'Escape' && props.picked) emit('pick', '')
}

function layerOf(id) {
  return model.value.laneOf.get(id) ?? 3
}

onMounted(() => window.addEventListener('keydown', onKey))
onUnmounted(() => window.removeEventListener('keydown', onKey))
</script>

<template>
  <section class="skill-map">
    <p v-if="error" class="banner">{{ error }}</p>
    <p v-else-if="!skills.length" class="banner">还没有技能。</p>

    <div v-else class="frame">
      <div ref="frame" class="columns" @click="onColumnsClick">
        <svg
          class="wires"
          :width="frameBox.width"
          :height="frameBox.height"
          :viewBox="`0 0 ${frameBox.width} ${frameBox.height}`"
          aria-hidden="true"
        >
          <defs>
            <marker id="wire-head" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto">
              <path class="wire-head" d="M 0 1 L 7 4 L 0 7 z" />
            </marker>
            <marker id="wire-head-on" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto">
              <path class="wire-head on" d="M 0 1 L 7 4 L 0 7 z" />
            </marker>
          </defs>
          <path
            v-for="edge in wires"
            :key="`${edge.from}>${edge.to}`"
            :d="edge.d"
            class="wire"
            :class="{ on: focusId && (edge.from === focusId || edge.to === focusId) }"
            :marker-end="focusId && (edge.from === focusId || edge.to === focusId) ? 'url(#wire-head-on)' : 'url(#wire-head)'"
          />
        </svg>

        <section
          v-for="lane in model.lanes"
          :key="lane.key"
          class="lane"
          :class="`lane-${lane.key}`"
        >
          <header class="lane-head">
            <h2>{{ lane.label }}</h2>
            <p class="hint">{{ lane.hint }}</p>
          </header>

          <div class="groups">
            <div v-for="group in lane.groups" :key="group.key" class="group">
              <p v-if="group.label" class="group-label">{{ group.label }}</p>
              <button
                v-for="skill in group.skills"
                :key="skill.id"
                :ref="(el) => registerCard(skill.id, el)"
                type="button"
                class="station"
                :class="stationClass(skill.id)"
                :aria-pressed="focusId === skill.id"
                @click="onStation(skill, $event)"
                @dblclick.stop="emit('open', skill)"
                @mouseenter="hoverId = skill.id"
                @mouseleave="hoverId = ''"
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
              <p class="tid-line">{{ detail.skill.id }} · 第 {{ layerOf(detail.skill.id) }} 层</p>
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
            箭头指着这份技能先读谁；点任意一张卡片看它的全部关系。
          </p>
          <p class="cite">
            <span v-for="edge in spine" :key="`${edge.from}>${edge.to}`" class="spine-item">
              <button type="button" class="linkish" @click="emit('pick', edge.from)">{{ edge.from }}</button>
              <span class="arrow">→</span>
              <button type="button" class="linkish" @click="emit('pick', edge.to)">{{ edge.to }}</button>
            </span>
          </p>
        </template>
      </footer>
    </div>
  </section>
</template>

<style scoped>
.skill-map {
  position: relative;
  display: flex;
  flex-direction: column;
}

.frame {
  display: flex;
  flex-direction: column;
  background: var(--s-f4efe4);
  border: 1px solid var(--b-d4c6b4);
}

.columns {
  position: relative;
  display: grid;
  grid-template-columns: minmax(150px, 0.7fr) minmax(190px, 0.9fr) minmax(320px, 2.4fr);
  align-items: start;
}

.wires {
  position: absolute;
  inset: 0;
  z-index: 0;
  pointer-events: none;
  overflow: visible;
}

.wire-head { fill: var(--t-8a7b6a); }
.wire-head.on { fill: var(--t-3d342b); }

.wire {
  fill: none;
  stroke: var(--t-b3a48d);
  stroke-width: 1.1;
  opacity: 0.85;
}

.wire.on {
  stroke: var(--t-3d342b);
  stroke-width: 1.7;
  opacity: 1;
}

.lane {
  position: relative;
  z-index: 1;
  padding: 16px 16px 18px;
}

.lane + .lane { border-left: 1px solid var(--b-e4d9c8); }

.lane-head {
  margin: 0 0 12px;
}

.lane-head h2 {
  display: inline-block;
  margin: 0;
  padding: 4px 12px;
  border-radius: 8px;
  background: var(--s-e4d9c4);
  color: var(--t-3d342b);
  font-size: 15px;
  font-weight: 650;
  line-height: 1.3;
}

.hint {
  margin: 6px 0 0;
  font-size: 12px;
  line-height: 1.4;
  color: var(--t-6f6256);
}

.groups {
  display: flex;
  gap: 12px 22px;
  align-items: flex-start;
}

.lane-1 .groups,
.lane-2 .groups {
  flex-direction: column;
  gap: 0;
}

.group {
  flex: 1 1 0;
  min-width: 0;
}

.group-label {
  margin: 0 0 6px;
  font-size: 12px;
  font-weight: 650;
  color: var(--t-8a7b6a);
  letter-spacing: 0.02em;
}

button.station {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 1px;
  width: 100%;
  margin: 0 0 4px;
  padding: 7px 10px;
  border: 0;
  border-radius: 2px;
  background: transparent;
  color: var(--t-3d342b);
  text-align: left;
  white-space: normal;
}

button.station:hover { background: var(--s-efe6d6); }
button.station.on { background: var(--s-3d342b); color: var(--t-f4efe4); }
button.station.on:hover { background: var(--s-2c261f); }
button.station.near { background: var(--s-e4d9c4); }
button.station.near:hover { background: var(--s-ddd2bc); }
button.station.dim { color: var(--t-6f6256); }
button.station.dim:hover { background: transparent; }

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
  z-index: 1;
  flex: none;
  border-top: 1px solid var(--b-e4d9c8);
  padding: 16px 18px 18px;
}

.band-title,
.picked-name {
  margin: 0;
  color: var(--t-3d342b);
}

.band-title {
  font-size: 18px;
  font-weight: 650;
}

.picked-name {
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

.cite {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 22px;
  margin: 10px 0 0;
}

.spine-item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
}

.arrow { color: var(--t-8a7b6a); }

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
  .skill-map { overflow: auto; }
  .frame { flex: none; overflow: visible; }
  .columns { grid-template-columns: 1fr; }
  .lane { overflow: visible; }
  .lane + .lane { border-left: 0; border-top: 1px solid var(--b-e4d9c8); }
  .groups { flex-direction: column; }
  .pair { grid-template-columns: 1fr; }
  .wires { display: none; }
}

@media (prefers-reduced-motion: reduce) {
  button.station { transition: none; }
}
</style>
