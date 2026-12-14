<script setup lang="ts">
import { computed, type Component } from "vue";
import { NIcon } from "naive-ui";
import type { FlareButtonVariant, FlareControlSize } from "../../shared/contracts";
import { useFlareConfig } from "../../shared/useFlareConfig";

const props = withDefaults(
  defineProps<{
    label?: string;
    variant?: FlareButtonVariant;
    /** Falls back to the global config size (default "md") when omitted. */
    size?: FlareControlSize;
    loading?: boolean;
    disabled?: boolean;
    /** Full-width. */
    block?: boolean;
    /** Allow the label to wrap and the control to grow with enlarged text. */
    wrap?: boolean;
    /** A text-only presentation that preserves the variant's semantic color, loading and focus behavior. */
    appearance?: "default" | "text";
    /** Optional leading glyph. */
    icon?: Component;
    /** A round icon-only button; name it with `aria-label`. */
    circle?: boolean;
    /** A dashed border, for an "add another" action beside a list. */
    dashed?: boolean;
    /** Native button type; `submit` submits the enclosing form. */
    type?: "button" | "submit" | "reset";
  }>(),
  { variant: "primary", loading: false, disabled: false, block: false, appearance: "default", circle: false, dashed: false, type: "button" },
);
// The native event rides along so a row action can stop it (`@click.stop`) before the row sees it.
const emit = defineEmits<{ (e: "click", event: MouseEvent): void }>();
const config = useFlareConfig();
const rsize = computed(() => props.size ?? config.size.value);
</script>

<template>
  <button
    :type="type"
    class="flare-button"
    :class="[`flare-button--${variant}`, `flare-button--${rsize}`, { 'is-block': block, 'is-wrap': wrap, 'is-loading': loading, 'is-text': appearance === 'text', 'is-circle': circle, 'is-dashed': dashed, 'has-label': Boolean(label || $slots.default) }]"
    :disabled="disabled || loading"
    :aria-busy="loading"
    @click="emit('click', $event)"
  >
    <span v-if="loading" class="flare-button__spinner" aria-hidden="true" />
    <n-icon aria-hidden="true" v-else-if="icon" class="flare-button__icon" :component="icon" />
    <span v-if="label || $slots.default" class="flare-button__label"><slot>{{ label }}</slot></span>
  </button>
</template>

<style scoped>
.flare-button {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: var(--flare-size-spacing-xs);
  border: 1px solid transparent;
  /* radius-lg (10px) — Flutter/Compose/SwiftUI all draw the button at radiusLg;
     the Vue box was the only one still at radius-md (8px). */
  border-radius: var(--flare-size-radius-lg);
  /* The system font, as every other control: a bare <button> falls back to the UA's own (Arial on macOS). */
  font-family: inherit;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
  transition: filter var(--flare-transition-fast), background var(--flare-transition-fast),
    border-color var(--flare-transition-fast), transform var(--flare-transition-fast),
    opacity var(--flare-transition-fast);
}
/* 命中区撑到触达区大小。要居中:原来从左上角铺开,按钮一带内距,多出来的那圈就全偏到右下。 */
.flare-button::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: max(100%, var(--flare-size-layout-touch-target));
  height: max(100%, var(--flare-size-layout-touch-target));
}
.flare-button:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-button.is-block { width: 100%; }
/* §12.10: pressed scales to 0.98 and takes the pressed fill (below); reduced motion keeps only the colour. */
.flare-button:active:not(:disabled) { transform: scale(var(--flare-size-component-press-scale)); }
@media (prefers-reduced-motion: reduce) { .flare-button:active:not(:disabled) { transform: none; } }
.flare-button:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
.flare-button__icon { flex: none; font-size: var(--flare-size-icon-size-md); }
.flare-button--sm .flare-button__icon { font-size: var(--flare-header-labelled-action-glyph, var(--flare-size-icon-size-sm)); }
.flare-button--lg .flare-button__icon { font-size: var(--flare-size-icon-size-lg); }

/* sizes
   每个尺寸都要显式写 min-height:accessibility.css 在 (pointer: coarse) 下给 :where(button)
   兜了 44px 的 min-height,而 min-height 压过 height —— 于是手机上每一颗 size="sm" 都是 44 高,
   内距(12)和圆角(10)却还是按 32 调的,长出一个 52x44 的近正方紫块(这就是「接受按钮太丑」)。
   触达区不受影响:上面 ::after 一直在把命中区撑到 48x48,那才是真正该保证 44 的东西。 */
