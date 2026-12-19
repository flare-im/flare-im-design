<script setup lang="ts">
import { useListScrollOffset } from "../../composables/useListScrollOffset";
import { playMotion, stopMotion, vFlareMotion } from "../../composables/motion";
import { conversationCue, preservedTop, type ConversationListEntry } from "./conversation-list-motion";
import { computed, nextTick, onBeforeUnmount, onMounted, ref, shallowRef, watch, watchPostEffect } from "vue";
import type { FlareConversationListSection, FlareConversationRowModel } from "../../shared/contracts/conversation";
import type { ConversationActionCapabilities, FlareConversationAction } from "../../shared/contracts/conversation-actions";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareConversationRow from "./FlareConversationRow.vue";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { flareLayout } from "../../design-system/theme/layout-tokens";

const props = withDefaults(defineProps<{
  /** 只读：列表从不改动宿主给的数组（筛选后的切片就是只读的）。 */
  items?: readonly FlareConversationRowModel[];
  sections?: FlareConversationListSection[];
  activeId?: string;
  /** Selected filter identity. Input, counters and row projections do not change it. */
  filterKey?: string;
  loading?: boolean;
  /** Conversation actions the host implements; rows offer a menu only for these. */
  capabilities?: ConversationActionCapabilities;
  /** Batch selection: rows become checkboxes and emit toggleSelect. */
  selectable?: boolean;
  selectedIds?: readonly string[];
  virtualizeAbove?: number;
  estimatedRowHeight?: number;
  estimatedSectionHeight?: number;
  overscan?: number;
  /** Bumped by the host when connectivity recovers so failed row avatars retry. */
  avatarRetryGeneration?: number;
}>(), {
  items: () => [],
  sections: () => [],
  selectable: false,
  selectedIds: () => [],
  virtualizeAbove: 200,
  estimatedSectionHeight: 34,
  overscan: 8,
  avatarRetryGeneration: 0,
});

const { t } = useFlareI18n();
const { isH5 } = useFlareAdaptiveSafe();
const rowHeight = computed(() => props.estimatedRowHeight ?? (isH5.value ? flareLayout.conversationRowMobileHeight : flareLayout.conversationRowDesktopHeight));
const emit = defineEmits<{
  (event: "select", id: string): void;
  (event: "action", action: FlareConversationAction, id: string): void;
  (event: "toggleSelect", id: string): void;
}>();
const selectedSet = computed(() => new Set(props.selectedIds));
const root = ref<HTMLElement | null>(null);
const scrollTop = ref(0);
const viewportHeight = ref(0);
let observer: ResizeObserver | undefined;
let rowObserver: ResizeObserver | undefined;
let observedRows = new Set<HTMLElement>();
let measurementWidth = 0;
let measurementFontSize = "";
const measuredRowHeights = shallowRef(new Map<string, number>());

const entries = computed<ConversationListEntry[]>(() => {
  if (!props.sections.length) {
    // Host order is the order: the core already lists pinned conversations first.
    return props.items.map((item) => ({ key: `item:${item.id}`, kind: "item", item }));
  }
  return props.sections.flatMap((section) => {
    if (!section.items.length) return [];
    const rows: ConversationListEntry[] = section.items.map((item) => ({
      key: `item:${item.id}`,
      kind: "item",
      item,
    }));
    if (!section.label) return rows;
    return [{ key: `section:${section.id}`, kind: "section", section }, ...rows];
  });
});
const itemCount = computed(() => entries.value.filter((entry) => entry.kind === "item").length);
const scrollOffset = defineModel<number>("scrollOffset");
const rememberOffset = useListScrollOffset(root, scrollOffset, () => !props.loading && itemCount.value > 0, onScroll);
const virtualized = computed(() => itemCount.value >= props.virtualizeAbove);

function entryHeight(entry: ConversationListEntry): number {
  if (entry.kind === "section") return props.estimatedSectionHeight;
  return measuredRowHeights.value.get(entry.item.id) ?? rowHeight.value;
}

