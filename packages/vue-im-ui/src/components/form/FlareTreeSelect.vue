<script setup lang="ts" generic="M extends string | string[] | null = string">
/**
 * A Select whose options are a FlareTree: pick a page from a catalogue, a category from a hierarchy.
 * Single mode selects one leaf into v-model (a key) and closes; `multiple` checks leaves into an
 * array and stays open. A parent never becomes a value: it folds (single) or checks its leaves
 * (multiple). `filterable` adds a search field above the tree. Desktop draws an anchored popover
 * outside any dialog's overflow; a phone draws a bottom sheet, as Select and DatePicker do.
 */
import { computed, onBeforeUnmount, ref } from "vue";
import { NIcon, NPopover } from "naive-ui";
import { ChevronDownOutline } from "../../shared/icon-glyphs";
import type { FlareControlSize } from "../../shared/contracts";
import { useFlareConfig } from "../../shared/useFlareConfig";
import { useFlareFormControl } from "../../shared/useFlareFormField";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { useFlareAnchoredPanel } from "../../shared/useAnchoredPanel";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareTree from "../data/FlareTree.vue";
import { flareTreeLabels, type FlareTreeNode } from "../data/tree";

const props = withDefaults(
  defineProps<{
    nodes: readonly FlareTreeNode[];
    multiple?: boolean;
    placeholder?: string;
    disabled?: boolean;
    clearable?: boolean;
    filterable?: boolean;
    /** Falls back to the global config size when omitted. */
    size?: FlareControlSize;
    /** Trigger id; inside FlareFormField the field's id is used when omitted. */
    id?: string;
    /** Accessible name when no field label names the trigger. */
    ariaLabel?: string;
    /** Ids of the text describing this control; inside FlareFormField its hint / error when omitted. */
    ariaDescribedby?: string;
    /** Sheet header title on mobile (defaults to placeholder). */
    title?: string;
  }>(),
  { multiple: false, placeholder: "", disabled: false, clearable: false, filterable: false },
);
const value = defineModel<M>({ default: null as never });
const emit = defineEmits<{ (e: "change", value: M): void; (e: "clear"): void }>();

const config = useFlareConfig();
const { t } = useFlareI18nOptional();
const control = useFlareFormControl(props);
const rsize = computed(() => props.size ?? config.size.value);
const adaptive = useFlareAdaptiveSafe();
const asSheet = computed(() => adaptive.isH5.value);
const valueId = computed(() => (control.value.id ? `${control.value.id}-value` : undefined));
const labelledBy = computed(() => (control.value.labelId && valueId.value ? `${control.value.labelId} ${valueId.value}` : undefined));

const open = ref(false);
const query = ref("");
const expanded = ref<string[]>([]);
const root = ref<HTMLElement | null>(null);
const pop = ref<HTMLElement | null>(null);
const panel = useFlareAnchoredPanel(pop, () => open.value && !asSheet.value, () => root.value?.querySelector<HTMLElement>(".flare-tree-select__trigger"), [
  ".flare-tree-select__search",
  ".flare-tree__item[tabindex='0']",
]);

const labels = computed(() => flareTreeLabels(props.nodes));
const chosen = computed<string[]>(() => {
  const v = value.value as string | string[] | null | undefined;
  if (Array.isArray(v)) return v;
  return v ? [v] : [];
});
const display = computed(() => chosen.value.map((key) => labels.value.get(key) ?? key).join(", "));

function commit(next: string | string[] | null): void {
  value.value = next as M;
  emit("change", next as M);
}
function show(): void {
  if (props.disabled) return;
  query.value = "";
  open.value = true;
}
function close(): void {
  panel.returnFocus();
  open.value = false;
}
function onChecked(keys: string[]): void {
  commit(keys);
}
function onSelected(key: string | null): void {
  commit(key);
  close();
}
function clear(): void {
  commit(props.multiple ? [] : null);
  emit("clear");
}
function onDocPointer(e: MouseEvent): void {
  if (asSheet.value || !open.value) return;
  const target = e.target as Node;
  if (root.value && !root.value.contains(target) && !pop.value?.contains(target)) open.value = false;
}
// Escape is used up with preventDefault in the capture phase, as Select and DatePicker do, so a
// surrounding drawer or modal does not also close on it.
function onDocKey(e: KeyboardEvent): void {
  if (e.key === "Escape" && !asSheet.value && open.value) {
    e.preventDefault();
    close();
  }
}
if (typeof document !== "undefined") {
  document.addEventListener("click", onDocPointer, true);
  document.addEventListener("keydown", onDocKey, true);
}
onBeforeUnmount(() => {
  if (typeof document !== "undefined") {
    document.removeEventListener("click", onDocPointer, true);
    document.removeEventListener("keydown", onDocKey, true);
  }
});
</script>

