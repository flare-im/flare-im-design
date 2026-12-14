<script setup lang="ts">
/**
 * Up to three services side by side (the prototype's quick tiles): each a 46 tinted FlareIconTile over its 14px label
 * and, when set, its tag. Fewer than three keep a third of the width each; once the text is large enough that they no
 * longer fit, they stack.
 */
import { computed } from "vue";
import FlareIconTile from "../general/FlareIconTile.vue";
import type { FlareSettingsItem } from "../../shared/contracts";

const props = defineProps<{ items: readonly FlareSettingsItem[] }>();
const emit = defineEmits<{ (e: "select", item: FlareSettingsItem): void }>();
const shown = computed(() => props.items.slice(0, 3));
</script>

<template>
  <div class="flare-quick-tiles">
    <button v-for="item in shown" :key="item.key" type="button" class="flare-quick-tiles__item" @click="emit('select', item)">
      <FlareIconTile :icon="item.icon || 'plugin'" size="quick" />
      <span class="flare-quick-tiles__label">{{ item.label }}</span>
      <span v-if="item.tag" class="flare-quick-tiles__tag">{{ item.tag }}</span>
    </button>
  </div>
</template>

<style scoped>
.flare-quick-tiles {
  container: flare-quick-tiles / inline-size;
  display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: var(--flare-size-spacing-xs);
  padding: 0 var(--flare-size-spacing-md) 13px;
}
.flare-quick-tiles__item {
  min-width: 0; min-height: var(--flare-size-layout-touch-target);
  display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 9px;
  padding: var(--flare-size-spacing-2xs) 0; border: 0; border-radius: var(--flare-size-radius-md);
  background: transparent; color: var(--flare-color-text-primary); font: inherit; cursor: pointer;
}
.flare-quick-tiles__item:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
@media (hover: hover) { .flare-quick-tiles__item:hover { background: var(--flare-color-bg-hover); } }
.flare-quick-tiles__label { font-size: var(--flare-size-font-size-lg); line-height: var(--flare-text-list-row-line-height); text-align: center; overflow-wrap: anywhere; }
.flare-quick-tiles__tag { font-size: var(--flare-size-font-size-xs); color: var(--flare-color-warning-text); }
@container flare-quick-tiles (max-width: 18em) {
  .flare-quick-tiles { grid-template-columns: minmax(0, 1fr); }
  .flare-quick-tiles__item { flex-direction: row; justify-content: flex-start; }
}
</style>
