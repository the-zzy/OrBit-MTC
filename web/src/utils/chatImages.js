const TYPES = {
  'image/png': true,
  'image/jpeg': true,
  'image/gif': true,
  'image/webp': true,
}

export const MAX_CHAT_IMAGES = 4
const MAX_BYTES = 4 * 1024 * 1024

export function readImageFile(file) {
  return new Promise((resolve, reject) => {
    if (!TYPES[file.type]) {
      reject(new Error('只接受 png、jpg、gif、webp'))
      return
    }
    if (file.size > MAX_BYTES) {
      reject(new Error('单张图片不能超过 4MB'))
      return
    }
    const reader = new FileReader()
    reader.onload = () => {
      const preview = String(reader.result || '')
      const data = preview.slice(preview.indexOf(',') + 1)
      if (!data) {
        reject(new Error('图片读不出来'))
        return
      }
      resolve({ mediaType: file.type, data, preview })
    }
    reader.onerror = () => reject(new Error('图片读不出来'))
    reader.readAsDataURL(file)
  })
}

export async function takeImages(files, existing, onError) {
  const room = MAX_CHAT_IMAGES - existing.length
  const incoming = [...files].filter((file) => file && TYPES[file.type])
  if (!incoming.length) {
    if (files.length) onError?.('只接受 png、jpg、gif、webp')
    return []
  }
  if (incoming.length > room) onError?.('一次最多 4 张图片')
  const added = []
  for (const file of incoming.slice(0, Math.max(room, 0))) {
    try {
      added.push(await readImageFile(file))
    } catch (err) {
      onError?.(err instanceof Error ? err.message : '图片读不出来')
    }
  }
  return added
}
