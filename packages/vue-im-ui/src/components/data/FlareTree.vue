<script setup lang="ts">
/**
 * A generic host-owned tree: menus, page catalogues, categories. It shares PermissionTree's model
 * (permission-tree.ts: one flat pass for states, search and visible rows), so a tree of a thousand
 * nodes costs one pass per change, not one per node.
 *
 * `checkable` gives every item a tri-state check: a parent reads checked / mixed / clear from its
 * leaves and toggles them all, and `checkedKeys` holds leaf keys. Without it the tree selects one
 * leaf into `selectedKey`; a parent only folds. It is a WAI-ARIA tree: one tab stop, arrows walk
 * and fold, Home / End jump, Space and Enter check or select. Expanded keys are a model too.
 */
import { computed, nextTick, ref, type ComponentPublicInstance } from "vue";
import FlareIcon from "../general/FlareIcon.vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import {
  flattenPermissionNodes,
  permissionTreeRows,
  permissionTreeSearch,
  permissionTreeStates,
  permissionTreeToggle,
  type FlarePermissionCheckState,
  type FlarePermissionNode,
  type FlarePermissionTreeEntry,
} from "./permission-tree";
import type { FlareTreeNode } from "./tree";

const props = withDefaults(
  defineProps<{
    nodes: readonly FlareTreeNode[];
    /** Tri-state checks with `checkedKeys`; otherwise single selection with `selectedKey`. */
    checkable?: boolean;
    /** Accessible name of the tree. Default: the kit's "Tree". */
    label?: string;
    /** Keep only nodes whose label, key or description contains this text (with their ancestors and descendants). */
    filter?: string;
    /** Refuse every check and selection; folding still works. */
    disabled?: boolean;
  }>(),
  { checkable: false, label: undefined, filter: "", disabled: false },
);
const checkedKeys = defineModel<string[]>("checkedKeys", { default: () => [] });
const selectedKey = defineModel<string | null>("selectedKey", { default: null });
const expandedKeys = defineModel<string[]>("expandedKeys", { default: () => [] });
const emit = defineEmits<{ (e: "select", key: string, node: FlareTreeNode): void }>();
defineSlots<{
  /** Replaces a node's text; the item still owns focus, check and selection. */
  node?: (scope: { node: FlareTreeNode; depth: number; checked: FlarePermissionCheckState; selected: boolean; expanded: boolean; disabled: boolean }) => unknown;
}>();

const { t } = useFlareI18nOptional();
const treeLabel = computed(() => props.label ?? t("tree.label"));

const byKey = computed(() => {
  const map = new Map<string, FlareTreeNode>();
  const walk = (list: readonly FlareTreeNode[]) => list.forEach((node) => { map.set(node.key, node); walk(node.children ?? []); });
  walk(props.nodes);
  return map;
});
const asPermission = (node: FlareTreeNode): FlarePermissionNode => ({ code: node.key, name: node.label, description: node.description, children: node.children?.map(asPermission) });
const entries = computed(() => flattenPermissionNodes(props.nodes.map(asPermission)));
const byCode = computed(() => new Map(entries.value.map((entry) => [entry.code, entry])));
const disabledSet = computed(() => new Set([...byKey.value.values()].filter((node) => node.disabled).map((node) => node.key)));
const states = computed(() => permissionTreeStates(entries.value, new Set(checkedKeys.value)));
const search = computed(() => permissionTreeSearch(entries.value, byCode.value, props.filter));
const expandedSet = computed(() => new Set(expandedKeys.value));
const rows = computed(() => permissionTreeRows(entries.value, expandedSet.value, search.value));

const nodeOf = (entry: FlarePermissionTreeEntry) => byKey.value.get(entry.code)!;
const stateOf = (entry: FlarePermissionTreeEntry) => states.value.get(entry.code) ?? "none";
const isOpen = (entry: FlarePermissionTreeEntry) => !entry.isLeaf && (expandedSet.value.has(entry.code) || search.value.open.has(entry.code));
function isDisabled(entry: FlarePermissionTreeEntry): boolean {
  if (props.disabled) return true;
  return entry.isLeaf ? disabledSet.value.has(entry.code) : props.checkable && entry.leafCodes.every((code) => disabledSet.value.has(code));
}
function ariaChecked(entry: FlarePermissionTreeEntry): "true" | "false" | "mixed" {
  const state = stateOf(entry);
  return state === "checked" ? "true" : state === "indeterminate" ? "mixed" : "false";
}

