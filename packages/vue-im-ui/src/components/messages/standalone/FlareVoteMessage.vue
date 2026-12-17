<script setup lang="ts">
import { getCurrentInstance } from "vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import MsgIcon from "./MsgIcon.vue";
export interface FlareVoteOption { text: string; pct?: number | null }
// Presentational — emits `select` with the chosen option + index; the host casts
// the actual vote.
withDefaults(
  defineProps<{ title?: string; options?: FlareVoteOption[]; total?: string; readOnly?: boolean }>(),
  { title: "vote", options: () => [], total: "", readOnly: false },
);
const { t } = useFlareI18nOptional();
const instance = getCurrentInstance();
const emit = defineEmits<{
  (e: "select", option: FlareVoteOption, index: number): void;
  (e: "openDetails"): void;
}>();
function percent(value: number | null | undefined) {
  return typeof value === "number" && Number.isFinite(value) ? Math.min(100, Math.max(0, value)) : null;
}
</script>
<template>
  <div class="fm-vote">
    <header class="vote-heading">
      <span><MsgIcon name="poll" size="sm" />{{ t("business.vote") }}</span>
      <button v-if="instance?.vnode.props?.onOpenDetails" class="vote-detail" type="button" @click="emit('openDetails')">
        {{ t("business.voteDetails") }} <MsgIcon name="chevronRight" size="sm" />
      </button>
      <small v-else-if="readOnly">{{ t("business.voteReadOnly") }}</small>
    </header>
    <div class="vt">{{ title }}</div>
    <div v-if="total" class="total">{{ total }}</div>
    <component :is="readOnly ? 'div' : 'button'" v-for="(o, i) in options" :key="i" class="opt"
      :type="readOnly ? undefined : 'button'" @click="!readOnly && emit('select', o, i)">
      <div v-if="percent(o.pct) !== null" class="bar" :style="{ width: percent(o.pct) + '%' }" aria-hidden="true" />
      <span v-if="percent(o.pct) === null" class="vote-radio" aria-hidden="true" />
      <span class="t">{{ o.text }}</span><span v-if="percent(o.pct) !== null" class="p">{{ percent(o.pct) }}%</span>
    </component>
  </div>
</template>
<style scoped>
.fm-vote { display: flex; flex-direction: column; gap: var(--flare-size-spacing-sm); min-width: 0; width: 100%; color: inherit; }
.vote-heading, .vote-heading > span { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); }
.vote-heading { justify-content: space-between; color: var(--flare-color-primary-text); }
.vote-detail { display: inline-flex; align-items: center; gap: 2px; color: inherit; padding: 0; border: 0; background: transparent; cursor: pointer; }
.vote-heading small { color: var(--flare-color-text-secondary); }
.vote-radio { width: 12px; height: 12px; flex: none; border: 1px solid var(--flare-color-text-tertiary); border-radius: 50%; }
div.opt { min-height: 32px; }
.vt { display: flex; align-items: center; gap: 6px; font-weight: 600; font-size: var(--flare-size-font-size-lg); overflow-wrap: anywhere; }
.opt { position: relative; display: flex; gap: var(--flare-size-spacing-sm); align-items: center; min-height: 48px; padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm); border: none; border-radius: var(--flare-size-radius-md); background: color-mix(in srgb, currentColor 8%, transparent); color: inherit; overflow: hidden; text-align: left; }
button.opt { cursor: pointer; }
button.opt:focus-visible { outline: 2px solid currentColor; outline-offset: 2px; }
.bar { position: absolute; left: 0; top: 0; bottom: 0; background: color-mix(in srgb, var(--flare-color-primary) 16%, transparent); }
.t { position: relative; flex: 1; min-width: 0; font-size: var(--flare-size-font-size-md); overflow-wrap: anywhere; }
.p { position: relative; flex: none; font-size: var(--flare-size-font-size-sm); font-variant-numeric: tabular-nums; }
.total { font-size: var(--flare-size-font-size-sm); opacity: 0.8; }
</style>
