<script setup>
defineProps({
  state: { type: String, required: true },
  inline: Boolean,
})
</script>

<template>
  <component :is="inline ? 'span' : 'p'" class="operation-status" :data-state="state"
    :role="state === 'error' ? 'alert' : 'status'">
    <slot />
  </component>
</template>
