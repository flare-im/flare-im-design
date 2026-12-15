<script setup lang="ts">
import { useFlareFormControl } from "../../shared/useFlareFormField";
import type { FlareControlSize } from "../../shared/contracts";

const props = withDefaults(defineProps<{
  disabled?: boolean;
  size?: FlareControlSize;
  /** A parent settings row owns focus, state and activation. */
  decorative?: boolean;
  /** The change is being saved: the knob spins and the switch ignores activation. */
  loading?: boolean;
}>(), { disabled: false, size: "md", decorative: false, loading: false });
const on = defineModel<boolean>({ default: false });
// Both carry the native event so a switch on a table row can stop it (`@click.stop`) before the row sees it.
const emit = defineEmits<{ (e: "change", value: boolean, event: MouseEvent): void; (e: "click", event: MouseEvent): void }>();
defineSlots<{
  /** Words drawn on the track while on. */
  checked?: () => unknown;
  /** Words drawn on the track while off. */
  unchecked?: () => unknown;
}>();
// Inside FlareFormField the switch takes the field id, so the field label names it.
const control = useFlareFormControl({});

function toggle(event: MouseEvent): void {
  emit("click", event);
  if (props.disabled || props.decorative || props.loading) return;
  on.value = !on.value;
  emit("change", on.value, event);
}
</script>

<template>
  <component
    :is="decorative ? 'span' : 'button'"
    :type="decorative ? undefined : 'button'"
    :role="decorative ? undefined : 'switch'"
    class="flare-switch"
    :class="[`flare-switch--${size}`, { 'is-on': on, 'is-disabled': disabled, 'is-decorative': decorative, 'is-loading': loading, 'has-text': Boolean($slots.checked || $slots.unchecked) }]"
    :id="decorative ? undefined : control.id"
    :aria-hidden="decorative || undefined"
    :aria-checked="decorative ? undefined : on"
    :aria-describedby="decorative ? undefined : control.describedBy"
    :aria-invalid="decorative ? undefined : control.invalid || undefined"
    :aria-busy="loading || undefined"
    :disabled="decorative ? undefined : disabled"
    v-on="decorative ? {} : { click: toggle }"
  >
    <span v-if="$slots.checked || $slots.unchecked" class="flare-switch__text"><slot v-if="on" name="checked" /><slot v-else name="unchecked" /></span>
    <span class="flare-switch__knob"><span v-if="loading" class="flare-switch__spinner" aria-hidden="true" /></span>
  </component>
</template>

<style scoped>
/* 视觉盒子自己钉住，命中区交给 ::after —— accessibility.css 在粗指针下给
   :where(button) 兜的是 min-width/min-height，而 min-* 会盖过 width/height，所以
   凡是「画出来小于一个触达单位」的控件都会在手机上被撑成 44，几何随之崩掉。
   `:where()` 把特异性压成 0 正是为了让组件能自己说话（见 accessibility.css 顶部注释）。 */
.flare-switch {
  --switch-width: var(--flare-size-component-switch-width-md);
  --switch-height: var(--flare-size-component-switch-height-md);
  --switch-thumb: var(--flare-size-component-switch-thumb-md);
  --switch-inset: calc((var(--switch-height) - var(--switch-thumb)) / 2);
  display: inline-block;
  flex: none;
  width: var(--switch-width);
  height: var(--switch-height);
  min-width: var(--switch-width);
  min-height: var(--switch-height);
  border: none;
  border-radius: 999px;
  padding: 0;
  cursor: pointer;
  background: var(--flare-color-border-hover);
  position: relative;
  transition: background var(--flare-transition-normal);
}
.flare-switch--sm {
  --switch-width: var(--flare-size-component-switch-width-sm);
  --switch-height: var(--flare-size-component-switch-height-sm);
  --switch-thumb: var(--flare-size-component-switch-thumb-sm);
}
.flare-switch--lg {
  --switch-width: var(--flare-size-component-switch-width-lg);
  --switch-height: var(--flare-size-component-switch-height-lg);
  --switch-thumb: var(--flare-size-component-switch-thumb-lg);
}
.flare-switch.is-decorative { cursor: inherit; }
.flare-switch:not(.is-decorative)::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: max(100%, var(--flare-size-layout-touch-target));
  height: max(100%, var(--flare-size-layout-touch-target));
}
.flare-switch.is-on { background: var(--flare-color-primary); }
.flare-switch.is-disabled { opacity: 0.5; cursor: not-allowed; }
.flare-switch__knob {
  position: absolute;
  inset-block-start: var(--switch-inset);
  inset-inline-start: var(--switch-inset);
  width: var(--switch-thumb);
  height: var(--switch-thumb);
  border-radius: 50%;
  background: #fff;
  box-shadow: 0 1px 3px rgba(21, 18, 32, 0.28);
  transition: inset-inline-start var(--flare-transition-normal);
}
/* 100% rather than --switch-width: a switch with track words grows past the token width. */
.flare-switch.is-on .flare-switch__knob {
  inset-inline-start: calc(100% - var(--switch-thumb) - var(--switch-inset));
}
.flare-switch.is-loading { cursor: progress; }
.flare-switch.has-text {
  width: auto;
  display: inline-flex;
  align-items: center;
  padding-inline: calc(var(--switch-thumb) + var(--switch-inset) * 2) var(--flare-size-spacing-xs);
}
.flare-switch.has-text.is-on { padding-inline: var(--flare-size-spacing-xs) calc(var(--switch-thumb) + var(--switch-inset) * 2); }
.flare-switch__text {
  color: #fff;
  font-size: var(--flare-text-caption-font-size);
  line-height: 1;
  white-space: nowrap;
}
.flare-switch:not(.is-on) .flare-switch__text { color: var(--flare-color-text-primary); }
.flare-switch__knob { display: inline-flex; align-items: center; justify-content: center; }
.flare-switch__spinner {
  width: 60%;
  height: 60%;
  border-radius: 50%;
  border: 2px solid var(--flare-color-primary);
  border-top-color: transparent;
  animation: flare-switch-spin var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-switch-spin { to { transform: rotate(360deg); } }
@media (prefers-reduced-motion: reduce) {
  .flare-switch, .flare-switch__knob { transition: none; }
  .flare-switch__spinner { animation: none; }
}
</style>
