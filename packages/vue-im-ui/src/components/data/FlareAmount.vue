<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from "vue";
import { flarePluginMoneyFormatted, flarePluginMoneyText } from "../../shared/contracts/plugin-ui-format";
import { useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import FlareButton from "../general/FlareButton.vue";

const props = withDefaults(defineProps<{
  minor?: string;
  currency?: string;
  scale?: number;
  /** Use a literal for a masked amount or a value already formatted by its owner. */
  value?: string;
  size?: "body" | "hero";
}>(), { scale: 0, size: "body" });
const locale = useFlareLocaleOptional();
const full = computed(() => {
  if (props.value !== undefined) return props.value.replace(/^-/, "−");
  if (props.minor === undefined) return "";
  const value = flarePluginMoneyText(props.minor, props.scale);
  return flarePluginMoneyFormatted(value, { kind: "money", minor: props.minor, currency: props.currency, scale: props.scale }).replace(/^-/, "−");
});
const compact = computed(() => {
  if (props.minor === undefined || props.value !== undefined) return "";
  const amount = Number(flarePluginMoneyText(props.minor, props.scale));
  if (!Number.isFinite(amount)) return "";
  const format = new Intl.NumberFormat(locale.value, { maximumFractionDigits: 1 });
  const sign = amount < 0 ? "−" : props.minor.startsWith("+") ? "+" : "";
  const magnitude = Math.abs(amount);
  const abbreviated = locale.value.startsWith("zh") && magnitude >= 10000
    ? magnitude >= 1e8 ? `${format.format(magnitude / 1e8)}亿` : `${format.format(magnitude / 1e4)}万`
    : new Intl.NumberFormat(locale.value, { notation: "compact", maximumFractionDigits: 1 }).format(magnitude);
  const currencyExample = props.currency ? flarePluginMoneyFormatted("0", { kind: "money", minor: "0", currency: props.currency, scale: 0 }) : "0";
  return `${sign}${currencyExample.replace("0", abbreviated)}`;
});
const root = ref<HTMLElement>();
const regular = ref<HTMLElement>();
const body = ref<HTMLElement>();
const fit = ref<"normal" | "body" | "compact">("normal");
const expanded = ref(false);
let observer: ResizeObserver | undefined;
function measure() {
  if (!root.value || !regular.value || !body.value) return;
  const width = root.value.clientWidth;
  fit.value = regular.value.offsetWidth <= width ? "normal" : body.value.offsetWidth <= width || !compact.value ? "body" : "compact";
  if (fit.value !== "compact") expanded.value = false;
}
onMounted(() => {
  if (typeof ResizeObserver === "undefined") return;
  observer = new ResizeObserver(measure);
  for (const el of [root.value, regular.value, body.value]) if (el) observer.observe(el);
});
onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <span ref="root" class="flare-amount" :class="{ 'is-hero': size === 'hero' }" :data-fit="fit">
    <span class="flare-amount__measurement" aria-hidden="true">
      <span ref="regular" class="flare-amount__measure">{{ full }}</span>
      <span ref="body" class="flare-amount__measure is-body">{{ full }}</span>
    </span>
    <FlareButton v-if="fit === 'compact'" class="flare-amount__toggle" variant="text" appearance="text"
      :aria-label="full" :aria-expanded="expanded" :title="full" @click="expanded = !expanded">{{ compact }}</FlareButton>
    <span v-if="fit !== 'compact' || expanded" class="flare-amount__value" :class="{ 'is-body': fit !== 'normal' }"
      :tabindex="expanded ? 0 : undefined">{{ full }}</span>
  </span>
</template>

<style scoped>
.flare-amount { --flare-amount-body-size: var(--flare-size-font-size-lg); display: block; min-inline-size: 0; max-inline-size: 100%; font-variant-numeric: tabular-nums; white-space: nowrap; overflow-wrap: normal; }
.flare-amount.is-hero { font-size: var(--flare-size-component-amount-hero-font-size); font-weight: var(--flare-size-font-weight-bold); line-height: var(--flare-size-line-height-snug); }
.flare-amount__value { display: block; overflow-x: auto; }
/* Keep the full value's preferred width for flex wrapping, including after compaction. */
.flare-amount__measurement { display: block; block-size: 0; overflow: clip; visibility: hidden; pointer-events: none; }
.flare-amount__measure { display: block; inline-size: max-content; }
.flare-amount__value.is-body, .flare-amount__measure.is-body { font-size: var(--flare-amount-body-size); }
.flare-amount__toggle { max-inline-size: 100%; font: inherit; font-size: var(--flare-amount-body-size); color: inherit; }
.flare-amount__toggle:focus-visible { outline-offset: -2px; }
</style>