<template>
  <div ref="root" class="flare-tree-select" :class="[`flare-tree-select--${rsize}`, { 'is-open': open, 'is-disabled': disabled }]">
    <NPopover :show="open && !asSheet" trigger="manual" raw :show-arrow="false" placement="bottom-start" :animated="!panel.reduceMotion.value" :style="{ boxShadow: 'none' }">
      <template #trigger>
        <button
          type="button"
          class="flare-tree-select__trigger"
          :id="control.id"
          :disabled="disabled"
          :aria-label="ariaLabel || (labelledBy ? undefined : title || placeholder || display || undefined)"
          :aria-labelledby="ariaLabel ? undefined : labelledBy"
          :aria-describedby="control.describedBy"
          :aria-invalid="control.invalid || undefined"
          :aria-expanded="open"
          aria-haspopup="tree"
          @click.stop="open ? close() : show()"
        >
          <span :id="valueId" class="flare-tree-select__value" :class="{ 'is-placeholder': !chosen.length }">{{ chosen.length ? display : placeholder }}</span>
          <n-icon aria-hidden="true" :size="16" :component="ChevronDownOutline" class="flare-tree-select__chevron" />
        </button>
      </template>
      <div ref="pop" class="flare-tree-select__pop" @click.stop @keydown="panel.onKeydown">
        <input v-if="filterable" v-model="query" class="flare-tree-select__search" type="search" :placeholder="t('select.search')" :aria-label="t('select.search')" />
        <FlareTree
          v-model:expanded-keys="expanded"
          :nodes="nodes"
          :checkable="multiple"
          :label="ariaLabel || title || placeholder || undefined"
          :filter="query"
          :checked-keys="multiple ? chosen : undefined"
          :selected-key="multiple ? undefined : chosen[0] ?? null"
          @update:checked-keys="onChecked"
          @update:selected-key="onSelected"
        />
      </div>
    </NPopover>
    <button v-if="clearable && chosen.length > 0 && !disabled" type="button" class="flare-tree-select__clear" :aria-label="t('select.clear')" @click.stop="clear">
      <FlareIcon name="close" :size="14" />
    </button>

    <FlareBottomSheet v-if="asSheet" :open="open" :title="title || placeholder || undefined" max-height="80vh" @close="close">
      <div class="flare-tree-select__sheet">
        <input v-if="filterable" v-model="query" class="flare-tree-select__search" type="search" :placeholder="t('select.search')" :aria-label="t('select.search')" />
        <FlareTree
          v-model:expanded-keys="expanded"
          :nodes="nodes"
          :checkable="multiple"
          :label="ariaLabel || title || placeholder || undefined"
          :filter="query"
          :checked-keys="multiple ? chosen : undefined"
          :selected-key="multiple ? undefined : chosen[0] ?? null"
          @update:checked-keys="onChecked"
          @update:selected-key="onSelected"
        />
      </div>
    </FlareBottomSheet>
  </div>
</template>

<style scoped>
.flare-tree-select { position: relative; display: inline-block; min-width: min(200px, 100%); max-width: 100%; }
.flare-tree-select__trigger {
  box-sizing: border-box;
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  cursor: pointer;
  transition: border-color var(--flare-transition-fast), box-shadow var(--flare-transition-fast);
}
.flare-tree-select--sm .flare-tree-select__trigger { height: 32px; padding: 0 var(--flare-size-spacing-2sm); font-size: 13px; }
.flare-tree-select--md .flare-tree-select__trigger { height: 40px; padding: 0 12px; font-size: 14px; }
.flare-tree-select--lg .flare-tree-select__trigger { height: 48px; padding: 0 var(--flare-size-spacing-2md); font-size: 15px; }
.flare-tree-select__trigger:focus-visible,
.flare-tree-select.is-open .flare-tree-select__trigger { outline: none; border-color: var(--flare-color-border-selected); box-shadow: 0 0 0 3px var(--flare-color-focus-ring); }
.flare-tree-select.is-disabled { opacity: 0.55; }
.flare-tree-select.is-disabled .flare-tree-select__trigger { cursor: not-allowed; }
.flare-tree-select__value { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-tree-select__value.is-placeholder { color: var(--flare-color-text-tertiary); }
.flare-tree-select__chevron { flex: none; color: var(--flare-color-text-tertiary); }
.flare-tree-select__clear {
  position: absolute;
  top: 50%;
  inset-inline-end: calc(var(--flare-size-icon-size-md) + var(--flare-size-spacing-sm));
  transform: translateY(-50%);
  display: inline-flex;
  min-width: 0;
  min-height: 0;
  padding: var(--flare-size-spacing-3xs);
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-tertiary);
  cursor: pointer;
}
.flare-tree-select__clear::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
}
.flare-tree-select__clear:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 1px; }
.flare-tree-select__pop {
  min-width: 240px;
  max-height: 320px;
  overflow-y: auto;
  padding: 4px;
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-primary);
  border: 1px solid var(--flare-color-border-primary);
  box-shadow: var(--flare-shadow-lg);
}
.flare-tree-select__sheet { padding: 0 4px 4px; }
.flare-tree-select__search {
  box-sizing: border-box;
  width: 100%;
  margin-bottom: 4px;
  padding: 6px var(--flare-size-spacing-2sm);
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  font: inherit;
  font-size: 14px;
}
.flare-tree-select__search:focus-visible { outline: none; border-color: var(--flare-color-border-selected); box-shadow: 0 0 0 2px var(--flare-color-focus-ring); }
</style>
