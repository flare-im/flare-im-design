<script setup lang="ts">
import { computed, nextTick, watch } from "vue";
import { useAuthShell } from "../../shared/auth-shell";
import { useFlareConfig } from "../../shared/useFlareConfig";
import type { FlareControlSize } from "../../shared/contracts";
import { resolveFlareMessage } from "../../shared/i18n/messages";
import { useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareFormControl } from "../../shared/useFlareFormField";
import { ref, onMounted } from "vue";
import FlareIcon from "./FlareIcon.vue";
const props = withDefaults(
  defineProps<{
    /** Controlled value. Optional so a host state field that is momentarily unset still type-checks; Select models the same way. */
    modelValue?: string;
    placeholder?: string;
    /** Native text-entry semantics; secure always takes precedence. */
    type?: "text" | "email" | "tel" | "url" | "search";
    /** Control height, matching Button / Select. Falls back to the provider size. */
    size?: FlareControlSize;
    multiline?: boolean;
    maxLength?: number;
    /** Keep the length limit without showing a counter, as on account and password fields. */
    showCount?: boolean;
    disabled?: boolean;
    clearable?: boolean;
    /** Mask the value (password entry). Ignored when `multiline`. */
    secure?: boolean;
    /** Uncontrolled secure entry. The value stays in the DOM and no model update is emitted. */
    privateEntry?: boolean;
    /** A secure input the person can unmask: the field draws the reveal key itself, named by the kit. */
    revealable?: boolean;
    autofocus?: boolean;
    /** Control id; inside FlareFormField the field's id is used when omitted. */
    id?: string;
    /** Accessible name when no visible label points here; falls back to `placeholder` outside a labelled FlareFormField. */
    ariaLabel?: string;
    /** Ids of the text describing this input; inside FlareFormField its hint / error when omitted. */
    ariaDescribedby?: string;
    /** Autofill hint for the browser / password manager (e.g. "username", "current-password", "url"). */
    autocomplete?: string;
    autocapitalize?: "none" | "off" | "on" | "sentences" | "words" | "characters";
    tabular?: boolean;
    /** On-screen-keyboard hint. */
    enterkeyhint?: "enter" | "done" | "go" | "next" | "previous" | "search" | "send";
    inputmode?: "text" | "none" | "search" | "url" | "numeric" | "tel" | "email" | "decimal";
    /** Form control name. */
    name?: string;
    /** Enable spellcheck; identifiers and URLs should keep it off. */
    spellcheck?: boolean;
    /** Marks the control invalid for assistive technology; inside FlareFormField also set by its error. */
    invalid?: boolean;
    /** Draw the value in the platform's monospaced face (codes, identifiers); the field's geometry does not change. */
    monospace?: boolean;
    /** Show and select the value but refuse edits; the clear key is hidden. */
    readonly?: boolean;
    /**
     * The unit `maxLength` and the counter count in. `utf16` (default): UTF-16 code units, enforced by the native
     * `maxlength`. `codepoint`: Unicode code points. `grapheme`: user-perceived characters (Intl.Segmenter), so an
     * emoji or a combined character counts once. The last two count and cut the value themselves.
     */
    countBy?: "utf16" | "codepoint" | "grapheme";
    /** Validation tone of the field outline; `error` also marks the control invalid. */
    status?: "success" | "warning" | "error";
    /** Native `required` (browser form validation) plus `aria-required`; a required FlareFormField sets only `aria-required`. */
    required?: boolean;
    /** Multi-line only: grow with the content between these row counts. */
    autosize?: { minRows?: number; maxRows?: number };
  }>(),
  { modelValue: "", placeholder: "", type: "text", multiline: false, disabled: false, clearable: false, secure: false, revealable: false, autofocus: false, spellcheck: false, monospace: false, showCount: true, readonly: false, countBy: "utf16", required: false },
);
const emit = defineEmits<{
  (e: "update:modelValue", v: string): void;
  (e: "submit"): void;
  (e: "clear"): void;
  (e: "focus"): void;
  (e: "blur"): void;
}>();
const auth = useAuthShell();
const config = useFlareConfig();
const control = useFlareFormControl({
  get id() { return props.id; },
  get ariaDescribedby() { return props.ariaDescribedby; },
  get invalid() { return props.invalid || props.status === "error"; },
});
const isRequired = computed(() => props.required || control.value.required);
const rsize = computed(() => props.size ?? config.size.value);
// A labelled field names the input; the placeholder is only the fallback name.
const accessibleName = computed(() => props.ariaLabel || (control.value.labelId ? undefined : props.placeholder || undefined));
const locale = useFlareLocaleOptional();
const t = (key: string) => resolveFlareMessage(locale.value, key);
const input = ref<HTMLInputElement | HTMLTextAreaElement | null>(null);
// Unmasking is the person's own, momentary choice: it belongs to the field and is never reported or stored.
const revealed = ref(false);
watch([() => props.disabled, () => props.modelValue], ([disabled, value]) => {
  if (disabled || !value) revealed.value = false;
});
const masked = computed(() => props.secure && !(props.revealable && revealed.value));
const showsReveal = computed(() => props.secure && props.revealable && !props.multiline && !props.disabled);
onMounted(() => {
  if (props.autofocus && !props.disabled) input.value?.focus();
  resize();
});
// Intl.Segmenter is in every browser the kit supports; the code-unit fallback only covers older runtimes.
const segmenter = typeof Intl !== "undefined" && "Segmenter" in Intl ? new Intl.Segmenter(undefined, { granularity: "grapheme" }) : null;
function graphemes(v: string): string[] {
  return segmenter ? Array.from(segmenter.segment(v), (part) => part.segment) : Array.from(v);
}
/** The value split into the counted units; utf16 keeps the string's own indexing. */
function units(v: string): string[] {
  return props.countBy === "grapheme" ? graphemes(v) : Array.from(v);
}
const length = computed(() => (props.countBy === "utf16" ? props.modelValue.length : units(props.modelValue).length));
function limit(v: string): string {
  if (props.maxLength == null) return v;
  if (props.countBy === "utf16") return v.length > props.maxLength ? v.slice(0, props.maxLength) : v;
  const parts = units(v);
  return parts.length > props.maxLength ? parts.slice(0, props.maxLength).join("") : v;
}
// A multi-line field with `autosize` grows to its content between minRows and maxRows, then scrolls.
function resize(): void {
  const el = input.value;
  if (!props.multiline || !props.autosize || typeof HTMLTextAreaElement === "undefined" || !(el instanceof HTMLTextAreaElement)) return;
  const style = getComputedStyle(el);
  const line = parseFloat(style.lineHeight) || parseFloat(style.fontSize) * 1.5 || 20;
  const pad = (parseFloat(style.paddingTop) || 0) + (parseFloat(style.paddingBottom) || 0);
  const min = (props.autosize.minRows ?? 1) * line + pad;
  const max = props.autosize.maxRows ? props.autosize.maxRows * line + pad : Number.POSITIVE_INFINITY;
  el.style.height = "auto";
  const next = Math.min(max, Math.max(min, el.scrollHeight));
  el.style.height = `${next}px`;
  el.style.overflowY = el.scrollHeight > max ? "auto" : "hidden";
}
watch(() => props.modelValue, () => { void nextTick(resize); });
function submit(event: KeyboardEvent) {
  if (props.disabled || event.isComposing || event.keyCode === 229) return;
  // Auth owns Enter traversal. Do not also trigger the browser's implicit form submission.
  if (auth) event.preventDefault();
  emit("submit");
}
function onInput(e: Event) {
  if (props.privateEntry && props.secure && !props.multiline) return;
  const el = e.target as HTMLInputElement | HTMLTextAreaElement;
  const v = limit(el.value);
  // A truncated entry leaves the model where it was, so repaint the element ourselves.
  if (v !== el.value) el.value = v;
  emit("update:modelValue", v);
}
</script>

