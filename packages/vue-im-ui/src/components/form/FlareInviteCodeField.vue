<script setup lang="ts">
// The registration form's invite-code field. The app decides whether it exists
// (`mode`), the person types or pastes a code, the field normalizes it the way the
// server reads it and — once the code is complete — asks the host to pre-check it.
// The host owns the request: it sets `checking`, then hands back `checkResult` (or
// an `error` it has already localized). The field never touches the network.
import { computed, nextTick, onBeforeUnmount, ref, watch } from "vue";
import FlareFormField from "./FlareFormField.vue";
import FlareInput from "../general/FlareInput.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import { flareIcons } from "../../shared/icons";
import {
  FLARE_INVITE_CHECK_DEBOUNCE_MS,
  inviteCodeFieldState,
  inviteCodeToCheck,
  normalizeInviteCode,
  type FlareInviteCodeCheckResult,
  type FlareInviteCodeMode,
} from "../../shared/contracts/invite";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

const props = withDefaults(
  defineProps<{
    /** Two-way bound code; what the host receives is already normalized. */
    modelValue: string;
    /** App invite mode: `off` renders nothing. */
    mode?: FlareInviteCodeMode;
    /** Deep-link value applied once while the field is empty. */
    prefill?: string;
    /** The host's pre-check is in flight. */
    checking?: boolean;
    /** The host's pre-check result for the current code. */
    checkResult?: FlareInviteCodeCheckResult | null;
    /** Host-localized error shown instead of the hint; wins over `checkResult`. */
    error?: string;
    /** Advisory pre-check failure when the server can still validate the code on submit. */
    notice?: string;
    disabled?: boolean;
    label?: string;
    placeholder?: string;
    /** Shows a scan button at the end of the input. The host opens its scanner on `scan` and writes the code it reads back through `v-model`. */
    scannable?: boolean;
  }>(),
  {
    mode: "optional",
    prefill: "",
    checking: false,
    checkResult: null,
    error: "",
    disabled: false,
    label: undefined,
    placeholder: undefined,
    scannable: false,
  },
);
const emit = defineEmits<{
  (e: "update:modelValue", value: string): void;
  /** A complete, normalized code the host should pre-check; debounced after typing stops. */
  (e: "check", code: string): void;
  /** The scan button was pressed (`scannable` only). */
  (e: "scan"): void;
  (e: "submit"): void;
  (e: "blur"): void;
}>();

const { t } = useFlareI18nOptional();
const strings = computed(() => ({
  label: props.label ?? t("inviteCode.label"),
  placeholder: props.placeholder ?? t("inviteCode.placeholder"),
  checking: t("inviteCode.checking"),
  invalid: t("inviteCode.invalid"),
}));

const state = computed(() =>
  inviteCodeFieldState({
    mode: props.mode,
    value: props.modelValue,
    checking: props.checking,
    checkResult: props.checkResult,
    error: props.error,
    disabled: props.disabled,
  }),
);
const visible = computed(() => state.value !== "off");
const required = computed(() => props.mode === "required");

// A stale result for another code must not be shown as this code's verdict: the
// host clears `checkResult` when the code changes, and this guard covers the tick
// in between.
const resultMatchesValue = computed(
  () => !props.checkResult || inviteCodeToCheck({ value: props.modelValue }) !== null,
);
const inviterLine = computed(() => {
  if (state.value !== "valid" || !resultMatchesValue.value) return "";
  const name = props.checkResult?.inviterDisplayName?.trim();
  return name ? t("inviteCode.inviter", { name }) : t("inviteCode.valid");
});
const errorLine = computed(() => {
  if (props.error) return props.error;
  if (props.modelValue.length >= 4 && inviteCodeToCheck({ value: props.modelValue }) === null) {
    return t("inviteCode.format");
  }
  if (state.value === "invalid" && resultMatchesValue.value) return strings.value.invalid;
  return "";
});

/** The one visible status line under the field; a live region so a screen reader hears the verdict. */
const statusLine = computed(() => {
  if (props.notice || errorLine.value) return null;
  if (state.value === "checking") return { kind: "checking" as const, text: strings.value.checking };
  if (inviterLine.value) return { kind: "valid" as const, text: inviterLine.value };
  return null;
});

