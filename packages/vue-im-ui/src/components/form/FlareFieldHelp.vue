<script setup lang="ts">
import { onBeforeUnmount, ref, watch, type ComponentPublicInstance } from "vue";
import { NButton, NIcon, NPopover } from "naive-ui";
import { CircleHelp } from "@lucide/vue";

/** Accessible inline help trigger beside a form label; keeps long guidance on demand. */
defineProps<{
  label: string;
  text: string;
}>();
const open = ref(false);
const trigger = ref<ComponentPublicInstance | null>(null);
function closeByKeyboard(event: KeyboardEvent) {
  if (!open.value) return;
  if (event.isComposing) return;
  if (event.key !== "Escape") return;
  event.preventDefault();
  event.stopPropagation();
  open.value = false;
  const el = trigger.value?.$el;
  if (el instanceof HTMLElement) el.focus();
}
function attachEscape(active: boolean) {
  if (typeof window === "undefined") return;
  if (active) window.addEventListener("keydown", closeByKeyboard, true);
  else window.removeEventListener("keydown", closeByKeyboard, true);
}
watch(open, attachEscape);
onBeforeUnmount(() => attachEscape(false));
</script>

<template>
  <NPopover
    v-model:show="open"
    trigger="click"
    placement="top-start"
    :style="{
      maxWidth: 'min(320px, calc(100vw - 24px))',
      maxHeight: '40dvh',
      overflowY: 'auto',
      overflowWrap: 'anywhere',
      whiteSpace: 'pre-line',
    }"
  >
    <template #trigger>
      <NButton
        ref="trigger"
        text
        size="tiny"
        attr-type="button"
        class="flare-field-help__trigger"
        :aria-label="label"
        :aria-expanded="open"
        @keydown.esc="closeByKeyboard"
      >
        <template #icon>
          <NIcon :size="14" :component="CircleHelp" aria-hidden="true" />
        </template>
      </NButton>
    </template>
    <div
      class="flare-field-help__body"
      role="note"
      @keydown.esc="closeByKeyboard"
    >
      {{ text }}
    </div>
  </NPopover>
</template>

<style scoped>
.flare-field-help__trigger {
  flex: none;
  min-width: 22px;
  min-height: 22px;
  justify-content: center;
  color: var(--flare-color-text-secondary);
}
.flare-field-help__trigger:hover,
.flare-field-help__trigger:focus-visible {
  color: var(--flare-color-primary-text);
}
.flare-field-help__body {
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-primary);
}
</style>