<template>
  <div class="flare-input" :class="`flare-input--${rsize}`">
    <div class="flare-input__field" :class="{ 'is-single-line': !multiline, 'is-disabled': disabled, 'has-prefix': Boolean($slots.prefix), 'has-action': Boolean($slots.action), 'has-code-action': auth && autocomplete === 'one-time-code' && Boolean($slots.action), 'is-monospace': monospace, 'is-tabular': tabular, 'is-invalid': Boolean(control.invalid), 'is-readonly': readonly, [`is-${status}`]: Boolean(status) && status !== 'error', 'is-autosize': multiline && Boolean(autosize) }">
      <span v-if="$slots.prefix" class="flare-input__prefix" aria-hidden="true"><slot name="prefix" /></span>
      <textarea
        v-if="multiline"
        ref="input"
        class="flare-input__el"
        :rows="autosize?.minRows ?? 3"
        :id="control.id"
        :name="name"
        :value="modelValue"
        :placeholder="placeholder"
        :aria-label="accessibleName"
        :aria-describedby="control.describedBy"
        :aria-invalid="control.invalid || undefined"
        :aria-required="isRequired || undefined"
        :required="required || undefined"
        :readonly="readonly || undefined"
        :autocomplete="autocomplete"
        :autocapitalize="autocapitalize"
        :inputmode="inputmode"
        :enterkeyhint="enterkeyhint"
        :spellcheck="spellcheck"
        :disabled="disabled"
        :maxlength="countBy === 'utf16' ? maxLength : undefined"
        @input="onInput"
        @focus="emit('focus')"
        @blur="emit('blur')"
      />
      <input
        v-else
        ref="input"
        class="flare-input__el"
        :type="secure ? (masked ? 'password' : 'text') : type"
        :id="control.id"
        :name="name"
        v-bind="privateEntry && secure ? {} : { value: modelValue }"
        :placeholder="placeholder"
        :aria-label="accessibleName"
        :aria-describedby="control.describedBy"
        :aria-invalid="control.invalid || undefined"
        :aria-required="isRequired || undefined"
        :required="required || undefined"
        :readonly="readonly || undefined"
        :autocomplete="autocomplete"
        :autocapitalize="autocapitalize"
        :inputmode="inputmode"
        :enterkeyhint="enterkeyhint"
        :spellcheck="spellcheck"
        :disabled="disabled"
        :maxlength="countBy === 'utf16' ? maxLength : undefined"
        @input="onInput"
        @keydown.enter="submit"
        @focus="emit('focus')"
        @blur="emit('blur')"
      />
      <!-- A unit after the value (a money input's currency, §5.5); the control's name carries it for readers. -->
      <span v-if="$slots.suffix" class="flare-input__suffix" aria-hidden="true"><slot name="suffix" /></span>
      <span v-if="$slots.action" class="flare-input__action"><slot name="action" /></span>
      <button
        type="button"
        :aria-label="t('input.clear')"
        v-if="clearable && modelValue && !disabled && !readonly"
        class="flare-input__clear"
        @click="emit('update:modelValue', ''); emit('clear')"
      ><FlareIcon name="close" :size="16" /></button>
      <button
        type="button"
        v-if="showsReveal"
        class="flare-input__reveal"
        :aria-label="revealed ? t('input.hide') : t('input.reveal')"
        :aria-pressed="revealed"
        @click="revealed = !revealed"
      ><FlareIcon :name="revealed ? 'eye-off' : 'eye'" :size="auth ? 20 : 16" /></button>
    </div>
    <div v-if="maxLength != null && showCount" class="flare-input__count">
      {{ length }}/{{ maxLength }}
    </div>
  </div>
</template>

<style scoped>
.flare-input { width: 100%; min-width: 0; }
.flare-input--sm .flare-input__field { min-height: var(--flare-size-layout-control-height-sm); padding: 2px var(--flare-size-spacing-sm); }
.flare-input--lg .flare-input__field { min-height: var(--flare-size-layout-control-height-lg); }
.flare-input--sm .flare-input__el { font-size: var(--flare-size-font-size-sm); }
.flare-input__prefix {
  display: grid;
  flex: none;
  place-items: center;
  color: var(--flare-color-text-tertiary);
}
.flare-input__field {
  box-sizing: border-box;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  min-height: var(--flare-size-layout-control-height-md);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-md);
  /* radius-lg (10px), matching Textarea/Select/SearchBar here and the field box
     on the other three platforms. */
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-secondary);
  border: 1px solid var(--flare-color-border-primary);
  transition:
    border-color var(--flare-transition-fast),
    box-shadow var(--flare-transition-fast);
}
.flare-input__field:focus-within {
  border-color: var(--flare-color-border-selected);
  box-shadow: 0 0 0 2px var(--flare-color-focus-ring);
}
.flare-input__field.is-disabled { opacity: var(--flare-opacity-disabled); }
.flare-input__suffix { flex: none; color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-lg); }
.flare-input__action { flex: none; }
.flare-input__field.has-action { padding-block: 0; padding-inline-end: var(--flare-size-spacing-xs); }
.flare-input__field.is-tabular { font-variant-numeric: tabular-nums; }
.flare-input__field.is-tabular .flare-input__el { font-variant-numeric: inherit; }
/* R6: a field in error is outlined in color.error, focused or not (the focus ring stays). */
.flare-input__field.is-invalid,
.flare-input__field.is-invalid:focus-within { border-color: var(--flare-color-error); }
.flare-input__field.is-warning,
.flare-input__field.is-warning:focus-within { border-color: var(--flare-color-warning); }
.flare-input__field.is-success,
.flare-input__field.is-success:focus-within { border-color: var(--flare-color-success); }
.flare-input__field.is-readonly { background: var(--flare-color-bg-tertiary); }
.flare-input__field.is-autosize .flare-input__el { resize: none; }
.flare-input__el {
  flex: 1;
  min-width: 0;
  width: 100%;
  border: none;
  outline: none;
  background: none;
  font-size: var(--flare-size-font-size-lg);
  color: var(--flare-color-text-primary);
  resize: vertical;
  font-family: inherit;
}
/* Codes and identifiers: a fixed-pitch face so every character has the same width; nothing else moves. */
.flare-input__field.is-monospace .flare-input__el { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; letter-spacing: 0.08em; }
.flare-input__clear { border: 0; background: none; padding: var(--flare-size-spacing-xs); display: inline-flex; color: var(--flare-color-text-tertiary); cursor: pointer; }
/* The reveal key sits beside the clear key and shares its geometry; the pointer target is the field row. */
.flare-input__reveal { border: 0; background: none; padding: var(--flare-size-spacing-xs); display: inline-flex; color: var(--flare-color-text-tertiary); cursor: pointer; }
.flare-input__reveal[aria-pressed="true"] { color: var(--flare-color-text-secondary); }
@media (pointer: coarse) {
  /* Touch browsers zoom the page into any field under 16px; every size reads at 16 on a touch screen. */
  .flare-input__el { font-size: max(16px, var(--flare-size-font-size-lg)); }
  .flare-input__field.is-single-line > .flare-input__suffix { padding-inline-end: var(--flare-size-spacing-md); }
  .flare-input:not(.flare-input--lg) .flare-input__field.is-single-line {
    min-height: var(--flare-size-layout-touch-target-min);
  }
  .flare-input__field.is-single-line {
    padding-block: 0;
    padding-inline-end: 0;
  }
  .flare-input__field.is-single-line > .flare-input__el {
    /* The field's border is part of the touch target. */
    min-height: calc(var(--flare-size-layout-touch-target-min) - 2px);
    padding-inline-end: var(--flare-size-spacing-md);
  }
  .flare-input__field.is-single-line :is(.flare-input__clear, .flare-input__reveal) {
    justify-content: center;
    align-items: center;
    align-self: stretch;
    min-width: var(--flare-size-layout-touch-target-min);
    margin-block: -1px;
  }
}
.flare-input__count {
  text-align: right;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-tertiary);
  margin-top: var(--flare-size-spacing-xs);
}

