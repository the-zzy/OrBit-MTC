import fs from 'node:fs'
import path from 'node:path'

const ROOT = path.resolve(process.cwd(), '..')

function readEnvFile(target) {
  if (!fs.existsSync(target)) return {}
  const values = {}
  for (const line of fs.readFileSync(target, 'utf8').split(/\r?\n/)) {
    const trimmed = line.trim()
    if (!trimmed || trimmed.startsWith('#') || !trimmed.includes('=')) continue
    const [key, ...rest] = trimmed.split('=')
    values[key.trim()] = rest.join('=').trim().replace(/^['"]|['"]$/g, '')
  }
  return values
}

// 账号按部署里的用户配置来：workbench-users.env 里带 admin 角色的那条，
// 没有就从 workbench.env 取固定管理员，再没有才退回缺省账号。
export function adminAccount() {
  const users = readEnvFile(path.join(ROOT, 'secrets', 'workbench-users.env'))
  for (const [name, rest] of Object.entries(users)) {
    const parts = rest.split(':')
    const role = parts.length > 1 ? parts.pop() : 'user'
    if (role === 'admin') return { username: name, password: parts.join(':') }
  }
  const single = readEnvFile(path.join(ROOT, 'secrets', 'workbench.env'))
  if (single.LOGIN_USER) return { username: single.LOGIN_USER, password: single.LOGIN_PASSWORD || '' }
  return { username: 'admin', password: 'orbit' }
}

export async function loginAsAdmin(page) {
  const account = adminAccount()
  const login = await page.request.post('http://127.0.0.1:3000/api/login', {
    data: { username: account.username, password: account.password },
  })
  return login
}
