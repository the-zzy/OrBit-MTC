import { takeImages } from './chatImages'

export const MAX_CHAT_FILES = 4
const MAX_BYTES = 1024 * 1024
const IMAGE_TYPES = {
  'image/png': true,
  'image/jpeg': true,
  'image/gif': true,
  'image/webp': true,
}

function isMarkdown(file) {
  const name = String(file?.name || '')
  return name.toLowerCase().endsWith('.md') && name.toLowerCase() !== '.md'
}

export function readMarkdownFile(file) {
  return new Promise((resolve, reject) => {
    const name = String(file?.name || '').split(/[/\\]/).pop()
    if (!isMarkdown({ name })) {
      reject(new Error('只接受 Markdown（.md）'))
      return
    }
    if (file.size > MAX_BYTES) {
      reject(new Error('单个 Markdown 不能超过 1MB'))
      return
    }
    const reader = new FileReader()
    reader.onload = () => {
      let text = ''
      try {
        text = new TextDecoder('utf-8', { fatal: true }).decode(reader.result)
      } catch {
        reject(new Error('Markdown 要是 UTF-8 文本'))
        return
      }
      if (text.charCodeAt(0) === 0xfeff) text = text.slice(1)
      if (!text.trim()) {
        reject(new Error('Markdown 是空的'))
        return
      }
      resolve({ kind: 'markdown', name, text })
    }
    reader.onerror = () => reject(new Error('文件读不出来'))
    reader.readAsArrayBuffer(file)
  })
}

export async function takeMarkdown(files, existing, onError) {
  const room = MAX_CHAT_FILES - existing.length
  const incoming = [...files].filter((file) => file && isMarkdown(file))
  if (!incoming.length) {
    if (files.length) onError?.('只接受 Markdown（.md）')
    return []
  }
  if (incoming.length > room) onError?.('一次最多 4 个 Markdown')
  const added = []
  for (const file of incoming.slice(0, Math.max(room, 0))) {
    try {
      added.push(await readMarkdownFile(file))
    } catch (err) {
      onError?.(err instanceof Error ? err.message : '文件读不出来')
    }
  }
  return added
}

export async function takeAttachments(files, existing, onError) {
  const all = [...files].filter(Boolean)
  const images = all.filter((file) => IMAGE_TYPES[file.type])
  const docs = all.filter((file) => isMarkdown(file) && !IMAGE_TYPES[file.type])
  if (!images.length && !docs.length) {
    if (all.length) onError?.('只接受图片或 Markdown（.md）')
    return []
  }
  if (all.length > images.length + docs.length) onError?.('只接受图片或 Markdown（.md）')
  const addedImages = images.length
    ? await takeImages(images, existing.filter((item) => item.kind !== 'markdown'), onError)
    : []
  const addedDocs = docs.length
    ? await takeMarkdown(docs, existing.filter((item) => item.kind === 'markdown'), onError)
    : []
  return [
    ...addedImages.map((item) => ({ ...item, kind: 'image' })),
    ...addedDocs,
  ]
}
