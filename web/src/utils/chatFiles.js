import { takeImages } from './chatImages'

export const MAX_CHAT_FILES = 4
const MAX_BYTES = 1024 * 1024
const IMAGE_TYPES = {
  'image/png': true,
  'image/jpeg': true,
  'image/gif': true,
  'image/webp': true,
}

// 允许上传的文本类文件：跟服务端白名单一致。
export const TEXT_EXTENSIONS = [
  '.md', '.markdown', '.txt', '.csv', '.tsv', '.log', '.sql', '.json', '.yaml', '.yml',
  '.xml', '.html', '.htm', '.css', '.js', '.ts', '.tsx', '.jsx', '.py', '.sh', '.bat',
  '.ps1', '.ini', '.cfg', '.toml', '.conf', '.properties', '.env.example', '.gitignore',
]

export const ACCEPT = [
  'image/png', 'image/jpeg', 'image/gif', 'image/webp',
  ...TEXT_EXTENSIONS,
].join(',')

export function extensionOf(name) {
  const raw = String(name || '').trim()
  const dot = raw.lastIndexOf('.')
  if (dot <= 0 || dot === raw.length - 1) return ''
  return raw.slice(dot).toLowerCase()
}

export function isTextFile(file) {
  return TEXT_EXTENSIONS.includes(extensionOf(file?.name))
}

export function readTextFile(file) {
  return new Promise((resolve, reject) => {
    const name = String(file?.name || '').split(/[/\\]/).pop()
    if (!isTextFile({ name })) {
      reject(new Error(`只接受文本文件（${TEXT_EXTENSIONS.join('、')}）`))
      return
    }
    if (file.size > MAX_BYTES) {
      reject(new Error('单个文件不能超过 1MB'))
      return
    }
    const reader = new FileReader()
    reader.onload = () => {
      let text = ''
      try {
        text = new TextDecoder('utf-8', { fatal: true }).decode(reader.result)
      } catch {
        reject(new Error('文件要是 UTF-8 文本'))
        return
      }
      if (text.charCodeAt(0) === 0xfeff) text = text.slice(1)
      if (!text.trim()) {
        reject(new Error('文件是空的'))
        return
      }
      resolve({ kind: 'file', name, text })
    }
    reader.onerror = () => reject(new Error('文件读不出来'))
    reader.readAsArrayBuffer(file)
  })
}

export async function takeTextFiles(files, existing, onError) {
  const room = MAX_CHAT_FILES - existing.length
  const incoming = [...files].filter((file) => file && isTextFile(file))
  if (!incoming.length) {
    if (files.length) onError?.('只接受图片或文本文件')
    return []
  }
  if (incoming.length > room) onError?.('一次最多 4 个附件')
  const added = []
  for (const file of incoming.slice(0, Math.max(room, 0))) {
    try {
      added.push(await readTextFile(file))
    } catch (err) {
      onError?.(err instanceof Error ? err.message : '文件读不出来')
    }
  }
  return added
}

export async function takeAttachments(files, existing, onError) {
  const all = [...files].filter(Boolean)
  const images = all.filter((file) => IMAGE_TYPES[file.type])
  const docs = all.filter((file) => isTextFile(file) && !IMAGE_TYPES[file.type])
  if (!images.length && !docs.length) {
    if (all.length) onError?.('只接受图片或文本文件')
    return []
  }
  if (all.length > images.length + docs.length) onError?.('只接受图片或文本文件')
  const addedImages = images.length
    ? await takeImages(images, existing.filter((item) => item.kind !== 'file'), onError)
    : []
  const addedDocs = docs.length
    ? await takeTextFiles(docs, existing.filter((item) => item.kind === 'file'), onError)
    : []
  return [
    ...addedImages.map((item) => ({ ...item, kind: 'image' })),
    ...addedDocs,
  ]
}
