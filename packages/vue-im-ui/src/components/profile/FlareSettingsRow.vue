<script setup lang="ts">
/**
 * One settings row — the single source of truth for how a `FlareSettingsItem`
 * renders (navigation / toggle / action / value). Shared by `FlareSettingsList` and
 * `FlareProfilePanel` so the two can't drift apart. A `value` row is read-only
 * information, not a control: it renders no button and ignores clicks.
 */
import { computed, useId } from "vue";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import FlareGlyph from "../general/FlareGlyph.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareIconTile from "../general/FlareIconTile.vue";
import FlareSwitch from "../form/FlareSwitch.vue";
import FlareTag from "../general/FlareTag.vue";
import type { FlareSettingsItem } from "../../shared/contracts";
import { flareCountBadgeDrawn, flareCountBadgeText } from "../../shared/contracts/count-badge";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

const props = defineProps<{
  item: FlareSettingsItem;
  /** The row's action is running: a spinner replaces the chevron and the row is busy (and not pressable). */
  loading?: boolean;
}>();
/** Phone rows read at `textRole.listRowMobile` (16), wider ones at `textRole.listRow` (15). */
const { isH5 } = useFlareAdaptiveSafe();
const emit = defineEmits<{
  (e: "toggle", item: FlareSettingsItem, value: boolean): void;
  (e: "select", item: FlareSettingsItem): void;
}>();
/**
 * A long value (a group announcement, a signature) goes on its own lines under the label; beside the
 * label it squeezed the label to one character per line.
 */
const STACK_AFTER_CHARACTERS = 16;
const stacked = computed(() => !props.item.centered && props.item.kind !== "toggle" && Boolean(props.item.detail) && (props.item.detailBelow || Array.from(props.item.detail ?? "").length > STACK_AFTER_CHARACTERS));
const sub = computed(() => (props.item.centered ? "" : props.item.sub?.trim() ?? ""));
const icon = computed(() => (props.item.centered ? undefined : props.item.icon));
const id = useId();
const toggleDescription = computed(() => props.item.kind === "toggle" ? props.item.detail?.trim() : undefined);
const readOnly = computed(() => props.item.kind === "value");
/** Only rows that open something carry a chevron; in-place actions and values do not. */
const chevron = computed(() => !props.item.centered && (props.item.kind ?? "navigation") === "navigation");
const { t } = useFlareI18nOptional();
const count = computed(() => (typeof props.item.badge === "number" ? props.item.badge : undefined));
const dot = computed(() => props.item.badge === true);
function activate() {
  if (props.item.disabled || props.loading || readOnly.value) return;
  if (props.item.kind === 'toggle') emit('toggle', props.item, !props.item.value);
  else emit('select', props.item);
}
</script>

