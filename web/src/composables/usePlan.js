import { ref } from 'vue'

async function request(url, options) {
  const response = await fetch(url, options)
  if (!response.ok) {
    const body = await response.json().catch(() => null)
    throw new Error(body?.detail || `请求失败（${response.status}）`)
  }
  return response.json()
}

export function usePlan() {
  const plan = ref(null)
  const busy = ref(false)
  const error = ref('')

  function fail(err) {
    error.value = err instanceof Error ? err.message : '计划操作失败'
  }

  async function run(action) {
    if (busy.value) return null
    busy.value = true
    error.value = ''
    try {
      return await action()
    } catch (err) {
      fail(err)
      return null
    } finally {
      busy.value = false
    }
  }

  async function load(conversationId) {
    const data = await run(() =>
      request(`/api/agent/plans?conversationId=${encodeURIComponent(conversationId || '')}`)
    )
    if (!data) return
    plan.value = data.plans?.[0] || null
  }

  async function create(conversationId, title, source) {
    const created = await run(() =>
      request('/api/agent/plans', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ conversationId, title: title || '', source: source || '' }),
      })
    )
    if (created) plan.value = created
    return created
  }

  async function save(draft) {
    const current = plan.value
    if (!current) return null
    const saved = await run(() =>
      request(`/api/agent/plans/${encodeURIComponent(current.id)}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: draft.title,
          functions: draft.functions,
          procedures: draft.procedures,
          userWords: draft.userWords,
          coreRequest: draft.coreRequest,
          reasonable: draft.reasonable,
          defaultSolution: draft.defaultSolution,
          impactScope: draft.impactScope,
          accepted: draft.accepted,
          handoff: !!draft.handoff,
          target: draft.target,
        }),
      })
    )
    if (saved) plan.value = saved
    return saved
  }

  async function act(action) {
    const current = plan.value
    if (!current) return null
    const result = await run(() =>
      request(`/api/agent/plans/${encodeURIComponent(current.id)}/${action}`, { method: 'POST' })
    )
    if (result) plan.value = result
    return result
  }

  const submit = () => act('submit')
  const reopen = () => act('reopen')
  const complete = () => act('complete')

  async function remove() {
    const current = plan.value
    if (!current) return null
    const result = await run(() =>
      request(`/api/agent/plans/${encodeURIComponent(current.id)}`, { method: 'DELETE' })
    )
    if (result) plan.value = null
    return result
  }

  function adopt(next) {
    if (next) plan.value = next
  }

  return { plan, busy, error, load, create, save, submit, reopen, complete, remove, adopt }
}
