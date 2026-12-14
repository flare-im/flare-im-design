<script setup lang="ts">
defineProps<{
  /** The pre-formatted date label (e.g. "Today", "Yesterday", "Jul 15"). */
  label: string;
  /** Sticky mode — pins to the top of the scroll area while scrolling. */
  floating?: boolean;
}>();
</script>

<template>
  <div class="flare-date-pill" :class="{ 'is-floating': floating }">
    <span class="flare-date-pill__chip">{{ label }}</span>
  </div>
</template>

<style scoped>
.flare-date-pill {
  display: flex;
  justify-content: center;
  pointer-events: none;
}
.flare-date-pill.is-floating {
  position: sticky;
  top: 6px;
  z-index: 2;
}
/* A quiet day marker in plain caption text with no fill (spec/message-grouping-vectors.json datePill). Only the
   floating (sticky) chip, which sits over scrolled messages, needs a surface of its own. */
.flare-date-pill__chip {
  font-size: var(--flare-text-caption-font-size);
  font-weight: var(--flare-text-caption-weight);
  line-height: 1.48;
  color: var(--flare-color-text-secondary);
}
.flare-date-pill.is-floating .flare-date-pill__chip {
  padding: var(--flare-size-spacing-3xs) var(--flare-size-spacing-2sm);
  border-radius: 999px;
  background: color-mix(in srgb, var(--flare-color-bg-primary) 78%, transparent);
  backdrop-filter: blur(6px);
  border: 1px solid var(--flare-color-border-primary);
  box-shadow: var(--flare-shadow-sm);
}
</style>
