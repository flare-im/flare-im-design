<script setup lang="ts">
defineProps<{ title: string }>();
</script>

<template>
  <h2 class="flare-section-title">{{ title }}</h2>
</template>

<style scoped>
.flare-section-title {
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  font-weight: var(--flare-size-font-weight-medium);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-secondary);
}
</style>