const entryOffsets = computed(() => {
  const offsets = [0];
  for (const entry of entries.value) {
    offsets.push(offsets[offsets.length - 1] + entryHeight(entry));
  }
  return offsets;
});
const totalHeight = computed(() => entryOffsets.value.at(-1) ?? 0);

function indexAt(offset: number): number {
  const offsets = entryOffsets.value;
  let low = 0;
  let high = Math.max(0, entries.value.length - 1);
  while (low < high) {
    const mid = Math.floor((low + high + 1) / 2);
    if (offsets[mid] <= offset) low = mid;
    else high = mid - 1;
  }
  return low;
}

const overscanPixels = computed(() => props.overscan * rowHeight.value);
const startIndex = computed(() => virtualized.value
  ? indexAt(Math.max(0, scrollTop.value - overscanPixels.value))
  : 0);
const endIndex = computed(() => {
  if (!virtualized.value) return entries.value.length;
  const viewportBottom = scrollTop.value + viewportHeight.value + overscanPixels.value;
  return Math.min(entries.value.length, indexAt(viewportBottom) + 1);
});
const visibleEntries = computed(() => entries.value.slice(startIndex.value, endIndex.value));
const topSpacer = computed(() => virtualized.value ? entryOffsets.value[startIndex.value] ?? 0 : 0);
const bottomSpacer = computed(() => virtualized.value
  ? Math.max(0, totalHeight.value - (entryOffsets.value[endIndex.value] ?? totalHeight.value))
  : 0);

let viewportTop: number | undefined;
function measure(target = root.value?.scrollTop ?? 0): void {
  const list = root.value;
  if (!list) return;
  viewportHeight.value = list.clientHeight;
  if (!viewportHeight.value) {
    viewportTop = undefined;
    return;
  }
  const container = list.closest(".flare-list-container");
  const top = list.getBoundingClientRect().top - (container?.getBoundingClientRect().top ?? 0);
  // Reconnect / sync banners occupy real space above the viewport.
  if ((list.scrollTop > 0 || held || scrolling) && viewportTop !== undefined) target += top - viewportTop;
  viewportTop = top;
  target = Math.max(0, target);
  if (target !== list.scrollTop) {
    list.scrollTop = target;
    onScroll();
    rememberOffset();
  }
}

function onScroll(): void {
  scrollTop.value = root.value?.scrollTop ?? 0;
}

async function focusItem(id: string): Promise<boolean> {
  const index = entries.value.findIndex(entry => entry.kind === "item" && entry.item.id === id);
  if (index < 0 || !root.value) return false;
  if (virtualized.value && (index < startIndex.value || index >= endIndex.value)) {
    root.value.scrollTop = entryOffsets.value[index];
    onScroll();
    await nextTick();
  }
  const row = Array.from(root.value?.querySelectorAll<HTMLElement>("[data-conversation-id]") ?? [])
    .find(node => node.dataset.conversationId === id);
  const button = row?.querySelector<HTMLButtonElement>(".im-conv-item__select");
  if (!button) return false;
  button.focus();
  return button === button.ownerDocument.activeElement;
}
defineExpose({ focusItem });

async function onKeydown(event: KeyboardEvent): Promise<void> {
  if (!["ArrowDown", "ArrowUp", "Home", "End"].includes(event.key)) return;
  const button = (event.target as HTMLElement).closest<HTMLButtonElement>(".im-conv-item__select");
  if (!button) return;
  event.preventDefault();
  const id = button.closest<HTMLElement>("[data-conversation-id]")?.dataset.conversationId;
  const rows = entries.value.filter((entry) => entry.kind === "item");
  const current = rows.findIndex((entry) => entry.item.id === id);
  const index = event.key === "Home" ? 0 : event.key === "End" ? rows.length - 1 : Math.min(rows.length - 1, Math.max(0, current + (event.key === "ArrowDown" ? 1 : -1)));
  const entry = rows[index];
  if (entry) await focusItem(entry.item.id);
}

