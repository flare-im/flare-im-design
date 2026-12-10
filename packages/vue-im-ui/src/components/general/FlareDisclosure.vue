<script setup lang="ts">
import FlareIcon from "./FlareIcon.vue";
defineProps<{ label: string }>();
</script>

<template>
  <details class="flare-disclosure">
    <summary><span>{{ label }}</span><FlareIcon name="chevron-down" size="sm" /></summary>
    <slot />
  </details>
</template>

<style scoped>
.flare-disclosure { border-block-start: 1px solid var(--flare-color-border-secondary); }
.flare-disclosure summary { display: flex; align-items: center; justify-content: space-between; gap: var(--flare-size-spacing-sm); min-block-size: var(--flare-size-layout-touch-target); cursor: pointer; list-style: none; color: var(--flare-color-text-primary); }
.flare-disclosure summary::-webkit-details-marker { display: none; }
.flare-disclosure summary:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-disclosure[open] summary .flare-icon { transform: rotate(180deg); }
</style>
