<script setup lang="ts">
/** A stable four-column grid. The entire tile opens its service. */
import { computed } from "vue";
import { FLARE_SERVICE_PIN_LIMIT } from "../../utils/meMenu";
import FlareIconTile from "../general/FlareIconTile.vue";
import type { FlareSettingsItem } from "../../shared/contracts";

const props = defineProps<{ items: readonly FlareSettingsItem[] }>();
const emit = defineEmits<{ (e: "select", item: FlareSettingsItem): void }>();
const shown = computed(() => props.items.slice(0, FLARE_SERVICE_PIN_LIMIT));
</script>

<template>
  <div class="flare-quick-tiles">
    <button v-for="item in shown" :key="item.key" type="button" class="flare-quick-tiles__item" @click="emit('select', item)">
      <FlareIconTile :icon="item.icon || 'plugin'" size="quick" />
      <span class="flare-quick-tiles__label" :title="item.label">{{ item.label }}</span>
      <span v-if="item.tag" class="flare-quick-tiles__tag">{{ item.tag }}</span>
    </button>
  </div>
</template>

<style scoped>
.flare-quick-tiles {
  box-sizing: border-box; width: 100%; max-width: 560px;
  display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: var(--flare-size-spacing-xs);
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
.flare-quick-tiles__label {
  max-width: 100%; overflow: hidden; white-space: nowrap; text-overflow: ellipsis;
  font-size: var(--flare-size-font-size-lg); line-height: var(--flare-text-list-row-line-height); text-align: center;
}
.flare-quick-tiles__tag { font-size: var(--flare-size-font-size-xs); color: var(--flare-color-warning-text); }
</style>
