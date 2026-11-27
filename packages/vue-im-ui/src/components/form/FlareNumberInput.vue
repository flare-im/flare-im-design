<script setup lang="ts">
/**
 * A number typed into a field: weights, ports, sizes, sort orders. The person types freely; the
 * value is read, rounded to `precision` and kept between `min` and `max` when the field is left or
 * Enter is pressed. ArrowUp / ArrowDown step by `step` (PageUp / PageDown by ten steps). An empty
 * field is `null`. The input is a WAI-ARIA spinbutton carrying its value and bounds.
 * Stepper is the compact −/+ control for small counts; this is the form field.
 */
import { computed, ref, watch } from "vue";
import type { FlareControlSize } from "../../shared/contracts";
import { useFlareConfig } from "../../shared/useFlareConfig";
import { useFlareFormControl } from "../../shared/useFlareFormField";

const props = withDefaults(
  defineProps<{
    min?: number;
    max?: number;
    step?: number;
    /** Decimal places kept; omitted keeps what is typed. 0 is a whole number. */
    precision?: number;
    placeholder?: string;
    disabled?: boolean;
    /** Show the value but refuse edits and steps. */
    readonly?: boolean;
    /** Falls back to the global config size when omitted. */
    size?: FlareControlSize;
    /** Input id; inside FlareFormField the field's id is used when omitted. */
    id?: string;
    /** Accessible name when no field label names the input. */
    ariaLabel?: string;
    /** Ids of the text describing this input; inside FlareFormField its hint / error when omitted. */
    ariaDescribedby?: string;
    /** Marks the input invalid; inside FlareFormField also set by its error. */
    invalid?: boolean;
  }>(),
  { min: Number.NEGATIVE_INFINITY, max: Number.POSITIVE_INFINITY, step: 1, placeholder: "", disabled: false, readonly: false, invalid: false },
);
const value = defineModel<number | null>({ default: null });
const emit = defineEmits<{ (e: "change", value: number | null): void }>();

const config = useFlareConfig();
const control = useFlareFormControl(props);
const rsize = computed(() => props.size ?? config.size.value);
const accessibleName = computed(() => props.ariaLabel || (control.value.labelId ? undefined : props.placeholder || undefined));

function format(n: number | null): string {
  if (n === null || !Number.isFinite(n)) return "";
  return props.precision === undefined ? String(n) : n.toFixed(props.precision);
}
function normalize(n: number): number {
  const clamped = Math.min(props.max, Math.max(props.min, n));
  return props.precision === undefined ? clamped : Number(clamped.toFixed(props.precision));
}
const text = ref(format(value.value));
watch(value, (next) => {
  // Keep what the person is typing unless the model moved somewhere else.
  if (Number(text.value) !== next || text.value.trim() === "") text.value = format(next);
});

function set(next: number | null): void {
  text.value = format(next);
  if (next === value.value) return;
  value.value = next;
  emit("change", next);
}
function commit(): void {
  if (props.readonly || props.disabled) return;
  const raw = text.value.trim();
  if (raw === "") return set(null);
  const n = Number(raw);
  // An entry that is not a number goes back to the last good value.
  set(Number.isFinite(n) ? normalize(n) : value.value);
}
function stepBy(times: number): void {
  if (props.readonly || props.disabled) return;
  const typed = Number(text.value.trim());
  const base = text.value.trim() !== "" && Number.isFinite(typed) ? typed : value.value ?? (Number.isFinite(props.min) ? props.min : 0);
  // Round the sum so 0.1 + 0.2 reads 0.3, not 0.30000000000000004.
  const digits = props.precision ?? Math.max(decimals(base), decimals(props.step));
  set(normalize(Number((base + props.step * times).toFixed(digits))));
}
function decimals(n: number): number {
  const s = String(n);
  return s.includes(".") ? s.split(".")[1].length : 0;
}
function onKeydown(e: KeyboardEvent): void {
  const steps: Record<string, number> = { ArrowUp: 1, ArrowDown: -1, PageUp: 10, PageDown: -10 };
  if (e.key in steps) {
    e.preventDefault();
    stepBy(steps[e.key]);
  } else if (e.key === "Enter") commit();
}
</script>

<template>
  <div class="flare-number-input" :class="[`flare-number-input--${rsize}`, { 'is-disabled': disabled, 'is-readonly': readonly, 'is-invalid': Boolean(control.invalid) }]">
    <input
      v-model="text"
      class="flare-number-input__el"
      type="text"
      role="spinbutton"
      :inputmode="precision === 0 ? 'numeric' : 'decimal'"
      :id="control.id"
      :placeholder="placeholder"
      :aria-label="accessibleName"
      :aria-describedby="control.describedBy"
      :aria-invalid="control.invalid || undefined"
      :aria-required="control.required || undefined"
      :aria-valuenow="value ?? undefined"
      :aria-valuemin="Number.isFinite(min) ? min : undefined"
      :aria-valuemax="Number.isFinite(max) ? max : undefined"
      :disabled="disabled"
      :readonly="readonly || undefined"
      autocomplete="off"
      @keydown="onKeydown"
      @blur="commit"
    />
    <span v-if="$slots.suffix" class="flare-number-input__suffix" aria-hidden="true"><slot name="suffix" /></span>
  </div>
</template>

<style scoped>
.flare-number-input {
  box-sizing: border-box;
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  width: 100%;
  min-width: 0;
  min-height: var(--flare-size-layout-control-height-md);
  padding: 0 var(--flare-size-spacing-md);
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-secondary);
  transition: border-color var(--flare-transition-fast), box-shadow var(--flare-transition-fast);
}
.flare-number-input--sm { min-height: var(--flare-size-layout-control-height-sm); padding: 0 var(--flare-size-spacing-sm); }
.flare-number-input--lg { min-height: var(--flare-size-layout-control-height-lg); }
.flare-number-input:focus-within { border-color: var(--flare-color-border-selected); box-shadow: 0 0 0 2px var(--flare-color-focus-ring); }
.flare-number-input.is-invalid,
.flare-number-input.is-invalid:focus-within { border-color: var(--flare-color-error); }
.flare-number-input.is-readonly { background: var(--flare-color-bg-tertiary); }
.flare-number-input.is-disabled { opacity: var(--flare-opacity-disabled); }
.flare-number-input__el {
  flex: 1;
  min-width: 0;
  width: 100%;
  border: none;
  outline: none;
  background: none;
  font: inherit;
  font-size: var(--flare-size-font-size-lg);
  font-variant-numeric: tabular-nums;
  color: var(--flare-color-text-primary);
}
.flare-number-input--sm .flare-number-input__el { font-size: var(--flare-size-font-size-sm); }
.flare-number-input__suffix { flex: none; color: var(--flare-color-text-secondary); }
@media (pointer: coarse) {
  .flare-number-input:not(.flare-number-input--lg) { min-height: var(--flare-size-layout-touch-target-min); }
}
</style>
