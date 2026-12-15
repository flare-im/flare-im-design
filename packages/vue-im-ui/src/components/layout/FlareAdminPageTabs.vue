<script setup lang="ts">
/**
 * The admin page-tab bar: one tab per open page, the fixed home tab first, pinned tabs next, then
 * the rest in the order the host gives. A tab closes with its × button, a middle click or an action;
 * fixed and pinned tabs never close. Tabs drag to reorder inside their own group (pinned among
 * pinned, open among open). The host decides what a tab is and what its actions do: it passes the
 * tabs and each tab's action items, and answers the events.
 */
import { nextTick, reactive, ref, watch, type Component } from "vue";
import { NIcon } from "naive-ui";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import { flareIcons } from "../../shared/icons";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import type { FlareActionItem } from "../../shared/contracts/action-menu";

export interface FlareAdminPageTab {
  key: string;
  label: string;
  icon?: Component;
  /** First, never closed or dragged: the home page. */
  fixed?: boolean;
  /** Drawn with a pin, never closed, dragged only among pinned tabs. */
  pinned?: boolean;
}

const props = withDefaults(
  defineProps<{
    tabs: FlareAdminPageTab[];
    active: string;
    /** One tab's actions: its context menu, and the "more" menu for the active tab. */
    actions?: (key: string) => FlareActionItem<string | Component>[];
    /** Draws a reload button for the active page. */
    refreshable?: boolean;
  }>(),
  { actions: undefined, refreshable: false },
);
const emit = defineEmits<{
  (e: "select", key: string): void;
  (e: "close", key: string): void;
  (e: "action", id: string, key: string): void;
  (e: "reorder", from: string, to: string): void;
  (e: "refresh", key: string): void;
}>();
const { t } = useFlareI18nOptional();
const strip = ref<HTMLElement>();
const items = (key: string) => props.actions?.(key) ?? [];
const closable = (tab: FlareAdminPageTab) => !tab.fixed && !tab.pinned;
const group = (tab: FlareAdminPageTab) => (tab.fixed ? "fixed" : tab.pinned ? "pinned" : "open");
const byKey = (key: string) => props.tabs.find((tab) => tab.key === key);

function pick(tab: FlareAdminPageTab) {
  if (tab.key !== props.active) emit("select", tab.key);
}
function middle(event: MouseEvent, tab: FlareAdminPageTab) {
  if (event.button === 1 && closable(tab)) emit("close", tab.key);
}

const menu = reactive({ open: false, x: 0, y: 0, key: "" });
function openMenu(event: MouseEvent, tab: FlareAdminPageTab) {
  if (!items(tab.key).length) return;
  event.preventDefault();
  menu.open = false;
  // Reopen on the next tick so a second right-click moves the menu instead of closing it.
  void nextTick(() => Object.assign(menu, { open: true, x: event.clientX, y: event.clientY, key: tab.key }));
}

const dragging = ref("");
function dragStart(event: DragEvent, tab: FlareAdminPageTab) {
  if (tab.fixed) return event.preventDefault();
  dragging.value = tab.key;
  event.dataTransfer?.setData("text/plain", tab.key);
  if (event.dataTransfer) event.dataTransfer.effectAllowed = "move";
}
function sameGroup(target: FlareAdminPageTab) {
  const from = byKey(dragging.value);
  return !!from && from.key !== target.key && group(from) === group(target);
}
function dragOver(event: DragEvent, tab: FlareAdminPageTab) {
  if (sameGroup(tab)) event.preventDefault();
}
function drop(tab: FlareAdminPageTab) {
  const from = dragging.value;
  if (sameGroup(tab)) emit("reorder", from, tab.key);
  dragging.value = "";
}

function scroll(direction: number) {
  strip.value?.scrollBy({ left: direction * 240, behavior: "smooth" });
}
watch(
  () => props.active,
  () =>
    void nextTick(() =>
      strip.value
        ?.querySelector(".flare-admin-page-tabs__tab.is-active")
        ?.scrollIntoView?.({ block: "nearest", inline: "nearest" }),
    ),
  { immediate: true },
);
</script>

