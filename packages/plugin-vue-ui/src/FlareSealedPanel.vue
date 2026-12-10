<script setup lang="ts">
import { onBeforeUnmount, ref } from "vue";
import { FlareBottomSheet, FlareButton, FlareIcon, FlareInput, flareIconNameOrFallback, useFlareI18n } from "@flareim/design-vue";

const props = defineProps<{
  kind: "pin" | "password";
  prompt: string;
  pluginName: string;
  pluginIcon?: string;
  submit: (secret: string) => void;
}>();
const emit = defineEmits<{ cancel: [] }>();
const { t } = useFlareI18n();
const root = ref<HTMLElement>();
const ready = ref(false);
const digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"];
const limit = 4096;
const encoder = new TextEncoder();
let answered = false;

function input(): HTMLInputElement | null | undefined {
  return root.value?.querySelector("input");
}
function update(): void {
  const field = input();
  if (!field) return;
  if (props.kind === "pin") field.value = field.value.replace(/[^0-9]/g, "");
  ready.value = field.value.length > 0 && encoder.encode(field.value).length <= limit;
}
function key(digit?: string): void {
  const field = input();
  if (!field || answered) return;
  if (digit === undefined) field.value = field.value.slice(0, -1);
  else if (field.value.length < limit) field.value += digit;
  update();
}
function clear(): void {
  const field = input();
  if (field) field.value = "";
  ready.value = false;
}
function confirm(): void {
  update();
  const field = input();
  if (!field || !ready.value || answered) return;
  const secret = field.value;
  answered = true;
  clear();
  props.submit(secret);
}
function cancel(): void {
  if (answered) return;
  answered = true;
  clear();
  emit("cancel");
}
onBeforeUnmount(clear);
</script>

<template>
  <FlareBottomSheet :open="true" :title="prompt" title-hidden @close="cancel">
    <div ref="root" class="flare-sealed" @input="update" @copy.prevent @cut.prevent @paste.prevent
      @dragstart.prevent @drop.prevent @contextmenu.prevent>
      <div class="flare-sealed__source">
        <FlareIcon :name="flareIconNameOrFallback(pluginIcon) ?? 'plugin'" />
        <span>{{ pluginName }}</span>
      </div>
      <h2 class="flare-sealed__prompt">{{ prompt }}</h2>
      <FlareInput private-entry secure autofocus :inputmode="kind === 'pin' ? 'numeric' : 'text'"
        autocomplete="off" :aria-label="prompt" :max-length="limit" :show-count="false" @submit="confirm" />
      <div v-if="kind === 'pin'" class="flare-sealed__keypad">
        <FlareButton v-for="digit in digits" :key="digit" :label="digit" variant="secondary" @click="key(digit)" />
        <FlareButton :label="t('sealedPanel.deleteDigit')" variant="secondary" :disabled="!ready" @click="key()" />
      </div>
      <div class="flare-sealed__actions">
        <FlareButton :label="t('common.cancel')" variant="secondary" @click="cancel" />
        <FlareButton :label="t('common.confirm')" :disabled="!ready" @click="confirm" />
      </div>
    </div>
  </FlareBottomSheet>
</template>

<style scoped>
.flare-sealed { display: grid; gap: var(--flare-size-spacing-md); }
.flare-sealed__source {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  color: var(--flare-color-text-secondary);
  overflow-wrap: anywhere;
}
.flare-sealed__prompt { margin: 0; font-size: var(--flare-size-font-size-lg); }
.flare-sealed__keypad { display: grid; grid-template-columns: repeat(3, 1fr); gap: var(--flare-size-spacing-sm); }
.flare-sealed__keypad > :nth-child(10) { grid-column: 2; }
.flare-sealed__actions { display: flex; justify-content: flex-end; gap: var(--flare-size-spacing-sm); }
</style>
