<script setup lang="ts">
/** A page's standing note above its rows (prototype `.notice`): primary text on a bg.secondary band, full bleed. */
defineProps<{ text: string }>();
</script>

<template>
  <p class="flare-settings-notice">{{ text }}</p>
</template>

<style scoped>
.flare-settings-notice {
  margin: 0;
  padding: 9px var(--flare-size-spacing-lg);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  font-size: var(--flare-size-font-size-lg);
  line-height: 1.55;
  overflow-wrap: anywhere;
}
</style>
