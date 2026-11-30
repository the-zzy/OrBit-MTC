import { createApp } from 'vue'
import App from './App.vue'
import './styles/theme.css'
import './style.css'
// 主题状态放在全局入口，任何页面刷新都记得住深浅色。
import './composables/useTheme.js'

createApp(App).mount('#app')