/* The auth shell supplies the responsive metrics. Other surfaces retain their normal controls. */
.flare-auth-shell .flare-input .flare-input__field.is-single-line {
  --auth-edge: var(--flare-color-auth-outline);
  min-height: calc(var(--flare-size-layout-touch-target) + 2px);
  padding: 0;
  gap: 0;
  background: var(--flare-color-bg-primary);
  border: 1px solid var(--auth-edge);
  border-radius: var(--flare-size-radius-card);
  transition: none;
}
.flare-auth-shell .flare-input .flare-input__field.is-single-line:hover { --auth-edge: var(--flare-color-text-primary); }
.flare-auth-shell .flare-input .flare-input__field.is-single-line:focus-within {
  --auth-edge: var(--flare-color-border-selected);
  box-shadow: 0 0 0 1px var(--auth-edge);
}
.flare-auth-shell .flare-input .flare-input__field.is-single-line.is-invalid { --auth-edge: var(--flare-color-error-text); }
.flare-auth-shell .flare-input .flare-input__field.is-single-line > .flare-input__el {
  box-sizing: border-box;
  min-height: var(--flare-size-layout-touch-target);
  font: inherit;
  font-size: var(--auth-input-size);
  line-height: 1.4;
  padding: var(--flare-size-spacing-2sm) var(--flare-size-spacing-2md);
  border-radius: inherit;
  letter-spacing: normal;
  caret-color: var(--flare-color-primary-text);
  scroll-margin-block: 2em;
}
.flare-auth-shell .flare-input .flare-input__field.is-single-line > .flare-input__el:not(:last-child) { padding-inline-end: var(--flare-size-spacing-3xs); }
.flare-auth-shell .flare-input__el::placeholder { font-size: 1rem; opacity: 1; color: var(--flare-color-text-secondary); }
.flare-auth-shell .flare-input__el::-ms-reveal { display: none; }
.flare-auth-shell .flare-input__field.is-single-line .flare-input__reveal {
  display: grid;
  place-items: center;
  margin: 0;
  min-width: var(--flare-size-layout-touch-target);
  min-height: var(--flare-size-layout-touch-target);
  color: var(--flare-color-text-secondary);
  border-radius: inherit;
}
.flare-auth-shell .flare-input__field .flare-input__reveal:hover { background: var(--flare-color-bg-hover); color: var(--flare-color-primary-text); }
.flare-auth-shell .flare-input__action { display: flex; min-width: 0; }
@container auth (max-width: 20rem) {
  .flare-input__field.has-code-action { flex-direction: column; }
  .has-code-action .flare-input__action { width: 100%; justify-content: center; border-top: 1px solid var(--flare-color-auth-outline); }
}
@media (forced-colors: active), (prefers-contrast: more) {
  .flare-auth-shell .flare-input .flare-input__field.is-single-line:focus-within { outline: 2px solid currentColor; }
}
</style>
