// Bash 命令着色：自己写的轻量分词器，不引第三方高亮库。
// 输出的是 HTML 片段，所以先把原文转义，再套 span，避免命令里的尖括号变成标签。

const ESCAPE_MAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }

export function escapeHtml(text) {
  return String(text ?? '').replace(/[&<>"']/g, (char) => ESCAPE_MAP[char] || char)
}

// 出现在管道/重定向右侧的词，多半是关键字或内建命令，单独标色。
const KEYWORDS = new Set([
  'if', 'then', 'else', 'elif', 'fi', 'for', 'while', 'until', 'do', 'done',
  'case', 'esac', 'function', 'return', 'break', 'continue', 'in', 'select',
  'echo', 'printf', 'cd', 'pwd', 'export', 'unset', 'set', 'source', 'eval',
  'exec', 'exit', 'trap', 'shift', 'read', 'test', 'true', 'false', 'local',
])

const TOKEN_RE = /(#[^\n]*)|('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")|(\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*)|(&&|\|\||>>|>|;|\|)|(-{1,2}[A-Za-z0-9][\w-]*)|([A-Za-z_][A-Za-z0-9_-]*)/g

export function highlightShell(text) {
  const src = String(text ?? '')
  if (!src) return ''
  let out = ''
  let last = 0
  let commandPos = true
  TOKEN_RE.lastIndex = 0
  let match = TOKEN_RE.exec(src)
  while (match) {
    out += escapeHtml(src.slice(last, match.index))
    last = match.index + match[0].length
    const token = match[0]
    if (match[1]) out += `<span class="sh-comment">${escapeHtml(token)}</span>`
    else if (match[2]) out += `<span class="sh-str">${escapeHtml(token)}</span>`
    else if (match[3]) out += `<span class="sh-var">${escapeHtml(token)}</span>`
    else if (match[4]) {
      out += `<span class="sh-op">${escapeHtml(token)}</span>`
      commandPos = true
    } else if (match[5]) out += `<span class="sh-flag">${escapeHtml(token)}</span>`
    else {
      const word = token.toLowerCase()
      const cls = commandPos ? 'sh-cmd' : (KEYWORDS.has(word) ? 'sh-kw' : 'sh-word')
      out += `<span class="${cls}">${escapeHtml(token)}</span>`
      commandPos = false
    }
    match = TOKEN_RE.exec(src)
  }
  out += escapeHtml(src.slice(last))
  return out
}