<template>
  <div class="flare-admin-page-tabs">
    <FlareIconButton
      class="flare-admin-page-tabs__arrow"
      :icon="flareIcons['chevron-left']"
      :ariaLabel="t('pageTabs.scrollLeft')"
      shape="square"
      @click="scroll(-1)"
    />
    <div ref="strip" class="flare-admin-page-tabs__strip" role="tablist" :aria-label="t('pageTabs.label')">
      <div
        v-for="tab in tabs"
        :key="tab.key"
        role="tab"
        tabindex="0"
        class="flare-admin-page-tabs__tab"
        :class="{ 'is-active': tab.key === active, 'is-dragging': tab.key === dragging }"
        :aria-selected="tab.key === active"
        :draggable="!tab.fixed"
        @click="pick(tab)"
        @keydown.enter.prevent="pick(tab)"
        @keydown.space.prevent="pick(tab)"
        @auxclick.prevent="middle($event, tab)"
        @contextmenu="openMenu($event, tab)"
        @dragstart="dragStart($event, tab)"
        @dragover="dragOver($event, tab)"
        @drop.prevent="drop(tab)"
        @dragend="dragging = ''"
      >
        <NIcon v-if="tab.icon" :component="tab.icon" class="flare-admin-page-tabs__icon" aria-hidden="true" />
        <span class="flare-admin-page-tabs__title">{{ tab.label }}</span>
        <NIcon
          v-if="tab.pinned"
          :component="flareIcons.pin"
          class="flare-admin-page-tabs__pin"
          role="img"
          :aria-label="t('pageTabs.pinned')"
        />
        <button
          v-else-if="closable(tab)"
          type="button"
          class="flare-admin-page-tabs__close"
          :aria-label="t('pageTabs.close', { name: tab.label })"
          @click.stop="emit('close', tab.key)"
        >
          <NIcon :component="flareIcons.close" aria-hidden="true" />
        </button>
      </div>
    </div>
    <FlareIconButton
      class="flare-admin-page-tabs__arrow"
      :icon="flareIcons['chevron-right']"
      :ariaLabel="t('pageTabs.scrollRight')"
      shape="square"
      @click="scroll(1)"
    />
    <FlareIconButton
      v-if="refreshable"
      :icon="flareIcons.refresh"
      :ariaLabel="t('pageTabs.refresh')"
      shape="square"
      @click="emit('refresh', active)"
    />
    <FlareActionMenu
      v-if="items(active).length"
      :items="items(active)"
      :label="t('pageTabs.more')"
      placement="bottom-end"
      @select="(id: string) => emit('action', id, active)"
    >
      <FlareIconButton :icon="flareIcons.more" :ariaLabel="t('pageTabs.more')" shape="square" />
    </FlareActionMenu>
    <FlareActionMenu
      trigger="manual"
      placement="bottom-start"
      :open="menu.open"
      :x="menu.x"
      :y="menu.y"
      :items="menu.key ? items(menu.key) : []"
      :label="t('pageTabs.more')"
      @update:open="(open: boolean) => (menu.open = open)"
      @select="(id: string) => emit('action', id, menu.key)"
    />
  </div>
</template>

<style scoped>
.flare-admin-page-tabs {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-3xs);
  height: 40px;
  padding: 0 var(--flare-size-spacing-xs);
  border-bottom: 1px solid var(--flare-color-border-secondary);
  background: var(--flare-color-bg-primary);
}
.flare-admin-page-tabs__strip {
  flex: 1;
  min-width: 0;
  display: flex;
  gap: var(--flare-size-spacing-xs);
  overflow-x: auto;
  scrollbar-width: none;
  padding: 0 2px;
}
.flare-admin-page-tabs__strip::-webkit-scrollbar {
  display: none;
}
.flare-admin-page-tabs__tab {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  height: 30px;
  padding: 0 var(--flare-size-spacing-sm);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  color: var(--flare-color-text-primary);
  font-size: 13px;
  cursor: pointer;
  user-select: none;
  transition: background var(--flare-transition-fast), border-color var(--flare-transition-fast), color var(--flare-transition-fast);
}
.flare-admin-page-tabs__tab:hover {
  background: var(--flare-color-bg-secondary);
}
.flare-admin-page-tabs__tab:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: 1px;
}
.flare-admin-page-tabs__tab.is-active {
  color: var(--flare-color-primary-text);
  border-color: color-mix(in srgb, var(--flare-color-primary) 45%, transparent);
  background: color-mix(in srgb, var(--flare-color-primary) 10%, transparent);
}
.flare-admin-page-tabs__tab.is-dragging {
  opacity: 0.5;
}
.flare-admin-page-tabs__icon,
.flare-admin-page-tabs__pin {
  font-size: 14px;
}
.flare-admin-page-tabs__pin {
  color: var(--flare-color-text-tertiary);
}
.flare-admin-page-tabs__title {
  max-width: 160px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-admin-page-tabs__close {
  display: inline-grid;
  place-items: center;
  width: 16px;
  height: 16px;
  padding: 0;
  border: 0;
  border-radius: var(--flare-size-radius-xs);
  background: none;
  color: inherit;
  font-size: 13px;
  cursor: pointer;
}
.flare-admin-page-tabs__close:hover {
  background: color-mix(in srgb, currentColor 15%, transparent);
}
@media (prefers-reduced-motion: reduce) {
  .flare-admin-page-tabs__tab {
    transition: none;
  }
}
@media (max-width: 600px) {
  .flare-admin-page-tabs__arrow {
    display: none;
  }
}
</style>
