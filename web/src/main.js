import { createApp } from 'vue'
import App from './App.vue'
import { installApiGuard } from './api-guard.js'
import './styles/theme.css'
import './style.css'
import './styles/mecha.css'
// 主题状态放在全局入口，任何页面刷新都记得住深浅色。
import './composables/useTheme.js'

// 先装统一的 401 出口，再挂应用：之后所有 fetch 都经过它。
installApiGuard()

createApp(App).mount('#app')
