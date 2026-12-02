// 统一的登录失效出口：任何 /api 请求返回 401 都发一个事件，
// 由 App.vue 统一退回登录页；不用每个组件各写各的。
const AUTH_EVENT = 'orbit:unauthorized'
// 登录相关接口自己会处理 401，不再往外抛，免得登录失败也触发一次退出。
const EXEMPT = ['/api/login', '/api/session', '/api/logout']

export function installApiGuard() {
  if (window.__orbitApiGuard) return
  window.__orbitApiGuard = true
  const original = window.fetch.bind(window)
  window.fetch = async (...args) => {
    const response = await original(...args)
    if (response.status === 401) {
      const input = args[0]
      const url = typeof input === 'string' ? input : input?.url || ''
      if (!EXEMPT.some((path) => url.includes(path))) {
        window.dispatchEvent(new CustomEvent(AUTH_EVENT))
      }
    }
    return response
  }
}

export { AUTH_EVENT }