.flare-button--sm { height: var(--flare-size-layout-control-height-sm); min-height: var(--flare-size-layout-control-height-sm); padding: 0 var(--flare-size-layout-control-pad-xsm); font-size: var(--flare-size-font-size-md); }
.flare-button--md { height: var(--flare-size-layout-control-height-md); min-height: var(--flare-size-layout-control-height-md); padding: 0 var(--flare-size-layout-control-pad-xmd); font-size: var(--flare-size-font-size-lg); }
.flare-button--lg { height: var(--flare-size-layout-control-height-lg); min-height: var(--flare-size-layout-control-height-lg); padding: 0 var(--flare-size-layout-control-pad-xlg); font-size: var(--flare-size-font-size-xl); }
.flare-button.is-wrap { min-width: 0; max-width: 100%; height: auto; padding-block: var(--flare-size-spacing-xs); white-space: normal; overflow-wrap: anywhere; }
.flare-button.is-wrap .flare-button__label { min-width: 0; }

/* variants */
.flare-button--primary {
  background: var(--flare-color-primary);
  color: #fff;
}
.flare-button--primary:active:not(:disabled) { background: var(--flare-color-primary-active); }
.flare-button--danger:active:not(:disabled) { background: var(--flare-color-error-active); }
.flare-button--secondary:not(.is-text):active:not(:disabled),
.flare-button--ghost:not(.is-text):active:not(:disabled),
.flare-button--text:not(.is-text):active:not(:disabled),
.flare-button--quiet:not(.is-text):active:not(:disabled) { background: var(--flare-color-bg-hover); }
.flare-button--secondary {
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  border-color: var(--flare-color-border-primary);
}
/* A soft companion to the primary action: the brand tint without an outline, the label in the brand's text colour. */
.flare-button--tonal {
  background: color-mix(in srgb, var(--flare-color-primary) 12%, transparent);
  color: var(--flare-color-primary-text);
}
.flare-button--tonal:not(.is-text):active:not(:disabled) { background: color-mix(in srgb, var(--flare-color-primary) 20%, transparent); }
.flare-button--ghost {
  background: transparent;
  color: var(--flare-color-primary-text);
  border-color: color-mix(in srgb, var(--flare-color-primary) 40%, transparent);
}
.flare-button--danger {
  background: var(--flare-color-error);
  color: #fff;
}
/* Warning keeps the tone's text colour on a 6% tint of the tone (the Tag recipe, 4.5:1 in every brand and mode):
   white on the amber fill does not reach 4.5:1. */
.flare-button--warning {
  background: color-mix(in srgb, var(--flare-color-warning) 6%, var(--flare-color-bg-primary));
  color: var(--flare-color-warning-text);
  border-color: color-mix(in srgb, var(--flare-color-warning) 40%, transparent);
}
.flare-button.is-dashed { border-style: dashed; }
.flare-button.is-dashed:not(.flare-button--secondary):not(.flare-button--ghost):not(.flare-button--warning) { border-color: var(--flare-color-border-hover); }
.flare-button.is-circle { border-radius: var(--flare-size-radius-full); padding-inline: 0; aspect-ratio: 1; }
.flare-button--text {
  background: transparent;
  color: var(--flare-color-primary-text);
  padding-left: 8px;
  padding-right: 8px;
}
/* 中性的安静动作。和 text 的区别只有一条:不用品牌色 —— 它是配在主按钮旁边的那个出口,
   两个都用紫色就分不出主次。内距交给尺寸类,这样和它配对的主按钮同字数时同宽。 */
.flare-button--quiet {
  background: transparent;
  color: var(--flare-color-text-secondary);
}

