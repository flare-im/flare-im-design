<script setup lang="ts">
import { computed } from "vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { useClampedText } from "./useClampedText";
import { vMessageStatus } from "../message-motion";
import FlareTag from "../../general/FlareTag.vue";
import PluginFieldList from "./PluginFieldList.vue";
import { flarePluginStatusDraw } from "../../../shared/contracts/plugin-experience";
import { useFlarePluginWarnScope } from "./warnScope";
import type {
  FlarePluginDividerBlock,
  FlarePluginFieldsBlock,
  FlarePluginNoteBlock,
  FlarePluginProgressBlock,
  FlarePluginStatusBlock,
} from "../../../shared/contracts/plugin-ui";

// The blocks without state of their own: fields (label/value rows), status (a kit Tag), progress (a bar
// and value/total), divider and note (a tinted line in the *Text tone).
// `clamp` cuts a note at that many lines with an expand key (admin pages keep warnings short).
defineOptions({ inheritAttrs: false });
const props = defineProps<{ block: FlarePluginFieldsBlock | FlarePluginStatusBlock | FlarePluginProgressBlock | FlarePluginDividerBlock | FlarePluginNoteBlock; notePresentation?: "tinted" | "plain"; clamp?: number }>();
const pct = (n: number) => Math.min(100, Math.max(0, n));
const { t } = useFlareI18nOptional();
const cap = computed(() => (props.block.kind === "note" ? props.clamp : undefined));
const warnAt = useFlarePluginWarnScope();
const status = computed(() => (props.block.kind === "status" ? flarePluginStatusDraw(props.block, warnAt(`status:${props.block.label ?? ""}`)) : undefined));
/** R1: an info note explains (caption 12, text.secondary, no tinted strip); admin pages keep it tinted. */
const noteClass = computed(() => props.block.kind !== "note" ? "" : props.notePresentation === "plain" ? "is-plain" : props.block.tone === "info" && props.notePresentation !== "tinted" ? "is-caption" : `is-${props.block.tone ?? "neutral"}`);
const { el, expanded, lines, overflows, toggle } = useClampedText(cap, () => (props.block.kind === "note" ? props.block.text : ""));
</script>

<template>
  <PluginFieldList v-if="block.kind === 'fields'" v-bind="$attrs" :fields="block.fields" />
  <div v-else-if="block.kind === 'status' && status" v-message-status="block.text" v-bind="$attrs" class="flare-plugin-status">
    <span v-if="block.label" class="flare-plugin-status__label">{{ block.label }}</span>
    <FlareTag
      :label="status.unknown ? t('pluginView.unknownStatus') : block.text"
      :tone="status.tone"
      :data-status-tone="status.tone"
      :data-unknown="status.unknown ? 'true' : undefined"
      data-status-tag="true"
    />
  </div>
  <div v-else-if="block.kind === 'progress'" v-bind="$attrs" class="flare-plugin-progress">
    <div class="flare-plugin-progress__head">
      <span v-if="block.label" class="flare-plugin-progress__label">{{ block.label }}</span>
      <span class="flare-plugin-progress__value" data-progress-text="true">{{ block.value }}/{{ block.total }}</span>
    </div>
    <div
      class="flare-plugin-progress__track"
      role="progressbar"
      :aria-label="block.label"
      :aria-valuenow="block.value"
      aria-valuemin="0"
      :aria-valuemax="block.total"
      :aria-valuetext="`${block.value}/${block.total}`"
    >
      <span class="flare-plugin-progress__fill" :style="{ width: `${pct(block.percent)}%` }" data-progress-fill="true" />
    </div>
  </div>
  <hr v-else-if="block.kind === 'divider'" v-bind="$attrs" class="flare-plugin-divider" />
  <div v-else-if="block.kind === 'note' && cap" class="flare-plugin-note-clamp">
    <p
      ref="el"
      v-bind="$attrs"
      class="flare-plugin-note"
      :class="[noteClass, { 'is-clamped': !!lines }]"
      :style="{ '--flare-clamp-lines': String(cap) }"
      :data-note-tone="block.tone ?? 'neutral'"
    >{{ block.text }}</p>
    <button
      v-if="overflows"
      type="button"
      class="flare-plugin-note__toggle"
      :aria-expanded="expanded"
      data-note-toggle="true"
      @click="toggle"
    >
      {{ expanded ? t("plugin.admin.collapse") : t("plugin.admin.expand") }}
    </button>
  </div>
  <p v-else-if="block.kind === 'note'" v-bind="$attrs" class="flare-plugin-note" :class="noteClass" :data-note-tone="block.tone ?? 'neutral'">{{ block.text }}</p>
