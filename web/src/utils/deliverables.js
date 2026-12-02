// 写交付物的工具。Write/Edit/MultiEdit 的 file_path 是绝对路径，
// 这里统一折成仓库相对的 tasks/... ，对话里只放这些文件。
const WRITE_TOOLS = new Set(['Write', 'Edit', 'MultiEdit', 'NotebookEdit'])

const PREVIEW_EXTENSIONS = new Set([
  'md', 'markdown', 'txt', 'sql', 'json', 'csv', 'tsv', 'log', 'yml', 'yaml',
  'xml', 'html', 'htm', 'css', 'js', 'mjs', 'ts', 'vue', 'py', 'ps1', 'sh',
  'bat', 'ini', 'cfg', 'toml', 'conf', 'mrt',
])

export function deliverablePath(input) {
  const raw = String(input?.file_path || input?.notebook_path || '').replace(/\\/g, '/')
  if (!raw) return ''
  const match = raw.match(/(?:^|\/)tasks\/(.+)$/i)
  return match ? `tasks/${match[1]}` : ''
}

// 同一轮里改过多次的算一个；按最后一次写的顺序排。
export function deliverablesOf(message) {
  const files = new Map()
  for (const step of message?.timeline || []) {
    if (!WRITE_TOOLS.has(String(step.rawName || ''))) continue
    const path = deliverablePath(step.input)
    if (!path) continue
    const name = path.split('/').pop()
    const dir = path.slice(0, path.length - name.length - 1)
    files.delete(path)
    files.set(path, { path, name, dir })
  }
  return [...files.values()]
}

export function isPreviewable(name) {
  const dot = String(name || '').lastIndexOf('.')
  if (dot < 0) return false
  return PREVIEW_EXTENSIONS.has(String(name).slice(dot + 1).toLowerCase())
}
