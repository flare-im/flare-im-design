<script setup lang="ts">
/**
 * A short list of strings a person adds to and removes from: domains, keywords, channels. Each
 * value is a closable Tag; the add key opens a field that adds on Enter (or on leaving it) and
 * closes on Escape. A value already in the list is not added twice. `validate` lets the host turn a
 * value away with a message, which is announced under the field.
 */
import { computed, nextTick, ref, useId } from "vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareButton from "../general/FlareButton.vue";
import FlareTag from "../general/FlareTag.vue";
import FlareInput from "../general/FlareInput.vue";

const props = withDefaults(
  defineProps<{
    /** Accessible name of the list and its field. */
    label?: string;
    /** Most values the list holds; the add key hides at the limit. */
    max?: number;
    disabled?: boolean;
    /** Text of the add key. Default: the kit's "Add". */
    addLabel?: string;
    placeholder?: string;
    /** Host rule: return a message to refuse the value, or nothing to accept it. */
    validate?: (value: string, current: readonly string[]) => string | null | undefined;
    /** Draw the values in the monospaced face (hosts, keys, pins). */
    monospace?: boolean;
  }>(),
  { label: undefined, max: undefined, disabled: false, addLabel: undefined, placeholder: "", validate: undefined, monospace: false },
);
const values = defineModel<string[]>({ default: () => [] });
const emit = defineEmits<{ (e: "change", value: string[]): void }>();
const { t } = useFlareI18nOptional();

const adding = ref(false);
const draft = ref("");
const issue = ref("");
const root = ref<HTMLElement | null>(null);
const issueId = `flare-dynamic-tags-${useId()}-issue`;
const full = computed(() => props.max !== undefined && values.value.length >= props.max);

function commit(next: string[]): void {
  values.value = next;
  emit("change", next);
}
function remove(index: number): void {
  if (props.disabled) return;
  commit(values.value.filter((_, at) => at !== index));
  // Keep focus in the list: the add key, or the next remaining remove key.
  void nextTick(() => root.value?.querySelector<HTMLElement>(".flare-tag__close, .flare-dynamic-tags__add")?.focus());
}
function start(): void {
  if (props.disabled || full.value) return;
  adding.value = true;
  issue.value = "";
  void nextTick(() => root.value?.querySelector<HTMLInputElement>(".flare-dynamic-tags__field input")?.focus());
}
function stop(): void {
  adding.value = false;
  draft.value = "";
  issue.value = "";
}
/** Adds the typed value; true when the field can close. */
function add(): boolean {
  const text = draft.value.trim();
  if (!text) return true;
  if (values.value.includes(text)) {
    draft.value = "";
    return true;
  }
  const refused = props.validate?.(text, values.value);
  if (refused) {
    issue.value = refused;
    return false;
  }
  commit([...values.value, text]);
  draft.value = "";
  issue.value = "";
  return full.value;
}
function onSubmit(): void {
  if (add()) stop();
}
function onBlur(): void {
  // A refused value stays in the field with its message; anything else closes it.
  if (add()) stop();
}
function onKey(e: KeyboardEvent): void {
  if (e.key !== "Escape") return;
  e.preventDefault();
  stop();
}
</script>

<template>
  <div ref="root" class="flare-dynamic-tags" role="group" :aria-label="label">
    <FlareTag
      v-for="(value, index) in values"
      :key="value"
      :label="value"
      :monospace="monospace"
      closable
      :disabled="disabled"
      @close="remove(index)"
    />
    <div v-if="adding" class="flare-dynamic-tags__field" @keydown="onKey">
      <FlareInput
        v-model="draft"
        size="sm"
        :aria-label="label"
        :placeholder="placeholder"
        :monospace="monospace"
        :status="issue ? 'error' : undefined"
        :aria-describedby="issue ? issueId : undefined"
        @submit="onSubmit"
        @blur="onBlur"
      />
    </div>
    <FlareButton
      v-else-if="!full"
      class="flare-dynamic-tags__add"
      variant="secondary"
      size="sm"
      dashed
      :label="addLabel ?? t('dynamicTags.add')"
      :disabled="disabled"
      @click="start"
    />
    <p v-if="issue" :id="issueId" class="flare-dynamic-tags__issue" role="alert">{{ issue }}</p>
  </div>
</template>

<style scoped>
.flare-dynamic-tags {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-width: 0;
}
.flare-dynamic-tags__field { width: min(200px, 100%); }
.flare-dynamic-tags__issue {
  flex-basis: 100%;
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-error-text);
}
</style>
