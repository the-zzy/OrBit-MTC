<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import seeleAvatar from '../assets/seele-avatar.png'
import { createCyberLobby } from './cyberLobbyScene.js'

const props = defineProps({ agents: { type: Array, required: true } })
const emit = defineEmits(['open-task'])

const companion = { id: 'vill-v', name: '维尔薇', color: '#ffc184' }
const seele = { id: 'seele', name: '希儿·芙乐艾', avatar: seeleAvatar, color: '#b9a4ff' }
const cast = computed(() => [companion, seele, ...props.agents])
const selected = ref(companion.id)
const member = computed(() => cast.value.find((actor) => actor.id === selected.value) || companion)
const roaming = ref(!window.matchMedia('(prefers-reduced-motion: reduce)').matches)
const surface = ref(null)
const unavailable = ref(false)
let scene

function select(id) {
  selected.value = id
  scene?.select(id)
}

function mountScene() {
  scene?.dispose()
  scene = null
  unavailable.value = false
  try {
    scene = createCyberLobby(surface.value, {
      onSelect: select,
      onUnavailable: () => { unavailable.value = true },
    })
    scene.setCast(cast.value)
    scene.select(selected.value)
    scene.setRoaming(roaming.value)
  } catch {
    scene?.dispose()
    scene = null
    unavailable.value = true
  }
}

watch(cast, (value) => {
  if (!value.some((actor) => actor.id === selected.value)) select(companion.id)
  scene?.setCast(value)
})
watch(roaming, (value) => scene?.setRoaming(value))
onMounted(mountScene)
onBeforeUnmount(() => scene?.dispose())
</script>

<template>
  <section class="cyber-lobby" aria-label="赛博大厅">
    <div class="arena">
      <div ref="surface" class="surface" data-testid="cyber-lobby-scene"></div>
      <div class="scene-caption">
        <h2>赛博大厅</h2>
        <p>拖动旋转，滚轮缩放，点击地面让角色移动</p>
      </div>
      <div v-if="unavailable" class="scene-error" role="status">
        <p>当前浏览器无法绘制 3D 场景。</p>
        <button type="button" @click="mountScene">重试场景</button>
      </div>
      <div v-else class="camera" aria-label="镜头控制">
        <button type="button" title="向左旋转" aria-label="向左旋转" @click="scene?.rotate(Math.PI / 8)">↶</button>
        <button type="button" title="向右旋转" aria-label="向右旋转" @click="scene?.rotate(-Math.PI / 8)">↷</button>
        <button type="button" title="缩小" aria-label="缩小" @click="scene?.zoom(1 / 1.22)">−</button>
        <button type="button" title="放大" aria-label="放大" @click="scene?.zoom(1.22)">＋</button>
        <button type="button" @click="scene?.resetCamera()">复位</button>
      </div>
    </div>

    <aside class="roster" aria-label="在场角色">
      <div class="roster-heading">
        <h3>在场角色</h3>
        <span>{{ cast.length }} 位</span>
      </div>
      <div class="cast">
        <button v-for="actor in cast" :key="actor.id" type="button"
          class="actor" :aria-pressed="selected === actor.id" :style="{ '--actor-color': actor.color }"
          @click="select(actor.id)">
          <img v-if="actor.avatar" :src="actor.avatar" alt="" />
          <span v-else class="companion-icon" aria-hidden="true">✦</span>
          <span>{{ actor.name }}</span>
          <span v-if="selected === actor.id" class="actor-indicator" aria-hidden="true"></span>
        </button>
      </div>
      <div class="actor-actions">
        <div aria-live="polite"><strong>{{ member.name }}</strong></div>
        <div class="actions">
          <button type="button" :disabled="unavailable" @click="scene?.greet()">打招呼</button>
          <button type="button" :disabled="unavailable" @click="scene?.jump()">跳跃</button>
          <button v-if="member.taskId" type="button" class="task-link" @click="emit('open-task', member.taskId)">查看任务 ↗</button>
        </div>
        <label class="roaming">
          <input v-model="roaming" type="checkbox" :disabled="unavailable" />
          <span>自动走动</span>
        </label>
      </div>
    </aside>
  </section>
</template>

