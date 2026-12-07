<script setup>
defineProps({ error: Error })

function reload() {
  window.location.reload()
}
</script>

<template>
  <div class="workspace-loading" :aria-busy="!error">
    <div v-if="error">
      <p class="operation-status" data-state="error" role="alert">模块加载失败</p>
      <button type="button" class="workspace-reload" @click="reload">重新加载页面</button>
    </div>
    <template v-else>
      <p class="operation-status" data-state="busy" role="status">正在加载模块…</p>
      <div class="workspace-placeholder" aria-hidden="true">
        <span></span><span></span><span></span>
      </div>
    </template>
  </div>
</template>
