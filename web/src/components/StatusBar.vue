<script setup>
import { computed, onMounted, onUnmounted } from 'vue'
import { useAgentChat } from '../composables/useAgentChat'
import { useQuota } from '../composables/useQuota'
import { useTheme } from '../composables/useTheme'

const { dark, toggle: toggleTheme } = useTheme()
const chat = useAgentChat()
const { mode, modes, canChat, status, loadStatus } = chat
const { quota, gptQuota, quotaText, quotaTitle, loadQuota, loadQuotaBadge, startQuotaPolling, stopQuotaPolling, refreshQuota } = useQuota()

const currentMode = computed(() => modes.value.find((item) => item.id === mode.value) || modes.value[0])

function onVisibilityChange() {
  if (document.hidden) stopQuotaPolling()
  else refreshQuota()
}

onMounted(async () => {
  window.addEventListener('visibilitychange', onVisibilityChange)
  loadQuota()
  startQuotaPolling()
  if (!status.value.ready) await loadStatus()
})

onUnmounted(() => {
  window.removeEventListener('visibilitychange', onVisibilityChange)
  stopQuotaPolling()
})
</script>

<template>
  <div class="status-bar">
    <button
      type="button"
      class="theme-toggle"
      :title="dark ? '切到暖色（太阳）' : '切到暗色（月亮）'"
      :aria-label="dark ? '切到暖色' : '切到暗色'"
      :aria-pressed="dark"
      @click="toggleTheme"
    >
      <svg v-if="!dark" viewBox="0 0 24 24" aria-hidden="true">
        <circle cx="12" cy="12" r="4.2" />
        <path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M18.4 5.6 17 7M7 17l-1.4 1.4" />
      </svg>
      <svg v-else viewBox="0 0 24 24" aria-hidden="true">
        <path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z" />
      </svg>
    </button>
    <span class="lock" :title="currentMode.note">{{ currentMode.label }}</span>
    <button
      type="button"
      class="quota"
      :class="{ off: !quota.ok }"
      :title="quotaTitle"
      @click="loadQuota(true)"
    >
      {{ quotaText }}
    </button>
    <button
      type="button"
      class="quota"
      :class="{ off: !gptQuota.ok }"
      :title="gptQuota.error || gptQuota.headline || '读取 GPT 额度'"
      @click="loadQuotaBadge(gptQuota, '/api/agent/billing/gpt?force=1', 'GPT')"
    >
      {{ gptQuota.headline || (gptQuota.error ? 'GPT 额度未知' : 'GPT 额度…') }}
    </button>
    <span class="live" :class="{ off: !canChat }">{{ canChat ? '可用' : '未接入' }}</span>
  </div>
</template>

<style scoped>
.status-bar {
  position: fixed;
  top: 12px;
  right: 16px;
  z-index: 60;
  display: flex;
  align-items: center;
  gap: 8px;
  max-width: calc(100vw - 104px);
}

.lock {
  padding: 3px 9px;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  font-size: 11px;
  white-space: nowrap;
}

.theme-toggle {
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  flex: none;
  padding: 0;
  border: 1px solid var(--b-d4c6b4);
  border-radius: 999px;
  background: var(--s-efe8db);
  color: var(--t-6f6256);
  cursor: pointer;
}
.theme-toggle:hover {
  border-color: var(--b-496552);
  color: var(--t-496552);
}
.theme-toggle svg {
  width: 15px;
  height: 15px;
  fill: none;
  stroke: currentColor;
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.quota {
  min-width: 0;
  max-width: 220px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: 3px 9px;
  border: 1px solid var(--b-c9d6cd);
  border-radius: 999px;
  background: var(--s-eef3ee);
  color: var(--t-4a6b57);
  font-size: 11px;
  cursor: pointer;
}
.quota.off { background: var(--s-f0eae2); border-color: var(--b-d4c6b4); color: var(--t-8a7d6f); }

.live {
  padding: 3px 9px;
  border-radius: 999px;
  background: var(--s-e2ecdf);
  color: var(--t-3f6a48);
  font-size: 11px;
  white-space: nowrap;
}
.live.off { background: var(--s-f0e2df); color: var(--t-8a3b32); }
</style>
