# web

Vue 3 + Vite 工作台页面，给人看八套库。

- 入口 `src/App.vue`；页面组件在 `src/components/`，状态组合在 `src/composables/`。
- 接口一律相对路径 `/api/...`，不写死主机和端口。
- 助手对话在 `useAgentChat.js`：`mode`、`source`、`context` 一起提交到 `/api/agent/run`。计划档 `source` 必填，下拉只给四套正式库（基板、总装、光元WMS、光元MES）；开发和管理员开发档不锁库，`source` 可空，模型按需求在已接入的库之间自己切。普通用户默认 `plan`。
- 样式跟随现有米色底 + 墨绿点缀，不引入 UI 框架。
- 改完 `src/` 或 `vite.config` 后，在 `web/` 跑 `npm run build` 验证。
- `dist/` 是构建产物，不手改。
