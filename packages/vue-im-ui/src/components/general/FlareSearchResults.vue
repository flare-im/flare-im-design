<script setup lang="ts">
import { computed, getCurrentInstance, ref, toRaw } from "vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareEmptyState from "./FlareEmptyState.vue";
import FlareGlyph from "./FlareGlyph.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareSearchResultGroup, FlareSearchResultItem } from "../../shared/contracts";

/**
 * With a `lookup` listener and `lookupText` the last row (also under the empty state) is the remote lookup
 * (查找用户或群号, `lookupHint` under it): the host searches the directory only when it is chosen
 * (spec/global-search-layout-vectors.json). `emptyText` replaces the empty state's hint, e.g. to say only this
 * device was searched. `variant="palette"` is the desktop search panel: rounded rows inside an inset, and the
 * selected row (or the first one) marked as the one Return opens until another row takes focus.
 */
const props = withDefaults(defineProps<{
  groups: FlareSearchResultGroup[];
  /** The active query — matched runs are highlighted in titles / subtitles. */
  query: string;
  lookupText?: string;
  lookupHint?: string;
  emptyText?: string;
  variant?: "list" | "palette";
  selectedItem?: FlareSearchResultItem;
}>(), { variant: "list" });
const emit = defineEmits<{
  (e: "open", item: FlareSearchResultItem): void;
  (e: "viewAll", kind: FlareSearchResultGroup["kind"]): void;
  (e: "focusSearch"): void;
  (e: "lookup"): void;
}>();

const { t } = useFlareI18n();
const instance = getCurrentInstance();
const isEmpty = computed(() => props.groups.every((g) => g.items.length === 0));
const defaultItem = computed(() => {
  const rows = props.groups.flatMap(visibleItems);
  const selected = props.selectedItem;
  if (!selected) return rows[0];
  return rows.find(item => toRaw(item) === toRaw(selected))
    ?? rows.find(item => item.kind === selected.kind && item.id === selected.id)
    ?? rows[0];
});
const avatarSize = computed(() => (props.variant === "palette" ? 36 : 35));
// The 504px desktop palette leaves room for both quick actions below three recent chats.
const PALETTE_RECENT_LIMIT = 3;
function visibleItems(group: FlareSearchResultGroup) {
  return props.variant === "palette" && !props.query.trim() && group.kind === "conversation"
    ? group.items.slice(0, PALETTE_RECENT_LIMIT)
    : group.items;
}
/** The glyph drawn in place of an avatar: the row's own icon, or the conversation mark of a message. */
const leadingIcon = (item: FlareSearchResultItem) => item.icon || (item.kind === "message" ? "chats" : "");
const showLookup = computed(() => Boolean(props.lookupText && instance?.vnode.props?.onLookup));
const root = ref<HTMLElement | null>(null);
function resultButtons(): HTMLButtonElement[] {
  return Array.from(root.value?.querySelectorAll<HTMLButtonElement>('.flare-search-row, .flare-search-more') ?? [])
    .filter(button => !button.disabled && button.closest<HTMLElement>('.flare-search-group')?.style.display !== 'none');
}
/** Open the row Return stands for (the palette's marked row); false when there is none. */
function openDefault(): boolean {
  if (!defaultItem.value) return false;
  emit('open', defaultItem.value);
  return true;
}
function focusResult(edge: 'first' | 'last'): boolean {
  const buttons = resultButtons();
  const button = edge === 'first' ? buttons[0] : buttons.at(-1);
  if (!button) return false;
  button.focus({ preventScroll: true });
  button.scrollIntoView?.({ block: 'nearest', inline: 'nearest' });
  return true;
}
defineExpose({ focusResult, openDefault });