let held = false;
let scrolling = false;
let atEnd = false;
function release() { held = false; }
function scrollList() {
  scrolling = true;
  onScroll();
  rememberOffset();
  const list = root.value;
  atEnd = !!list && list.scrollTop > 0 && list.scrollTop + list.clientHeight >= list.scrollHeight - 1;
}

watch([entries, entryOffsets, () => props.filterKey], async ([next, after, filter], [previous, before, oldFilter], cleanup) => {
  const list = root.value;
  if (!list || props.loading) return;
  let cancelled = false;
  let animated: HTMLElement | null = null;
  cleanup(() => {
    cancelled = true;
    if (animated) stopMotion(animated);
  });
  const top = list.scrollTop;
  if (top > 0 || held || scrolling) {
    const target = preservedTop(top, previous, before, next, after);
    await nextTick();
    // Rows entering the window replace estimates, which can clamp a list read at its end: hold the end there.
    if (!cancelled) measure(atEnd ? list.scrollHeight - list.clientHeight : target);
    return;
  }
  if (filter !== oldFilter || previous === next) return;
  const cue = conversationCue(previous, next);
  if (!cue || after[cue.index] >= list.clientHeight) return;
  await nextTick();
  if (cancelled || held || scrolling || list.scrollTop > 0) return;
  const row = Array.from(list.querySelectorAll<HTMLElement>(":scope > [data-conversation-id]"))
    .find(el => el.dataset.conversationId === cue.id);
  if (!row) return;
  animated = cue.badge ? row.querySelector<HTMLElement>(".im-conv-item__unread-pill") : row;
  if (animated) playMotion(animated, "peer");
});

watch(entries, (next) => {
  const heights = measuredRowHeights.value;
  if (!heights.size) return;
  const survivingHeights = new Map<string, number>();
  for (const entry of next) {
    if (entry.kind !== "item") continue;
    const height = heights.get(entry.item.id);
    if (height !== undefined) survivingHeights.set(entry.item.id, height);
  }
  if (survivingHeights.size !== heights.size) measuredRowHeights.value = survivingHeights;
});

// Scaled type makes canonical rows variable-height. Keep the virtual window
// bounded and replace estimates as rows enter it.
function measureRows(changes: ResizeObserverEntry[]): void {
  if (!root.value) return;
  const width = root.value.clientWidth;
  const fontSize = getComputedStyle(root.value.ownerDocument.documentElement).fontSize;
  const reset = width !== measurementWidth || fontSize !== measurementFontSize;
  measurementWidth = width;
  measurementFontSize = fontSize;
  const heights = reset ? new Map<string, number>() : new Map(measuredRowHeights.value);
  let changed = reset && measuredRowHeights.value.size > 0;
  for (const change of changes) {
    const row = change.target as HTMLElement;
    const id = row.dataset.conversationId;
    const height = change.borderBoxSize?.[0]?.blockSize ?? row.offsetHeight;
    if (id === undefined || height <= 0 || (heights.get(id) ?? rowHeight.value) === height) continue;
    heights.set(id, height);
    changed = true;
  }
  if (changed) measuredRowHeights.value = heights;
}

function syncObservedRows(): void {
  if (!rowObserver || !root.value) return;
  const rows = root.value.querySelectorAll<HTMLElement>(":scope > .im-conv-item[data-conversation-id]");
  const nextRows = new Set(rows);
  for (const row of observedRows) if (!nextRows.has(row)) rowObserver.unobserve(row);
  for (const row of nextRows) if (!observedRows.has(row)) rowObserver.observe(row, { box: "border-box" });
  observedRows = nextRows;
}

watchPostEffect(() => {
  void visibleEntries.value;
  syncObservedRows();
});