<template>
  <component
    :is="readOnly ? 'div' : 'button'"
    :type="readOnly ? undefined : 'button'"
    class="flare-settings__row"
    :class="{ 'is-phone': isH5, 'is-danger': item.danger, 'is-centered': item.centered, 'is-stacked': stacked, 'is-static': readOnly, 'is-current': item.current, 'has-toggle-description': !!toggleDescription, 'has-icon': !!(icon || $slots.icon), 'has-tile': !!(icon && item.tile) }"
    :aria-labelledby="toggleDescription ? `${id}-label` : undefined"
    :aria-describedby="toggleDescription ? `${id}-description` : undefined"
    :aria-current="item.current ? 'true' : undefined"
    :disabled="readOnly ? undefined : item.disabled || loading"
    :aria-pressed="item.kind === 'select' ? !!item.value : undefined"
    :aria-busy="loading || undefined"
    :role="item.kind === 'toggle' ? 'switch' : undefined"
    :aria-checked="item.kind === 'toggle' ? !!item.value : undefined"
    @click="activate"
  >
    <FlareIconTile v-if="icon && item.tile" :icon="icon" />
    <span v-else-if="icon || $slots.icon" class="flare-settings__ico"><slot name="icon"><FlareGlyph v-if="icon" :icon="icon" size="md" /></slot></span>
    <span v-if="sub" class="flare-settings__text">
      <span class="flare-settings__label" :title="item.label">{{ item.label }}</span>
      <span class="flare-settings__sub" :title="sub">{{ sub }}</span>
    </span>
    <span v-else :id="toggleDescription ? `${id}-label` : undefined" class="flare-settings__label" :title="item.label">{{ item.label }}</span>
    <span v-if="toggleDescription" :id="`${id}-description`" class="flare-settings__toggle-description">{{ toggleDescription }}</span>
    <FlareSwitch
      v-if="item.kind === 'toggle'"
      size="sm"
      :model-value="!!item.value"
      decorative
    />
    <template v-else-if="!item.centered">
      <span v-if="flareCountBadgeDrawn(count, item.badgeMore)" class="flare-settings__badge">{{ flareCountBadgeText(count, item.badgeMore) }}</span>
      <span v-if="item.detail" class="flare-settings__detail" :title="item.detail">{{ item.detail }}</span>
      <FlareTag v-if="item.tag?.trim()" class="flare-settings__tag" :label="item.tag.trim()" tone="warning" data-settings-tag="true" />
      <span v-if="dot" class="flare-settings__dot" role="img" :aria-label="t('settingsRow.badge')" />
      <span v-if="loading" class="flare-settings__spinner" aria-hidden="true" data-settings-spinner="true" />
      <FlareIcon v-else-if="item.kind === 'select' && item.value" name="check" size="sm" />
      <span v-else-if="chevron" class="flare-settings__chev"><FlareIcon name="chevron-right" size="sm" /></span>
    </template>
  </component>
</template>

<style scoped>
/* A full-bleed row of a flat list: 57 high, 18 inset, no divider between rows (the prototype's `.row`). */
.flare-settings__row {
  display: flex; align-items: center; gap: var(--flare-size-spacing-2md);
  box-sizing: border-box;
  width: 100%; min-height: var(--flare-size-component-list-row-min-height); border: 0; text-align: start; font: inherit;
  font-size: var(--flare-text-list-row-font-size); line-height: var(--flare-text-list-row-line-height);
  padding: var(--flare-size-spacing-md) var(--flare-size-layout-control-pad-xmd); cursor: pointer;
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
}
.flare-settings__row.is-phone { gap: var(--flare-size-spacing-2sm); font-size: var(--flare-text-list-row-mobile-font-size); }
/* The prototype's tile rows sit 13 / 9 from the label (a 35 tile at 18, the label at 66 / 62); a glyph row's 20 glyph
   plus the full gap already lands on 52 / 48. */