function onKeydown(event: KeyboardEvent): void {
  if (event.defaultPrevented || event.isComposing || event.keyCode === 229
    || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
  const buttons = resultButtons();
  const current = buttons.indexOf(event.target as HTMLButtonElement);
  if (current < 0) return;
  if (event.key === 'ArrowUp' && current === 0) {
    event.preventDefault();
    emit('focusSearch');
    return;
  }
  let index: number;
  if (event.key === 'ArrowDown') index = Math.min(current + 1, buttons.length - 1);
  else if (event.key === 'ArrowUp') index = Math.max(current - 1, 0);
  else if (event.key === 'Home') index = 0;
  else if (event.key === 'End') index = buttons.length - 1;
  else return;
  event.preventDefault();
  buttons[index]?.focus({ preventScroll: true });
  buttons[index]?.scrollIntoView?.({ block: 'nearest', inline: 'nearest' });
}

/** Keep the first match visible even near the end of a long message. Use code points so
 * emoji are not cut in half; the accessible name and tooltip retain the original text. */
function excerpt(text: string): string {
  const query = props.query.trim();
  const literal = query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const match = query ? new RegExp(literal, 'iu').exec(text) : null;
  const chars = Array.from(text);
  if (!match || chars.length <= 128) return text;
  const at = Array.from(text.slice(0, match.index)).length;
  const start = Math.max(0, at - 24);
  const end = Math.max(start + 128, at + Array.from(match[0]).length + 24);
  return `${start ? '…' : ''}${chars.slice(start, end).join('')}${end < chars.length ? '…' : ''}`;
}

/** Split `text` into plain/highlighted runs around case-insensitive `query`. */
function segments(text: string): { text: string; hit: boolean }[] {
  const q = props.query.trim();
  if (!q) return [{ text, hit: false }];
  const out: { text: string; hit: boolean }[] = [];
  const literal = q.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  let i = 0;
  for (const match of text.matchAll(new RegExp(literal, 'giu'))) {
    const at = match.index!;
    if (at > i) out.push({ text: text.slice(i, at), hit: false });
    out.push({ text: match[0], hit: true });
    i = at + match[0].length;
  }
  if (i < text.length) out.push({ text: text.slice(i), hit: false });
  return out;
}
</script>

<template>
  <div ref="root" class="flare-search-results" :class="`flare-search-results--${variant}`" @keydown="onKeydown">
    <template v-if="!isEmpty">
      <section v-for="(group, index) in groups" v-show="group.items.length" :key="`${group.kind}:${index}`" class="flare-search-group">
        <div class="flare-search-group__label">{{ group.label }}</div>
        <button
          v-for="item in visibleItems(group)"
          :key="`${item.kind}:${item.id}`"
          type="button"
          class="flare-search-row"
          :class="{ 'flare-search-row--message': item.kind === 'message', 'is-default': variant === 'palette' && item === defaultItem }"
          :aria-label="[item.title, item.subtitle, item.meta].filter(Boolean).join(', ')"
          :title="item.subtitle || item.title"
          @click="emit('open', item)"
        >
          <span v-if="leadingIcon(item)" class="flare-search-row__icon" aria-hidden="true"><FlareGlyph :icon="leadingIcon(item)" :size="20" /></span>
          <FlareAvatar v-else aria-hidden="true" :user-id="item.id" :display-name="item.title" :avatar-url="item.avatarUrl" :local-path="item.avatarLocalPath" :group="item.group || item.kind === 'group'" :size="avatarSize" />
          <span class="flare-search-row__body">
            <span class="flare-search-row__title">
              <span v-for="(seg, i) in segments(item.title)" :key="i" :class="{ hit: seg.hit }">{{ seg.text }}</span>
            </span>
            <span v-if="item.subtitle" class="flare-search-row__sub">
              <span v-for="(seg, i) in segments(item.kind === 'message' ? excerpt(item.subtitle) : item.subtitle)" :key="i" :class="{ hit: seg.hit }">{{ seg.text }}</span>
            </span>
          </span>
          <span v-if="item.meta" class="flare-search-row__meta">{{ item.meta }}</span>
          <FlareGlyph class="flare-search-row__chevron" icon="chevron-right" size="sm" aria-hidden="true" />
        </button>
        <button
          v-if="(group.total && group.total > group.items.length) || group.hasMore"
          type="button"
          class="flare-search-more"
          @click="emit('viewAll', group.kind)"
        >
          {{ group.total && group.total > group.items.length ? t("search.viewAll", { count: group.total }) : t("search.viewMore") }}
        </button>
      </section>
    </template>
    <FlareEmptyState v-else :title="t('search.empty')" :description="emptyText || t('search.emptyHint')" icon="search" />
    <button v-if="showLookup" type="button" class="flare-search-row flare-search-lookup" @click="emit('lookup')">
      <span class="flare-search-row__icon" aria-hidden="true"><FlareGlyph icon="globe" :size="20" /></span>
      <span class="flare-search-row__body">
        <span class="flare-search-row__title">{{ lookupText }}</span>
        <span v-if="lookupHint" class="flare-search-row__sub">{{ lookupHint }}</span>
      </span>
      <FlareGlyph class="flare-search-row__chevron" icon="chevron-right" size="sm" aria-hidden="true" />
    </button>
  </div>
</template>

<style scoped>
/* `--flare-search-gutter`: a panel that is the page sets it, so labels, rows and the more row share the
   page's edge; anywhere else they keep their own. */
.flare-search-results {
  display: flex;
  flex-direction: column;
}
.flare-search-results--palette { padding: var(--flare-size-spacing-xs) 9px var(--flare-size-spacing-md); }
.flare-search-group__label {
  display: flex;
  align-items: flex-end;
  min-height: 34px;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-sm) var(--flare-search-gutter, 18px) 5px;
  font-size: var(--flare-size-font-size-md);
  font-weight: 500;
  color: var(--flare-color-text-secondary);
}
.flare-search-results--palette .flare-search-group__label {
  min-height: 0;
  padding: var(--flare-size-spacing-md) 10px 5px;
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-text-list-row-line-height);
}
.flare-search-row {
  box-sizing: border-box;
  width: 100%;
  min-width: 0;
  min-height: 57px;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: var(--flare-size-spacing-md) var(--flare-search-gutter, 18px);
  border: none;
  background: transparent;
  color: var(--flare-color-text-primary);
  font: inherit;
  cursor: pointer;
  text-align: left;
  transition: background var(--flare-transition-fast);
}
.flare-search-results--palette .flare-search-row {
  min-height: 54px;
  gap: 11px;
  padding: 7px var(--flare-size-spacing-md);
  border-radius: var(--flare-size-radius-md);
}
.flare-search-row:hover { background: var(--flare-color-bg-hover); }
.flare-search-row:focus-visible,
.flare-search-more:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
  background: var(--flare-color-bg-hover);
}
/* Palette: the row Return opens wears the selection — the selected row until a row takes focus. */
.flare-search-results--palette:not(:focus-within) .flare-search-row.is-default,
.flare-search-results--palette .flare-search-row:focus-visible {
  outline: none;
  background: var(--flare-color-bg-selected);
}
.flare-search-results--palette:not(:focus-within) .is-default .flare-search-row__title,
.flare-search-results--palette .flare-search-row:focus-visible .flare-search-row__title {
  color: var(--flare-color-primary-text);
  font-weight: 600;
}
.flare-search-results--palette:not(:focus-within) .is-default .flare-search-row__chevron,
.flare-search-results--palette .flare-search-row:focus-visible .flare-search-row__chevron { color: var(--flare-color-primary-text); }
.flare-search-row__icon {
  display: grid;
  flex: none;
  place-items: center;
  width: 20px;
  color: var(--flare-color-text-primary);
}
.flare-search-row__body {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.flare-search-row__title {
  font-size: var(--flare-size-font-size-2xl);
  line-height: 1.4;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-search-row__sub {
  font-size: var(--flare-size-font-size-lg);
  line-height: 1.45;
  color: var(--flare-color-text-secondary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-search-results--list .flare-search-row--message .flare-search-row__body { gap: 3px; }
.flare-search-results--list .flare-search-row--message :is(.flare-search-row__title, .flare-search-row__sub) {
  line-height: var(--flare-text-list-row-line-height);
}
.flare-search-results--palette .flare-search-row__title { font-size: var(--flare-size-font-size-xl); }
.flare-search-results--palette .flare-search-row__sub { font-size: var(--flare-size-font-size-md); }
.flare-search-row__title .hit,
.flare-search-row__sub .hit {
  color: var(--flare-color-primary-text);
  font-weight: 600;
}
.flare-search-results--palette:not(:focus-within) .is-default .hit,
.flare-search-results--palette .flare-search-row:focus-visible .hit { text-decoration: underline; text-underline-offset: 3px; }
.flare-search-row__meta {
  flex: 0 0 auto;
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-text-secondary);
}
.flare-search-row__chevron { flex: none; color: var(--flare-color-text-secondary); }
.flare-search-more {
  min-height: var(--flare-size-layout-touch-target-min, 44px);
  width: 100%;
  padding: var(--flare-size-spacing-sm) var(--flare-search-gutter, 18px);
  border: none;
  border-radius: var(--flare-size-radius-md);
  background: transparent;
  color: var(--flare-color-primary-text);
  font: inherit;
  font-size: var(--flare-size-font-size-md);
  text-align: left;
  cursor: pointer;
}
.flare-search-results--palette .flare-search-more { padding-inline: var(--flare-size-spacing-md); }
.flare-search-more:hover { text-decoration: underline; }
@media (prefers-reduced-motion: reduce) { .flare-search-row { transition: none; } }
</style>