onMounted(() => {
  measure();
  window.addEventListener("pointerup", release, true);
  window.addEventListener("pointercancel", release, true);
  window.addEventListener("blur", release);
  if (typeof ResizeObserver !== "undefined" && root.value) {
    observer = new ResizeObserver(() => measure());
    observer.observe(root.value);
    rowObserver = new ResizeObserver(measureRows);
    syncObservedRows();
  }
});
onBeforeUnmount(() => {
  window.removeEventListener("pointerup", release, true);
  window.removeEventListener("pointercancel", release, true);
  window.removeEventListener("blur", release);
  observer?.disconnect();
  rowObserver?.disconnect();
});
</script>

<template>
  <div ref="root" class="im-conv-list" role="list"
       v-flare-motion="filterKey === undefined ? undefined : { key: filterKey, kind: 'peer' }"
       @pointerdown.capture="held = true" @scrollend="scrolling = false"
       @scroll.passive="scrollList" @keydown="onKeydown">
    <FlareEmptyState v-if="loading" class="im-conv-list__state" loading :title="t('conversation.loading')" />
    <div v-else-if="!itemCount" class="im-conv-list__state">
      <slot name="empty"><FlareEmptyState icon="chats" :title="t('conversation.emptyTitle')" /></slot>
    </div>
    <template v-else>
      <!-- key 必须挂在 <template> 上，不能挂在 <slot> 上。挂在 slot 出口上时
           Vue 无法对它做带 key 的 diff：items 每换一次引用，整个列表的 DOM
           就被销毁重建一遍。表现是列表闪、点击落空（元素在点击落地前已被换掉）。 -->
      <div v-if="topSpacer" class="im-conv-list__spacer" aria-hidden="true" :style="{ height: `${topSpacer}px` }" />
      <template v-for="entry in visibleEntries" :key="entry.key">
        <div v-if="entry.kind === 'section'" class="im-conv-list__section" role="separator">
          <slot name="section" :section="entry.section">{{ entry.section.label }}</slot>
        </div>
        <slot
          v-else
          name="item"
          :item="entry.item"
          :active="entry.item.id === activeId"
          :selected="selectedSet.has(entry.item.id)"
        >
          <FlareConversationRow
            :item="entry.item"
            :active="entry.item.id === activeId"
            :capabilities="capabilities"
            :selectable="selectable"
            :selected="selectedSet.has(entry.item.id)"
            :avatar-retry-generation="avatarRetryGeneration"
            @select="emit('select', $event)"
            @action="(action: FlareConversationAction) => emit('action', action, entry.item.id)"
            @toggle-select="emit('toggleSelect', $event)"
          />
        </slot>
      </template>
      <div v-if="bottomSpacer" class="im-conv-list__spacer" aria-hidden="true" :style="{ height: `${bottomSpacer}px` }" />
    </template>
  </div>
</template>

<style scoped>
.im-conv-list {
  display: flex;
  flex-direction: column;
  width: 100%;
  /* A scroll container that never bounds its own height cannot scroll, and the
     virtual window (which measures clientHeight) then covers the whole list —
     1000 rows rendered eagerly instead of a screenful. `100%` resolves to auto
     inside an auto-height parent, so this only takes effect where the host
     actually gave the list a box to live in. */
  height: 100%;
  min-width: 0;
  min-height: 0;
  box-sizing: border-box;
  overflow-x: hidden;
  overflow-y: auto;
  overflow-anchor: none;
  background: var(--flare-color-bg-primary);
}

/* Spacers stand in for the rows outside the window; a shrinkable flex item would
   collapse to 0 px in this fixed-height column and cut the list off. */
.im-conv-list__spacer {
  flex: none;
}

/* The empty list's state sits 12vh below the top (prototype .startList > .empty). */
.im-conv-list__state {
  padding: 12vh 0 0;
  color: var(--flare-color-text-secondary);
  font-size: 13px;
  text-align: center;
}

.im-conv-list__section {
  min-height: 34px;
  display: flex;
  align-items: end;
  padding: 8px 6px 6px;
  box-sizing: border-box;
  color: var(--flare-color-text-tertiary);
  font-size: 12px;
  font-weight: 600;
  line-height: 1.2;
}
</style>