function setOpen(entry: FlarePermissionTreeEntry, open: boolean): void {
  if (entry.isLeaf || open === expandedSet.value.has(entry.code)) return;
  expandedKeys.value = open ? [...expandedKeys.value, entry.code] : expandedKeys.value.filter((key) => key !== entry.code);
}
function activate(entry: FlarePermissionTreeEntry): void {
  active.value = entry.code;
  if (props.checkable) {
    if (isDisabled(entry)) return;
    checkedKeys.value = permissionTreeToggle(entry, checkedKeys.value, disabledSet.value);
    return;
  }
  if (!entry.isLeaf) return setOpen(entry, !isOpen(entry));
  if (isDisabled(entry)) return;
  selectedKey.value = entry.code;
  emit("select", entry.code, nodeOf(entry));
}

// ── Keyboard: one tab stop, arrows walk the visible rows ───────────────────────
const active = ref<string | null>(null);
const activeCode = computed(() => {
  if (active.value && rows.value.some((row) => row.code === active.value)) return active.value;
  return rows.value.find((row) => row.code === selectedKey.value)?.code ?? rows.value[0]?.code ?? null;
});
const items = new Map<string, HTMLElement>();
function register(code: string, el: Element | ComponentPublicInstance | null): void {
  if (el instanceof HTMLElement) items.set(code, el);
  else items.delete(code);
}
function focusCode(code: string | null | undefined): void {
  if (!code) return;
  active.value = code;
  void nextTick(() => items.get(code)?.focus());
}
function onKeydown(event: KeyboardEvent, entry: FlarePermissionTreeEntry): void {
  const index = rows.value.findIndex((row) => row.code === entry.code);
  switch (event.key) {
    case "ArrowDown": focusCode(rows.value[index + 1]?.code); break;
    case "ArrowUp": focusCode(rows.value[index - 1]?.code); break;
    case "Home": focusCode(rows.value[0]?.code); break;
    case "End": focusCode(rows.value[rows.value.length - 1]?.code); break;
    case "ArrowRight":
      if (entry.isLeaf) return;
      if (isOpen(entry)) focusCode(rows.value[index + 1]?.code);
      else setOpen(entry, true);
      break;
    case "ArrowLeft":
      if (isOpen(entry) && expandedSet.value.has(entry.code)) setOpen(entry, false);
      else focusCode(entry.parent);
      break;
    case " ":
    case "Enter":
      activate(entry);
      break;
    default:
      return;
  }
  event.preventDefault();
}
/** Moves focus into the tree: the selected row, else the first one. */
function focus(): void {
  focusCode(activeCode.value);
}
defineExpose({ focus });
</script>

