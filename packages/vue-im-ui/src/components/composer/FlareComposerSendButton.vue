<script setup lang="ts">
import { computed } from "vue";
import { vFlareMotion } from "../../composables/motion";
import FlareIcon from "../general/FlareIcon.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
// Send — a paper plane, and nothing else. Emits `send` only when active;
// `label` is the accessible label.
//
// It used to be a filled brand disc with a white glyph inside. Sending is the
// same kind of act as every other key in the tool row — one press, one outcome
// — so it is drawn the same way, and only colour says which one sends: the
// brand at rest against the row, faded while there is nothing to send. That is
// also what EnhancedComposer's own send key does, and the two must not drift.
const props = defineProps<{ active: boolean; label?: string }>();
const { t } = useFlareI18n();
const strings = computed(() => ({
  label: props.label ?? t("common.send"),
}));
const emit = defineEmits<{ (e: "send"): void }>();
function click() {
  if (props.active) emit("send");
}
</script>

<template>
  <button class="flare-send" :class="{ active }" :disabled="!active" :aria-label="strings.label"
    @pointerdown="$event.pointerType === 'touch' && $event.preventDefault()" @click="click">
    <span v-flare-motion="{ key: $attrs['aria-busy'] === true, kind: 'peer' }" aria-hidden="true">
      <FlareIcon :name="$attrs['aria-busy'] === true ? 'clock' : 'send'" size="md" />
    </span>
  </button>
</template>

<style scoped>
/* 与工具条里其它键同一种画法:透明底、品牌色的纸飞机,没内容可发时只是淡下去。
   曾试过把启用态改成实心主按钮,被产品否掉了 —— 这一行里发送不该比别的键"重"。 */
.flare-send {
  width: var(--flare-size-layout-touch-target-min);
  height: var(--flare-size-layout-touch-target-min);
  border: none;
  border-radius: 0;
  display: grid;
  place-items: center;
  background: transparent;
  color: var(--flare-color-primary-text);
  opacity: var(--flare-opacity-send-disabled);
  cursor: not-allowed;
}
.flare-send > span { display: grid; }
.flare-send.active {
  opacity: 1;
  cursor: pointer;
}
.flare-send:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
</style>
