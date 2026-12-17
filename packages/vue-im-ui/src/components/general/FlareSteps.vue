<script setup lang="ts">
/**
 * Where a person is in a fixed sequence: inspect, upload, verify, refresh. Steps before `current`
 * are done, `current` is in progress (or failed / waiting per `status`), the rest are still to come.
 * It shows progress; it does not navigate. Each step's state is spoken as words, not only drawn,
 * and the current step carries `aria-current="step"`.
 */
import { computed } from "vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareIcon from "./FlareIcon.vue";

export interface FlareStepItem {
  title: string;
  description?: string;
}
export type FlareStepStatus = "wait" | "process" | "finish" | "error";

const props = withDefaults(
  defineProps<{
    items: readonly FlareStepItem[];
    /** Index of the current step, from 0. `items.length` marks every step done. */
    current: number;
    /** State of the current step. */
    status?: "process" | "error" | "wait";
    /** The bar variant always uses equal horizontal segments with labels below. */
    variant?: "default" | "bar";
    orientation?: "horizontal" | "vertical";
    compact?: boolean;
    /** Accessible name of the list. */
    label?: string;
  }>(),
  { status: "process", variant: "default", orientation: "horizontal", label: undefined },
);
defineSlots<{
  /** Extra content under a step's title (progress, a hint); drawn for every step that fills it. */
  content?: (scope: { index: number; item: FlareStepItem; status: FlareStepStatus }) => unknown;
}>();
const { t } = useFlareI18nOptional();
const states = computed<FlareStepStatus[]>(() =>
  props.items.map((_, index) => (index < props.current ? "finish" : index === props.current ? props.status : "wait")),
);
</script>

<template>
  <ol class="flare-steps" :class="variant === 'bar' ? 'flare-steps--bar' : [`flare-steps--${orientation}`, { 'is-compact': compact }]" :aria-label="label">
    <li
      v-for="(item, index) in items"
      :key="index"
      class="flare-steps__item"
      :class="`is-${states[index]}`"
      :aria-current="index === current ? 'step' : undefined"
    >
      <span v-if="variant !== 'bar'" class="flare-steps__marker" aria-hidden="true">
        <FlareIcon v-if="states[index] === 'finish'" name="check" :size="14" />
        <FlareIcon v-else-if="states[index] === 'error'" name="close" :size="14" />
        <span v-else>{{ index + 1 }}</span>
      </span>
      <span class="flare-steps__text">
        <span class="flare-steps__title">{{ item.title }}<span class="flare-steps__state">{{ t(`steps.status.${states[index]}`) }}</span></span>
        <span v-if="item.description" class="flare-steps__desc">{{ item.description }}</span>
        <slot name="content" :index="index" :item="item" :status="states[index]" />
      </span>
    </li>
  </ol>
</template>

<style scoped>
.flare-steps {
  display: flex;
  gap: var(--flare-size-spacing-md);
  margin: 0;
  padding: 0;
  list-style: none;
  min-width: 0;
}
.flare-steps--vertical { flex-direction: column; gap: var(--flare-size-spacing-sm); }
.flare-steps.is-compact { gap: var(--flare-size-spacing-xs); }
.flare-steps.is-compact .flare-steps__item { gap: var(--flare-size-spacing-xs); }
.flare-steps.is-compact .flare-steps__item::after { min-inline-size: var(--flare-size-spacing-xs); }
.flare-steps.is-compact .flare-steps__title { font-size: var(--flare-text-caption-font-size); }
.flare-steps__item {
  position: relative;
  display: flex;
  flex: 1 1 0;
  align-items: flex-start;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
  color: var(--flare-color-text-tertiary);
}
.flare-steps--vertical .flare-steps__item { flex: none; }
/* The connector after each step but the last; done steps draw it in the brand colour. */
.flare-steps--horizontal .flare-steps__item:not(:last-child)::after {
  content: "";
  flex: 1 1 auto;
  align-self: center;
  min-width: var(--flare-size-spacing-md);
  height: 1px;
  background: var(--flare-color-border-primary);
}
.flare-steps--horizontal .flare-steps__item.is-finish:not(:last-child)::after { background: var(--flare-color-primary); }
.flare-steps__marker {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-icon-size-lg);
  height: var(--flare-size-icon-size-lg);
  border: 1.5px solid var(--flare-color-border-hover);
  border-radius: var(--flare-size-radius-full);
  font-size: var(--flare-text-caption-font-size);
  font-variant-numeric: tabular-nums;
}
.is-process .flare-steps__marker { border-color: var(--flare-color-primary); background: var(--flare-color-primary); color: #fff; }
.is-finish .flare-steps__marker { border-color: var(--flare-color-primary); color: var(--flare-color-primary-text); }
.is-error .flare-steps__marker { border-color: var(--flare-color-error); color: var(--flare-color-error-text); }
.flare-steps__text { display: flex; flex-direction: column; gap: var(--flare-size-spacing-3xs); min-width: 0; }
.flare-steps__title {
  font-size: var(--flare-text-body-font-size);
  line-height: var(--flare-text-body-line-height);
  overflow-wrap: anywhere;
}
.is-process .flare-steps__title,
.is-finish .flare-steps__title { color: var(--flare-color-text-primary); }
.is-process .flare-steps__title { font-weight: var(--flare-size-font-weight-medium); }
.is-error .flare-steps__title { color: var(--flare-color-error-text); }
.flare-steps--bar { gap: var(--flare-size-spacing-2xs); }
.flare-steps--bar .flare-steps__item {
  display: block;
  border-block-start: 3px solid var(--flare-color-border-primary);
  padding-block-start: var(--flare-size-spacing-sm);
  text-align: center;
  color: var(--flare-color-text-secondary);
}
.flare-steps--bar .is-finish,
.flare-steps--bar .is-process { border-color: var(--flare-color-primary); }
.flare-steps--bar .is-error { border-color: var(--flare-color-error); }
.flare-steps--bar .flare-steps__title {
  font-size: var(--flare-size-font-size-md);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-steps--bar .is-finish .flare-steps__title { color: inherit; }
.flare-steps--bar .is-process .flare-steps__title {
  color: var(--flare-color-primary-text);
  font-weight: var(--flare-size-font-weight-semibold);
}
.flare-steps__desc { font-size: var(--flare-text-caption-font-size); color: var(--flare-color-text-secondary); overflow-wrap: anywhere; }
/* Spoken, not shown: the colour and the mark already say it on screen. */
.flare-steps__state {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
  white-space: nowrap;
}
</style>
