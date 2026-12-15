<template>
  <span class="badge" aria-hidden="true"><slot /></span>
</template>

<style scoped>
.badge {
  position: absolute;
  right: var(--flare-size-spacing-sm);
  bottom: var(--flare-size-spacing-sm);
  padding: 2px var(--flare-size-spacing-2xs);
  border-radius: var(--flare-size-radius-sm);
  background: rgba(0, 0, 0, 0.55);
  color: #fff;
  font-size: var(--flare-size-font-size-xs);
  line-height: 1.3;
  pointer-events: none;
}
</style>