// Debounced pre-check: one request about 400 ms after the last keystroke, and only
// for a complete code. Re-arming on every change means a person still typing never
// triggers a request for the code they are about to change.
let timer: ReturnType<typeof setTimeout> | null = null;
let lastRequested: string | null = null;
function cancelPending(): void {
  if (timer !== null) clearTimeout(timer);
  timer = null;
}
function scheduleCheck(value: string): void {
  cancelPending();
  const code = inviteCodeToCheck({ value, mode: props.mode, disabled: props.disabled });
  if (code === null) {
    lastRequested = null;
    return;
  }
  if (code === lastRequested) return;
  lastRequested = null;
  timer = setTimeout(() => {
    timer = null;
    lastRequested = code;
    emit("check", code);
  }, FLARE_INVITE_CHECK_DEBOUNCE_MS);
}
onBeforeUnmount(cancelPending);

// Keep the full normalized input. An overlength paste must never become a
// different, potentially valid code.
const control = ref<HTMLElement | null>(null);
function onInput(raw: string): void {
  const next = normalizeInviteCode(raw);
  if (next !== props.modelValue) emit("update:modelValue", next);
  void nextTick(() => {
    const el = control.value?.querySelector("input");
    if (el && el.value !== next) el.value = next;
  });
  scheduleCheck(next);
}

// A value the host writes (a scanned code) is checked like a typed one, as the native kits do. A value the
// field just emitted reschedules the same check, which changes nothing.
watch([() => props.modelValue, () => props.mode, () => props.disabled], ([value]) => {
  if (props.disabled || props.mode === "off" || props.checkResult || props.error || props.notice || props.checking) {
    cancelPending();
    return;
  }
  scheduleCheck(value);
}, { immediate: true });

// Deep-link prefill: applied once, while the field is empty, and checked like a
// paste. A person who clears the field afterwards is not re-filled.
let prefillApplied = false;
watch(
  () => [props.prefill, props.mode] as const,
  ([prefill]) => {
    if (prefillApplied || props.mode === "off" || !prefill || props.modelValue) return;
    const next = normalizeInviteCode(prefill);
    if (!inviteCodeToCheck({ value: next })) return;
    prefillApplied = true;
    emit("update:modelValue", next);
    scheduleCheck(next);
  },
  { immediate: true },
);
</script>

<template>
  <FlareFormField
    v-if="visible"
    class="flare-invite-code"
    :class="`flare-invite-code--${state}`"
    :label="strings.label"
    :required="required"
    :optional-label="t('inviteCode.optional')"
    :error="errorLine || undefined"
    :hint="notice || statusLine?.text"
    :hint-tone="notice ? 'warning' : statusLine?.kind === 'valid' ? 'success' : undefined"
  >
    <div ref="control" class="flare-invite-code__control">
      <FlareInput
        :model-value="modelValue"
        :placeholder="strings.placeholder"
        :disabled="disabled"
        :invalid="!!errorLine"
        monospace
        autocomplete="off"
        inputmode="text"
        autocapitalize="characters"
        name="invite"
        enterkeyhint="next"
        @submit="emit('submit')"
        @blur="emit('blur')"
        :spellcheck="false"
        @update:model-value="onInput"
      >
        <template v-if="scannable" #action>
          <FlareIconButton :icon="flareIcons.scan" :ariaLabel="t('inviteCode.scan')" :custom-size="48" :disabled="disabled" @click="emit('scan')" />
        </template>
      </FlareInput>
    </div>
    <template v-if="statusLine" #hint>
      <span class="flare-invite-code__status" :role="statusLine.kind === 'checking' ? 'status' : undefined">
        <span v-if="statusLine.kind === 'checking'" class="flare-invite-code__spinner" aria-hidden="true" />
        <FlareIcon v-else name="success" :size="16" aria-hidden="true" />
        <span>{{ statusLine.text }}</span>
      </span>
    </template>
  </FlareFormField>
</template>

<style scoped>
.flare-invite-code__status { display: flex; align-items: center; gap: 7px; }
.flare-invite-code__spinner {
  width: var(--flare-size-icon-size-sm);
  height: var(--flare-size-icon-size-sm);
  border-radius: 50%;
  border: 2px solid currentColor;
  border-right-color: transparent;
  animation: flare-invite-spin var(--flare-transition-refresh-loop) infinite;
  flex: none;
}
@keyframes flare-invite-spin { to { transform: rotate(360deg); } }
@media (prefers-reduced-motion: reduce) { .flare-invite-code__spinner { animation: none; } }
</style>