<style scoped>
.cyber-lobby {
  --ink: #f3f3fb;
  --muted: #aeb9ce;
  --edge: #343e57;
  --panel: #171e2f;
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(196px, 235px);
  flex: 1;
  min-height: 0;
  overflow: auto;
  color: var(--ink);
  background: #121827;
  border-radius: 0 0 7px 7px;
  font-family: Inter, "Segoe UI", "Microsoft YaHei", sans-serif;
}
.arena {
  min-height: 470px;
  position: relative;
  isolation: isolate;
  background: radial-gradient(ellipse at 47% 45%, #303c56 0, #1e263a 53%, #131a2a 100%);
  overflow: hidden;
}
.surface { position: absolute; inset: 0; touch-action: none; }
.surface :deep(canvas) { display: block; width: 100%; height: 100%; cursor: grab; }
.surface :deep(canvas:active) { cursor: grabbing; }
.scene-caption { position: absolute; top: 24px; left: 25px; pointer-events: none; }
.scene-caption h2 { margin: 0; font-size: clamp(20px, 2.1cqw, 31px); font-weight: 650; letter-spacing: 0.025em; }
.scene-caption p { margin: 7px 0 0; color: var(--muted); font-size: 12px; }
.camera { position: absolute; left: 50%; bottom: 18px; transform: translateX(-50%); display: flex; gap: 5px; padding: 5px; border: 1px solid #47536f; border-radius: 9px; background: #111827ed; }
.cyber-lobby button { color: inherit; border: 1px solid var(--edge); background: #1f2940; border-radius: 6px; font: inherit; cursor: pointer; }
.cyber-lobby button:hover { background: #2d3954; border-color: #61718f; }
.cyber-lobby button:focus-visible, .roaming input:focus-visible { outline: 2px solid #8de5d9; outline-offset: 2px; }
.cyber-lobby button:disabled { opacity: .45; cursor: default; }
.camera button, .scene-error button { min-width: 34px; min-height: 34px; padding: 0 8px; font-size: 13px; }
.camera button:nth-child(-n+4) { font-size: 17px; }
.scene-error { display: grid; position: absolute; inset: 25% 10% 12%; justify-items: center; align-content: center; color: var(--muted); text-align: center; }
.roster { display: flex; flex-direction: column; gap: 14px; padding: 21px 15px; background: var(--panel); border-left: 1px solid var(--edge); }
.roster-heading { display: flex; justify-content: space-between; align-items: center; gap: 5px; }
.roster-heading h3 { margin: 0; font-size: 14px; font-weight: 650; }
.roster-heading > span { color: var(--muted); font-size: 12px; }
.cast { display: grid; align-content: start; gap: 5px; }
.cast .actor { display: flex; align-items: center; text-align: left; width: 100%; min-height: 38px; gap: 8px; background: transparent; padding: 5px 8px; font-size: 13px; }
.cast .actor[aria-pressed="true"] { background: #282f43; border-color: color-mix(in srgb, var(--actor-color) 65%, #343e57); }
.actor img, .companion-icon { width: 23px; height: 23px; flex: none; border-radius: 5px; }
.companion-icon { display: grid; place-items: center; color: #ffd194; background: #4f382c; font-size: 16px; }
.actor-indicator { margin-left: auto; width: 6px; height: 6px; border-radius: 50%; background: var(--actor-color); }
.actor-actions { margin-top: auto; padding-top: 13px; border-top: 1px solid var(--edge); font-size: 13px; }
.actions { display: flex; flex-wrap: wrap; gap: 6px; margin: 9px 0 13px; }
.actions button { padding: 6px 9px; }
.actions .task-link { color: #9de7db; }
.roaming { display: flex; align-items: center; gap: 6px; color: var(--muted); cursor: pointer; }
.roaming input { margin: 0; accent-color: #7edccd; }
@container (max-width: 670px) {
  .cyber-lobby { grid-template-columns: minmax(0, 1fr); }
  .arena { min-height: 400px; }
  .scene-caption { top: 16px; left: 17px; }
  .roster { padding: 15px; border-left: none; border-top: 1px solid var(--edge); }
  .cast { grid-template-columns: repeat(auto-fit, minmax(100px, 1fr)); }
}
</style>
