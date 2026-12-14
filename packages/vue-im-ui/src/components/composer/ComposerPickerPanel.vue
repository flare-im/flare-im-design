<script setup lang="ts">
import FlareIcon from "../general/FlareIcon.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";

/** The phone dock and emoji popover share this frame. The desktop mention popover has no header. */
defineProps<{
  label: string;
  closeLabel?: string;
  searchPlaceholder?: string;
  listbox?: InstanceType<typeof FlareSearchBar>["$props"]["listbox"];
}>();
const query = defineModel<string>();
const emit = defineEmits<{ close: [] }>();
</script>

<template>
  <section :class="{ 'composer-picker-panel': closeLabel }" :aria-label="label">
    <div v-if="closeLabel" class="panel-head">
      <slot name="header"><h2>{{ label }}</h2></slot>
      <span class="panel-head__grow" />
      <button type="button" class="panel-close" :title="closeLabel" :aria-label="closeLabel" @click="emit('close')">
        <FlareIcon name="close" size="md" />
      </button>
    </div>
    <div v-if="searchPlaceholder" class="panel-search">
      <FlareSearchBar v-model="query" :placeholder="searchPlaceholder" :debounce="0" density="compact" :listbox="listbox" />
    </div>
    <slot />
  </section>
</template>

<style scoped>
.composer-picker-panel {
  --emoji-picker-key: 34px;
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-sm);
  min-height: 0;
  padding: var(--flare-size-spacing-2sm) var(--flare-size-spacing-2md) var(--flare-size-spacing-2md);
  color: var(--flare-color-text-primary);
  background: var(--flare-color-bg-primary);
}
.panel-head {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-height: var(--emoji-picker-key);
}
.panel-head h2 {
  margin: 0;
  font-size: var(--flare-size-font-size-md);
  font-weight: 600;
}
.panel-head__grow { flex: 1 1 auto; }
.panel-close {
  flex: 0 0 auto;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: var(--emoji-picker-key);
  height: var(--emoji-picker-key);
  padding: 0;
  border: 0;
  border-radius: 7px;
  color: var(--flare-color-text-secondary);
  background: transparent;
  cursor: pointer;
}
@media (hover: hover) {
  .panel-close:hover { background: var(--flare-color-bg-hover); }
}
.panel-close:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
}
.panel-search { flex: 0 0 auto; }
.panel-search :deep(.flare-search) {
  --flare-search-control-height: var(--emoji-picker-key);
  border-radius: 9px;
}
.panel-search :deep(.flare-search__input) { font-size: var(--flare-size-font-size-md); }
:slotted(.panel-scroll) {
  flex: 1 1 auto;
  min-height: 0;
  overflow-x: hidden;
  overflow-y: auto;
  padding: 3px;
}
</style>
