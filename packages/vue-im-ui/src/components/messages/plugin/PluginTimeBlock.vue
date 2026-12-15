<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from "vue";
import {
  flarePluginCountdown,
  flarePluginTimeText,
  type FlarePluginStrings,
  type FlarePluginTimeBlock,
} from "../../../shared/contracts/plugin-ui";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { flareServerNowMs } from "../../../shared/server-clock";

// An instant or a range in the device's zone, optionally counting down to `atMs`: every second under an
// hour, every minute otherwise, and "closed" once it has passed (spec/plugin-view-vectors.json → time,
// countdown). `atMs` is the server's clock, so now is the server's too (spec/server-clock-vectors.json).
const props = defineProps<{
  block: FlarePluginTimeBlock;
  strings: FlarePluginStrings;
  formatTime?: (ms: number) => string;
}>();

const emit = defineEmits<{ ended: [] }>();
const { t } = useFlareI18nOptional();
const now = ref(flareServerNowMs());
const text = computed(() => {
  const { atMs, endMs } = props.block;
  if (!props.formatTime) return flarePluginTimeText(atMs, endMs, now.value, props.strings);
  return endMs == null
    ? props.formatTime(atMs)
    : `${props.formatTime(atMs)} – ${props.formatTime(endMs)}`;
});
const countdown = computed(() => {
  const { atMs, endMs, countdown } = props.block;
  if (!countdown) return null;
  if (endMs == null || endMs <= atMs) return flarePluginCountdown(atMs, now.value, props.strings);
  if (now.value >= endMs) return { text: t("pluginView.ended"), refreshMs: null };
  if (now.value >= atMs) return { text: t("pluginView.step.current"), refreshMs: endMs - now.value };
  const before = flarePluginCountdown(atMs, now.value, { ...props.strings, remaining: t("pluginView.startsIn") });
  return { text: before.text, refreshMs: Math.min(atMs - now.value, before.refreshMs ?? Infinity) };
});

let timer: ReturnType<typeof setTimeout> | undefined;
function schedule(): void {
  clearTimeout(timer);
  timer = undefined;
  const next = countdown.value?.refreshMs;
  if (next) timer = setTimeout(() => {
    now.value = flareServerNowMs();
    const { atMs, endMs } = props.block;
    if (endMs != null && endMs > atMs && now.value >= endMs) emit("ended");
    schedule();
  }, Math.min(next, 2_147_483_647));
}
watch(() => [props.block.atMs, props.block.endMs, props.block.countdown], () => { now.value = flareServerNowMs(); schedule(); }, { immediate: true });
onBeforeUnmount(() => clearTimeout(timer));
</script>

<template>
  <div class="flare-plugin-time">
    <span v-if="block.label" class="flare-plugin-time__label">{{ block.label }}</span>
    <span class="flare-plugin-time__text" data-time-text="true">{{ text }}</span>
    <span
      v-if="countdown"
      class="flare-plugin-time__countdown"
      :class="{ 'is-passed': countdown.refreshMs === null }"
      data-time-countdown="true"
    >{{ countdown.text }}</span>
  </div>
</template>

<style scoped>
.flare-plugin-time { display: flex; flex-wrap: wrap; align-items: baseline; column-gap: var(--flare-size-spacing-sm); row-gap: var(--flare-size-spacing-3xs); min-width: 0; font-size: var(--flare-size-font-size-md); }
.flare-plugin-time__label { color: var(--flare-color-text-secondary); }
.flare-plugin-time__text { color: var(--flare-color-text-primary); font-variant-numeric: tabular-nums; }
.flare-plugin-time__countdown { color: var(--flare-color-warning-text); font-variant-numeric: tabular-nums; }
.flare-plugin-time__countdown.is-passed { color: var(--flare-color-text-tertiary); }
</style>