.flare-button.is-text {
  min-width: var(--flare-size-layout-touch-target);
  padding-inline: 0;
  background: transparent;
  border-color: transparent;
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-button--primary.is-text { color: var(--flare-color-primary-text); font-weight: var(--flare-size-font-weight-semibold); }
.flare-button--danger.is-text { color: var(--flare-color-error-text); }
.flare-button--warning.is-text { color: var(--flare-color-warning-text); }
.flare-button--secondary.is-text { color: var(--flare-color-text-secondary); }
/* A text link among a page header's actions (圈子 发表): 15/500 in a radius-md key, 0 10 inside, 36 high on wide layouts
   and 44 on a phone, a 20 glyph 6 before the label. */
.flare-header-actions .flare-button.is-text {
  gap: var(--flare-size-spacing-2xs);
  height: var(--flare-size-layout-control-height-md);
  min-height: var(--flare-size-layout-control-height-md);
  padding-inline: var(--flare-size-spacing-2sm);
  border: 0;
  border-radius: var(--flare-size-radius-md);
  font-size: var(--flare-size-font-size-xl);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-header-actions.is-phone .flare-button.is-text { height: var(--flare-size-layout-touch-target-min); min-height: var(--flare-size-layout-touch-target-min); }
.flare-header-actions .flare-button.is-text .flare-button__icon { font-size: var(--flare-size-icon-size-md); }
/* Hover fills only where hover exists: on touch screens :hover sticks after a tap. Text actions never inherit the
   filled secondary button's hover border. */
@media (hover: hover) {
  .flare-button--primary:hover:not(:disabled) { background: var(--flare-color-primary-hover); }
  .flare-button--secondary:hover:not(:disabled) { background: var(--flare-color-bg-selected); border-color: var(--flare-color-primary); }
  .flare-button--tonal:hover:not(:disabled) { background: color-mix(in srgb, var(--flare-color-primary) 16%, transparent); }
  .flare-button--ghost:hover:not(:disabled) { background: var(--flare-color-bg-selected); }
  .flare-button--danger:hover:not(:disabled) { background: var(--flare-color-error-hover); }
  .flare-button--warning:hover:not(:disabled) { border-color: var(--flare-color-warning); }
  .flare-button--text:hover:not(:disabled) { background: var(--flare-color-bg-secondary); }
  .flare-button--quiet:hover:not(:disabled) { color: var(--flare-color-text-primary); background: var(--flare-color-bg-secondary); }
  .flare-button.is-text:hover:not(:disabled) { background: transparent; border-color: transparent; filter: none; }
  /* Pressed after hovered: the pressed fill wins over the hover fill. */
  .flare-button--primary:active:not(:disabled) { background: var(--flare-color-primary-active); }
  .flare-button--danger:active:not(:disabled) { background: var(--flare-color-error-active); }
  .flare-button--secondary:not(.is-text):active:not(:disabled),
  .flare-button--ghost:not(.is-text):active:not(:disabled),
  .flare-button--text:not(.is-text):active:not(:disabled),
  .flare-button--quiet:not(.is-text):active:not(:disabled) { background: var(--flare-color-bg-hover); }
}
/* Keep text actions undecorated. Keyboard focus uses a semantic tint and weight;
   icon-only controls keep the standard focus outline. */
.flare-button.is-text .flare-button__label { text-decoration: none; }
.flare-button.is-text.has-label:focus-visible {
  outline: none;
  outline-offset: 0;
  background: color-mix(in srgb, currentColor 10%, transparent);
  font-weight: var(--flare-size-font-weight-bold);
}
@media (forced-colors: active) {
  .flare-button.is-text.has-label:focus-visible { outline: 2px solid Highlight; outline-offset: 2px; }
}

.flare-button__spinner {
  width: 15px;
  height: 15px;
  border-radius: 50%;
  border: 2px solid currentColor;
  border-top-color: transparent;
  opacity: 0.85;
  animation: flare-btn-spin 0.7s linear infinite;
}
@media (prefers-reduced-motion: reduce) {
  .flare-button { transition: none; }
  .flare-button:active:not(:disabled) { transform: none; }
  .flare-button__spinner { animation: none; }
}
@keyframes flare-btn-spin { to { transform: rotate(360deg); } }
.flare-auth-shell__content .flare-button--primary.is-block {
  margin-top: var(--auth-submit-gap);
  min-height: calc(var(--flare-size-layout-touch-target) + 2px);
  height: auto;
  padding: 11px var(--flare-size-spacing-2md);
  font-size: 1.0625rem;
  line-height: 1.4;
  white-space: normal;
  border-radius: var(--flare-size-radius-card);
}
.flare-auth-shell__content .flare-button--primary.is-block:disabled:not(.is-loading) {
  opacity: 1;
  background: var(--flare-color-auth-disabled);
  color: var(--flare-color-auth-on-disabled);
}
.flare-auth-shell__content .flare-button--primary.is-block.is-loading { opacity: 1; }
.flare-auth-shell__footer .flare-button--text, .flare-auth-shell .flare-input__action .flare-button--text {
  height: auto;
  min-height: var(--flare-size-layout-touch-target);
  max-width: 100%;
  padding-inline: 5px;
  font-size: inherit;
  white-space: normal;
  line-height: 1.45;
}
.flare-auth-shell .flare-input__action .flare-button--text {
  min-width: 90px;
  padding-inline: var(--flare-size-spacing-2sm);
  font-size: .875rem;
}
.flare-auth-shell__footer .flare-button--text:hover:not(:disabled) { background: transparent; text-decoration: underline; }
@media (forced-colors: active), (prefers-contrast: more) {
  .flare-auth-shell .flare-button:focus-visible { outline: 2px solid currentColor; }
}
</style>
