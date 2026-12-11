<script setup lang="ts">
import FlareIcon from "../general/FlareIcon.vue";
import type { FlareIconName } from "../../shared/icons";
import type { FlareTone } from "../../shared/contracts/tone";

defineProps<{
  title: string;
  subtitle?: string;
  statusIcon?: FlareIconName;
  statusFilled?: boolean;
  tone?: FlareTone;
  selectable?: boolean;
  selected?: boolean;
}>();
const emit = defineEmits<{ select: [] }>();
</script>

<template>
  <div class="flare-list-row" :class="[{ 'is-selected': selected }, tone && `is-${tone}`]">
    <component :is="selectable ? 'button' : 'div'" class="flare-list-row__main" :type="selectable ? 'button' : undefined"
      :aria-current="selectable && selected ? 'true' : undefined" @click="selectable && emit('select')">
      <FlareIcon v-if="statusIcon" class="flare-list-row__icon" :class="{ 'is-filled': statusFilled }"
        :name="statusIcon" :size="statusFilled ? 'sm' : 'md'" />
      <span class="flare-list-row__copy">
        <span class="flare-list-row__title" :title="title">{{ title }}</span>
        <span v-if="subtitle" class="flare-list-row__subtitle" :title="subtitle">{{ subtitle }}</span>
      </span>
    </component>
    <div v-if="$slots.trailing" class="flare-list-row__trailing"><slot name="trailing" /></div>
  </div>
</template>

<style scoped>
.flare-list-row { position: relative; isolation: isolate; display: flex; flex-wrap: wrap; align-items: center; gap: var(--flare-size-spacing-xs) var(--flare-size-spacing-md); padding-block: var(--flare-size-spacing-xs); min-inline-size: 0; border-block-end: 1px solid var(--flare-color-border-secondary); }
.flare-list-row.is-selected { background: var(--flare-color-bg-selected); border-radius: var(--flare-size-radius-md); }
/* Hovering the main key tints the whole row. Drawn from the key, not asked with :has(), which is past the Firefox 113 floor. */
button.flare-list-row__main:hover::before { content: ""; position: absolute; inset: 0; z-index: -1; border-radius: inherit; background: var(--flare-color-bg-hover); }
.flare-list-row__main { flex: 1 1 min(54%, 12rem); min-inline-size: 0; min-block-size: var(--flare-size-layout-touch-target); display: flex; align-items: center; gap: var(--flare-size-spacing-sm); padding: 0; border: 0; border-radius: var(--flare-size-radius-md); background: transparent; color: var(--flare-color-text-primary); font: inherit; text-align: start; }
button.flare-list-row__main { cursor: pointer; }
button.flare-list-row__main:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-list-row__copy { display: grid; min-inline-size: 0; gap: var(--flare-size-spacing-3xs); overflow-wrap: anywhere; }
.flare-list-row__title { font-size: var(--flare-text-body-font-size); line-height: 1.35; }
.flare-list-row__subtitle { color: var(--flare-color-text-secondary); font-size: var(--flare-text-caption-font-size); line-height: 1.35; }
.flare-list-row__icon { --flare-row-icon-tone: var(--flare-color-text-secondary); color: var(--flare-row-icon-tone); }
.flare-list-row.is-success .flare-list-row__icon { --flare-row-icon-tone: var(--flare-color-success-text); }
.flare-list-row.is-warning .flare-list-row__icon { --flare-row-icon-tone: var(--flare-color-warning-text); }
.flare-list-row.is-danger .flare-list-row__icon { --flare-row-icon-tone: var(--flare-color-error-text); }
.flare-list-row__icon.is-filled { inline-size: var(--flare-size-icon-size-lg); block-size: var(--flare-size-icon-size-lg); border-radius: var(--flare-size-radius-full); color: var(--flare-color-bg-primary); background: var(--flare-row-icon-tone); }
.flare-list-row__trailing { display: flex; flex: 0 1 auto; flex-wrap: wrap; align-items: center; min-inline-size: 0; max-inline-size: 100%; gap: var(--flare-size-spacing-xs); color: var(--flare-color-text-primary); }
</style>
