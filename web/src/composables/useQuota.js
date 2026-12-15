import { computed, ref } from 'vue'

// 额度是全局的：状态栏在哪个页面都显示同一份，不随助手页卸载。
const quota = ref({ provider: '', label: '', kind: '', ok: false, headline: '', items: [], error: '' })
const gptQuota = ref({ label: 'GPT', ok: false, headline: '', items: [], error: '' })

const quotaText = computed(() => {
  if (quota.value.ok) return quota.value.headline || '额度已读取'
  if (quota.value.error) return `${quota.value.label || '额度'}未知`
  return '额度…'
})

const quotaTitle = computed(() => {
  if (quota.value.ok) {
    const lines = (quota.value.items || []).map((item) => `${item.label}：${item.value}`)
    const at = quota.value.fetchedAt ? `更新于 ${quota.value.fetchedAt.replace('T', ' ')}` : ''
    return [quota.value.headline, ...lines, at].filter(Boolean).join('\n')
  }
  return quota.value.error || '还没查过额度'
})

const quotaRequests = new WeakMap()

async function loadQuotaBadge(badge, url, label) {
  const force = url.endsWith('?force=1')
  if (!force && quotaRequests.has(badge)) return
  const request = Symbol()
  quotaRequests.set(badge, request)
  try {
    const response = await fetch(url)
    if (!response.ok) throw new Error('查不到额度')
    const result = await response.json()
    if (quotaRequests.get(badge) === request) badge.value = result
  } catch (err) {
    if (quotaRequests.get(badge) === request) {
      badge.value = { label, ok: false, headline: '', items: [], error: err instanceof Error ? err.message : '查不到额度' }
    }
  } finally {
    if (quotaRequests.get(badge) === request) quotaRequests.delete(badge)
  }
}

async function loadQuota(force = false) {
  const suffix = force ? '?force=1' : ''
  await Promise.all([
    loadQuotaBadge(quota, '/api/agent/billing' + suffix, '额度'),
    loadQuotaBadge(gptQuota, '/api/agent/billing/gpt' + suffix, 'GPT'),
  ])
}

// 额度轮询：60 秒一次，页面藏起来就停，露出来立刻补一次。
const QUOTA_POLL_MS = 60_000
let quotaTimer = null

function startQuotaPolling() {
  stopQuotaPolling()
  quotaTimer = window.setInterval(() => {
    if (document.hidden) return
    loadQuota()
  }, QUOTA_POLL_MS)
}

function stopQuotaPolling() {
  if (quotaTimer !== null) {
    window.clearInterval(quotaTimer)
    quotaTimer = null
  }
}

function refreshQuota() {
  if (document.hidden) return
  loadQuota()
  startQuotaPolling()
}

export function useQuota() {
  return {
    quota,
    gptQuota,
    quotaText,
    quotaTitle,
    loadQuota,
    loadQuotaBadge,
    startQuotaPolling,
    stopQuotaPolling,
    refreshQuota,
  }
}