<template>
  <ul v-if="rows.length" class="flare-tree" :class="{ 'is-checkable': checkable }" role="tree" :aria-label="treeLabel" :aria-multiselectable="checkable || undefined">
    <li
      v-for="entry in rows"
      :key="entry.code"
      :ref="(el) => register(entry.code, el)"
      class="flare-tree__item"
      :class="{
        'is-leaf': entry.isLeaf,
        'is-matched': search.matched.has(entry.code),
        'is-disabled': isDisabled(entry),
        'is-selected': !checkable && entry.code === selectedKey,
        [`is-${stateOf(entry)}`]: checkable,
      }"
      :style="{ '--flare-tree-depth': entry.depth }"
      role="treeitem"
      :data-key="entry.code"
      :aria-level="entry.depth + 1"
      :aria-posinset="entry.posInSet"
      :aria-setsize="entry.setSize"
      :aria-expanded="entry.isLeaf ? undefined : isOpen(entry)"
      :aria-checked="checkable ? ariaChecked(entry) : undefined"
      :aria-selected="!checkable && entry.isLeaf ? entry.code === selectedKey : undefined"
      :aria-disabled="isDisabled(entry) || undefined"
      :tabindex="entry.code === activeCode ? 0 : -1"
      @focus="active = entry.code"
      @keydown="onKeydown($event, entry)"
      @click="activate(entry)"
    >
      <span v-if="!entry.isLeaf" class="flare-tree__fold" aria-hidden="true" @click.stop="setOpen(entry, !isOpen(entry))">
        <FlareIcon :name="isOpen(entry) ? 'chevron-down' : 'chevron-right'" :size="16" />
      </span>
      <span v-else class="flare-tree__fold" aria-hidden="true"></span>
      <span v-if="checkable" class="flare-tree__box" aria-hidden="true">
        <FlareIcon v-if="stateOf(entry) === 'indeterminate'" name="remove" :size="13" />
        <FlareIcon v-else-if="stateOf(entry) === 'checked'" name="check" :size="13" />
      </span>
      <slot
        name="node"
        :node="nodeOf(entry)"
        :depth="entry.depth"
        :checked="stateOf(entry)"
        :selected="entry.code === selectedKey"
        :expanded="isOpen(entry)"
        :disabled="isDisabled(entry)"
      >
        <span class="flare-tree__text">
          <span class="flare-tree__name">{{ entry.node.name }}</span>
          <span v-if="entry.node.description" class="flare-tree__desc">{{ entry.node.description }}</span>
        </span>
      </slot>
    </li>
  </ul>
  <p v-else class="flare-tree__empty">{{ t("tree.empty") }}</p>
</template>

<style scoped>
.flare-tree { margin: 0; padding: 0; list-style: none; min-width: 0; color: var(--flare-color-text-primary); }
.flare-tree__item {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-height: var(--flare-component-permission-tree-row-height);
  padding-block: var(--flare-size-spacing-3xs);
  padding-inline: calc(var(--flare-size-spacing-xs) + var(--flare-tree-depth) * var(--flare-size-spacing-xl)) var(--flare-size-spacing-sm);
  border-radius: var(--flare-size-radius-sm);
  cursor: pointer;
  user-select: none;
}
.flare-tree__item:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-tree__item.is-selected { background: var(--flare-color-bg-selected); color: var(--flare-color-primary-text); }
.flare-tree__item.is-disabled { cursor: not-allowed; }
.flare-tree__item.is-disabled .flare-tree__text { opacity: var(--flare-opacity-muted); }
@media (hover: hover) {
  .flare-tree__item:not(.is-disabled):not(.is-selected):hover { background: var(--flare-color-bg-hover); }
}
@media (pointer: coarse) {
  .flare-tree__item { min-height: var(--flare-size-layout-touch-target-min); }
}
.flare-tree__fold {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-icon-size-lg);
  height: var(--flare-size-icon-size-lg);
  color: var(--flare-color-text-secondary);
}
/* The item's own check mark: Checkbox geometry and tokens, without a second control. */
.flare-tree__box {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-icon-size-md);
  height: var(--flare-size-icon-size-md);
  border: 1.5px solid var(--flare-color-border-hover);
  border-radius: var(--flare-size-radius-sm);
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-bg-primary);
}
.is-checked .flare-tree__box,
.is-indeterminate .flare-tree__box { border-color: var(--flare-color-primary); background: var(--flare-color-primary); }
.flare-tree__text { display: flex; flex-wrap: wrap; align-items: baseline; gap: var(--flare-size-spacing-3xs) var(--flare-size-spacing-sm); min-width: 0; font-size: var(--flare-text-body-font-size); }
.flare-tree__name { overflow-wrap: anywhere; }
.flare-tree__item:not(.is-leaf) .flare-tree__name { font-weight: var(--flare-size-font-weight-medium); }
.is-matched .flare-tree__name { color: var(--flare-color-primary-text); }
.flare-tree__desc { color: var(--flare-color-text-tertiary); font-size: var(--flare-text-caption-font-size); overflow-wrap: anywhere; }
.flare-tree__empty { margin: 0; padding: var(--flare-size-spacing-sm); color: var(--flare-color-text-tertiary); font-size: var(--flare-text-caption-font-size); }
</style>