.flare-settings__row.has-tile { gap: calc(var(--flare-size-spacing-2md) - 1px); }
.flare-settings__row.has-tile.is-phone { gap: calc(var(--flare-size-spacing-2sm) - 1px); }
/* Sign out after its band: a centred red key inset like the rows, no icon, detail or chevron. */
.flare-settings__row.is-centered {
  justify-content: center;
  width: calc(100% - var(--flare-size-layout-control-pad-xmd) * 2);
  min-height: 36px;
  margin-inline: var(--flare-size-layout-control-pad-xmd);
  padding: 0 var(--flare-size-spacing-2sm);
  border-radius: var(--flare-size-radius-md);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-settings__row.is-centered.is-phone { min-height: var(--flare-size-layout-touch-target-min); }
.flare-settings__row.is-centered .flare-settings__label { flex: 0 1 auto; text-align: center; }
.flare-settings__ico { width: var(--flare-size-icon-size-md); height: var(--flare-size-icon-size-md); flex: none; display: inline-flex; align-items: center; justify-content: center; line-height: 1; }
.flare-settings__row:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
.flare-settings__row:hover:not(:disabled):not(.is-static) { background: var(--flare-color-bg-hover); }
.flare-settings__row.is-static { cursor: default; }
/* 当前行:与会话行、联系人行同一套语法(底色 + 主色 + 字重),不只靠颜色。 */
.flare-settings__row.is-current { background: var(--flare-color-bg-selected); }
.flare-settings__row.is-current .flare-settings__label { color: var(--flare-color-primary-text); font-weight: 600; }
.flare-settings__row:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-settings__row.is-danger .flare-settings__label { color: var(--flare-color-error-text); }
.flare-settings__label { flex: 1; min-width: 0; overflow-wrap: anywhere; color: var(--flare-color-text-primary); }
.flare-settings__text { flex: 1; min-width: 0; display: flex; flex-direction: column; }
.flare-settings__sub { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-lg); line-height: var(--flare-text-list-row-line-height); }
.flare-settings__detail { flex: 0 1 auto; min-width: 0; max-width: 60%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-md); line-height: var(--flare-text-list-row-line-height); }
.flare-settings__row.is-stacked {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto auto;
  grid-template-areas: "ico label badge chev" "ico detail detail detail";
  align-items: center;
  row-gap: 4px;
}
.flare-settings__row.is-stacked .flare-settings__ico { grid-area: ico; align-self: start; padding-top: 2px; }
.flare-settings__row.is-stacked .flare-icon-tile { grid-area: ico; align-self: start; }
.flare-settings__row.is-stacked .flare-settings__label { grid-area: label; }
.flare-settings__row.is-stacked .flare-settings__badge,
.flare-settings__row.is-stacked .flare-settings__dot,
.flare-settings__row.is-stacked .flare-settings__tag { grid-area: badge; }
.flare-settings__spinner {
  flex: none;
  box-sizing: border-box;
  width: var(--flare-size-icon-size-sm);
  height: var(--flare-size-icon-size-sm);
  border: 2px solid var(--flare-color-text-tertiary);
  border-top-color: transparent;
  border-radius: var(--flare-size-radius-full);
  animation: flare-settings-spin 0.7s linear infinite;
}
@media (prefers-reduced-motion: reduce) { .flare-settings__spinner { animation: none; } }
@keyframes flare-settings-spin { to { transform: rotate(360deg); } }
.flare-settings__row.is-stacked .flare-settings__chev,
.flare-settings__row.is-stacked .flare-settings__spinner { grid-area: chev; }
.flare-settings__row.is-stacked .flare-settings__detail {
  grid-area: detail;
  max-width: none;
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 3;
  white-space: normal;
  overflow-wrap: anywhere;
  line-height: 1.5;
  color: var(--flare-color-text-secondary);
}
.flare-settings__badge {
  min-width: 18px; height: 18px; padding: 0 5px;
  display: inline-flex; align-items: center; justify-content: center;
  border-radius: 999px; background: var(--flare-color-error);
  color: #fff; font-size: var(--flare-size-font-size-sm); font-weight: var(--flare-size-font-weight-semibold); line-height: 1;
}
.flare-settings__dot {
  flex: none;
  width: var(--flare-size-spacing-sm);
  height: var(--flare-size-spacing-sm);
  border-radius: var(--flare-size-radius-full);
  background: var(--flare-color-error);
}
.flare-settings__tag { flex: none; }
.flare-settings__chev { display: inline-flex; align-items: center; flex: none; line-height: 1; color: var(--flare-color-text-secondary); }
.flare-settings__row.has-toggle-description {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  grid-template-areas: "icon label control" "icon description control";
  row-gap: var(--flare-size-spacing-xs);
}
.flare-settings__row.has-toggle-description:not(.has-icon) {
  grid-template-columns: minmax(0, 1fr) auto;
  grid-template-areas: "label control" "description control";
}
.has-toggle-description .flare-settings__ico { grid-area: icon; align-self: start; }
.has-toggle-description .flare-settings__label { grid-area: label; }
/* The kit switch's own root class: a row class on it would read as a size override (visual contract SettingsRow.toggle). */
.has-toggle-description .flare-switch { grid-area: control; }
.flare-settings__toggle-description {
  grid-area: description;
  min-width: 0;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-size-line-height-normal);
  overflow-wrap: anywhere;
}
</style>
