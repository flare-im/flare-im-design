<script setup lang="ts">
/** A group heading of a full-bleed list (`textRole.section`, 18 inset); the default slot holds a trailing link. */
defineProps<{ title: string; ariaLabel?: string }>();
</script>

<template>
  <div class="flare-section-title">
    <h2 class="flare-section-title__text" :aria-label="ariaLabel">{{ title }}</h2>
    <slot />
  </div>
</template>

<style scoped>
.flare-section-title {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  box-sizing: border-box;
  min-height: 34px;
  padding: var(--flare-size-spacing-sm) var(--flare-size-layout-control-pad-xmd) 5px;
}
.flare-section-title__text {
  flex: 1;
  min-width: 0;
  margin: 0;
  font-size: var(--flare-text-section-font-size);
  font-weight: var(--flare-text-section-weight);
  line-height: var(--flare-text-section-line-height);
  color: var(--flare-color-text-secondary);
  overflow-wrap: anywhere;
}
</style>
