import { ref, watch } from 'vue'

const KEY = 'orbit.theme'
const stored = localStorage.getItem(KEY)
const dark = ref(stored !== 'light')

function apply() {
  document.documentElement.classList.toggle('theme-dark', dark.value)
  localStorage.setItem(KEY, dark.value ? 'dark' : 'light')
}

// 主题是全局的：入口就套上 class，刷新任何页面都保持当前深浅色。
apply()
watch(dark, apply)

export function useTheme() {
  function toggle() {
    dark.value = !dark.value
  }
  return { dark, toggle }
}
