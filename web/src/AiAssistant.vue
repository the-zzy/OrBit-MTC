<script setup>
import seeleAvatar from './assets/seele-avatar.png'

// 悬浮面板已撤掉，这里只留一个入口球：点开进 super-agent 整屏助手。
defineEmits(['open-agent'])
</script>

<template>
  <div class="ai-assistant">
    <button
      type="button"
      class="ai-fab"
      aria-label="打开 OrBit AI 助手"
      title="OrBit AI 助手"
      @click="$emit('open-agent')"
    >
      <img class="seele-avatar" :src="seeleAvatar" alt="" />
    </button>
  </div>
</template>

<style scoped>
.ai-assistant {
  position: fixed;
  z-index: 80;
  right: 24px;
  bottom: 24px;
  font-family: "DengXian", "Microsoft YaHei UI", "Microsoft YaHei", sans-serif;
}

.ai-fab {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 56px;
  height: 56px;
  padding: 0;
  overflow: hidden;
  border: 1px solid var(--b-3b5342);
  border-radius: 50%;
  background: var(--s-496552);
  color: var(--t-ffffff);
  box-shadow: 0 8px 26px rgba(var(--shadow-rgb), 0.24);
  cursor: pointer;
  transition: transform 0.16s, box-shadow 0.16s;
}

.ai-fab:hover {
  transform: translateY(-2px);
  box-shadow: 0 11px 30px rgba(var(--shadow-rgb), 0.3);
}

.seele-avatar {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: contain;
}

@media (max-width: 600px) {
  .ai-assistant {
    right: 14px;
    bottom: 14px;
  }

  .ai-fab {
    width: 52px;
    height: 52px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .ai-fab { transition: none; }
}
</style>