</template>

<style scoped>
.flare-plugin-status { display: flex; flex-wrap: wrap; align-items: center; gap: var(--flare-size-spacing-sm); min-width: 0; font-size: var(--flare-size-font-size-md); }
.flare-plugin-status__label { color: var(--flare-color-text-secondary); }
/* A status may explain why an action is unavailable. Keep its complete text;
   row badges elsewhere retain the Tag's compact single-line layout. */
.flare-plugin-status :deep(.flare-tag) { white-space: normal; }
.flare-plugin-status :deep(.flare-tag__label) { overflow: visible; overflow-wrap: anywhere; }
.flare-plugin-progress { display: grid; gap: var(--flare-size-spacing-xs); min-width: 0; font-size: var(--flare-size-font-size-md); }
.flare-plugin-progress__head { display: flex; justify-content: space-between; gap: var(--flare-size-spacing-sm); }
.flare-plugin-progress__label { color: var(--flare-color-text-secondary); }
.flare-plugin-progress__value { color: var(--flare-color-text-primary); font-variant-numeric: tabular-nums; }
.flare-plugin-progress__track { height: var(--flare-size-spacing-2xs); overflow: hidden; border-radius: var(--flare-size-radius-full); background: var(--flare-color-bg-tertiary); }
.flare-plugin-progress__fill { display: block; height: 100%; border-radius: inherit; background: var(--flare-color-primary); transition: width var(--flare-component-motion-fast); }
.flare-plugin-divider { width: 100%; margin: 0; border: 0; border-top: 1px solid var(--flare-color-border-secondary); }
.flare-plugin-note {
  margin: 0;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
  border-radius: var(--flare-size-radius-md);
  font-size: var(--flare-size-font-size-md);
  overflow-wrap: anywhere;
  color: var(--flare-plugin-note-ink);
  background: var(--flare-plugin-note-surface);
}
.flare-plugin-note-clamp { display: grid; justify-items: start; gap: var(--flare-size-spacing-3xs); min-width: 0; }
.flare-plugin-note-clamp > .flare-plugin-note { max-width: 100%; box-sizing: border-box; }
.flare-plugin-note.is-clamped { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: var(--flare-clamp-lines); line-clamp: var(--flare-clamp-lines); overflow: hidden; }
.flare-plugin-note__toggle {
  position: relative;
  padding: 0;
  border: 0;
  background: none;
  font: inherit;
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-primary-text);
  cursor: pointer;
}
.flare-plugin-note__toggle::after { content: ""; position: absolute; inset: calc(var(--flare-size-spacing-md) * -1) calc(var(--flare-size-spacing-sm) * -1); }
.flare-plugin-note__toggle:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-plugin-note.is-neutral { --flare-plugin-note-ink: var(--flare-color-text-secondary); --flare-plugin-note-surface: var(--flare-color-bg-tertiary); }
.flare-plugin-note.is-info { --flare-plugin-note-ink: var(--flare-color-info-text); --flare-plugin-note-surface: color-mix(in srgb, var(--flare-color-info) 6%, var(--flare-color-bg-primary)); }
.flare-plugin-note.is-success { --flare-plugin-note-ink: var(--flare-color-success-text); --flare-plugin-note-surface: color-mix(in srgb, var(--flare-color-success) 6%, var(--flare-color-bg-primary)); }
.flare-plugin-note.is-warning { --flare-plugin-note-ink: var(--flare-color-warning-text); --flare-plugin-note-surface: color-mix(in srgb, var(--flare-color-warning) 6%, var(--flare-color-bg-primary)); }
.flare-plugin-note.is-danger { --flare-plugin-note-ink: var(--flare-color-error-text); --flare-plugin-note-surface: color-mix(in srgb, var(--flare-color-error) 6%, var(--flare-color-bg-primary)); }
.flare-plugin-note.is-plain { padding: 0; border-radius: 0; color: var(--flare-color-text-secondary); background: none; }
.flare-plugin-note.is-caption { padding: 0; border-radius: 0; font-size: var(--flare-size-font-size-sm); line-height: var(--flare-size-line-height-normal); color: var(--flare-color-text-secondary); background: none; }
@media (prefers-reduced-motion: reduce) {
  .flare-plugin-progress__fill { transition: none; }
}
@media (forced-colors: active) {
  .flare-plugin-note { border: 1px solid CanvasText; }
}
</style>
