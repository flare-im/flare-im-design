<script setup lang="ts">
import { useReducedMotion, vFlareMotion } from "../../composables/motion";
import { computed, ref, watch, type Component } from "vue";
import FlareFilterTabs from "../general/FlareFilterTabs.vue";
import FlareGlyph from "../general/FlareGlyph.vue";
import FlareSkeleton from "../general/FlareSkeleton.vue";
import { nextComposerActionTile } from "./actionPanelKeyboard";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { flareIcons, flareTileTone, type FlareTileTone } from "../../shared/icons";
import {
  FLARE_COMPOSER_ACTION_ICONS,
  FLARE_DEFAULT_COMPOSER_ACTION_IDS,
  labelComposerActions,
  resolveComposerActionIcon,
  resolveComposerActions,
  type FlareComposerAction,
  type FlareComposerCapabilities,
} from "../../shared/contracts/composer";
/** `icon` is a semantic glyph name (shared with the native kits) or, for Vue hosts, any icon component. */
export type FlareComposerActionItem = FlareComposerAction<string | Component> & { tone?: string };
/** `mobile` pages the grid sideways; `desktop` shows at most `rows` rows and scrolls the rest. */
export type FlareComposerPanelFormFactor = "mobile" | "desktop";

/**
 * The composer's attachment / feature grid (下方功能区). The host either passes
 * its own `actions` (unified `id` table shared with the native kits) or keeps
 * the built-in default set. A unified id without a label is labelled from the
 * strings provider, so built-in items of a composer menu pass through as they
 * come; an icon that is not a registry name draws the generic `plugin` glyph
 * (`resolveComposerActionIcon`). Each tap emits `action(action)`. A composable part: reveal it
 * under the input, or present it in a sheet — this is the one grid; the message
 * long-press sheet is MessageActionSheet.
 *
 * Items are ordered by `order`, then by position. On a phone the grid pages sideways,
 * `rows` × `columns` per page, with page dots; on a desktop it shows at most `rows` rows
 * and scrolls inside the panel. A new list is diffed by id: the page stays where it was,
 * tiles that remain move to their new place, new ones fade in (150 ms) and removed ones go at once.
 */
const props = withDefaults(
  defineProps<{
    actions?: FlareComposerActionItem[];
    capabilities?: FlareComposerCapabilities;
    columns?: number;
    formFactor?: FlareComposerPanelFormFactor;
    /** Rows per page on a phone (default 2), most rows shown on a desktop (default 3). */
    rows?: number;
    /** Plugin items are still loading: one row of Skeleton squares stands in for them, so the panel opens at once (§4.1). */
    loading?: boolean;
  }>(),
  { actions: undefined, capabilities: undefined, columns: 4, formFactor: "mobile", rows: undefined, loading: false },
);
const emit = defineEmits<{ (e: "action", action: FlareComposerActionItem): void }>();
const { t } = useFlareI18nOptional();

const defaults: FlareComposerActionItem[] = FLARE_DEFAULT_COMPOSER_ACTION_IDS.map((id) => ({
  id, icon: FLARE_COMPOSER_ACTION_ICONS[id], kind: "feature",
}));
const isIconName = (name: string): boolean => Object.prototype.hasOwnProperty.call(flareIcons, name);
function glyphFor(action: FlareComposerActionItem): string {
  return resolveComposerActionIcon(action, isIconName);
}
const TILE_TONES: readonly string[] = ["green", "blue", "amber", "orange", "red", "violet"];
/** The badge's tint (`tile.<tone>.*`): the item's own tone when it names one, else its glyph's (photo green, file amber…). */
function toneFor(action: FlareComposerActionItem): FlareTileTone {
  return action.tone && TILE_TONES.includes(action.tone) ? action.tone as FlareTileTone : flareTileTone(glyphFor(action));
}
const available = computed(() => labelComposerActions<FlareComposerActionItem>(resolveComposerActions<string | Component>({
  defaults,
  actions: props.actions,
  capabilities: props.capabilities,
}), t));

const filter = ref("");
const group = (item: FlareComposerActionItem) => item.group ??
  (item.kind !== "plugin" && defaults.some(action => action.id === item.id) ? "attachment" : undefined);
const filters = computed(() => {
  const groups = new Set(available.value.map(group));
  return groups.has("attachment") && groups.has("interaction");
});
const resolvedActions = computed(() => !filters.value || !filter.value ? available.value :
  available.value.filter(item => group(item) === filter.value));
const paged = computed(() => props.formFactor === "mobile");
const rowCount = computed(() => Math.max(1, props.rows ?? (paged.value ? 2 : 3)));
type Tile = FlareComposerActionItem | { id: string; skeleton: true };
// Placeholders page like the items they stand in for; they are never actions.
const tiles = computed<Tile[]>(() => props.loading && !filter.value
  ? [...resolvedActions.value, ...Array.from({ length: props.columns }, (_, index) => ({ id: `\u0000skeleton-${index}`, skeleton: true as const }))]
  : resolvedActions.value);
const isSkeleton = (tile: Tile): tile is { id: string; skeleton: true } => "skeleton" in tile;
const isAction = (tile: Tile): tile is FlareComposerActionItem => !isSkeleton(tile);
const pages = computed(() => {
  if (!paged.value) return [tiles.value];
  const size = rowCount.value * props.columns;
  const out: Tile[][] = [];
  for (let start = 0; start < tiles.value.length; start += size) {
    out.push(tiles.value.slice(start, start + size));
  }
  return out;
});

// The scroller owns the position (swipe, a focused tile scrolled into view, a dot); the
// page only mirrors it. A shorter list clamps instead of jumping back to the first page.
const scroller = ref<HTMLElement | null>(null);
const page = ref(0);
const reduced = useReducedMotion();
const added = ref<string>();
watch(resolvedActions, (next, previous) => {
  const old = new Set(previous.map(item => item.id));
  const additions = next.filter(item => !old.has(item.id));
  added.value = next.length === previous.length + 1 && additions.length === 1 ? additions[0].id : undefined;
});
let target: number | undefined;
watch(reduced, active => {
  if (active && target !== undefined) goTo(Math.min(target, pages.value.length - 1));
});
watch([filters, filter, () => JSON.stringify(resolvedActions.value.map(item => item.id))], ([active], [previous]) => {
  if (!active && !previous) return;
  if (!active) filter.value = "";
  page.value = 0;
  const pane = scroller.value;
  if (pane) {
    pane.scrollLeft = 0;
    pane.querySelectorAll(".flare-action-panel__grid").forEach(grid => { grid.scrollTop = 0; });
  }
});
watch(() => pages.value.length, (count) => {
  if (page.value > count - 1) page.value = Math.max(0, count - 1);
});
function onScroll(): void {
  const el = scroller.value;
  if (!el || el.clientWidth === 0) return;
  page.value = Math.min(pages.value.length - 1, Math.round(el.scrollLeft / el.clientWidth));
}
function goTo(index: number): void {
  page.value = index;
  const el = scroller.value;
  if (!el) return;
  target = reduced.value ? undefined : index;
  el.scrollTo?.({ left: index * el.clientWidth, behavior: reduced.value ? "auto" : "smooth" });
}

// P6-5: arrows move between tiles, Enter runs the focused one (a native button), Escape belongs to the host.
function onKeydown(event: KeyboardEvent): void {
  const panel = event.currentTarget as HTMLElement;
  const tiles = Array.from(panel.querySelectorAll<HTMLElement>(".flare-action-panel__tile"));
  const from = tiles.indexOf(document.activeElement as HTMLElement);
  if (from < 0) return;
  const enabled = tiles.map((tile) => tile instanceof HTMLButtonElement && !tile.disabled);
  const rtl = getComputedStyle(panel).direction === "rtl";
  const to = nextComposerActionTile(enabled, props.columns, from, event.key, rtl);
  if (event.key.startsWith("Arrow")) event.preventDefault();
  if (to !== from) tiles[to]?.focus();
}

function select(action: FlareComposerActionItem): void {
  if (action.enabled === false) return;
  emit("action", action);
}
</script>

<template>
  <div
    class="flare-action-panel"
    role="group"
    :aria-label="t('composer.features')"
    :aria-busy="loading || undefined"
    :data-form-factor="formFactor"
    :style="{ '--flare-action-panel-columns': columns, '--flare-action-panel-rows': rowCount }"
    @keydown="onKeydown"
  >
    <FlareFilterTabs
      v-if="filters" :aria-label="t('composer.features')" :model-value="filter" @change="filter = $event"
      :options="[
        { value: '', label: t('composer.filterAll') },
        { value: 'attachment', label: t('composer.filterAttachments') },
        { value: 'interaction', label: t('composer.filterInteractions') },
      ]"
    />
    <div
      ref="scroller"
      class="flare-action-panel__pages"
      @scroll.passive="onScroll"
      @scrollend="target = undefined"
      @wheel.passive="target = undefined"
      @pointerdown="target = undefined"
    >
      <div
        v-for="(items, index) in pages"
        :key="index"
        class="flare-action-panel__grid"
        :role="paged ? 'group' : undefined"
        :aria-label="paged && pages.length > 1 ? t('composer.page', { page: index + 1 }) : undefined"
      >
        <button
          v-for="a in items.filter(isAction)"
          :key="a.id"
          v-flare-motion="added === a.id ? { key: a.id, kind: 'peer', appear: true } : undefined"
          type="button"
          class="flare-action-panel__tile"
          :data-action-id="a.id"
          :data-tone="a.tone || undefined"
          :disabled="a.enabled === false"
          :title="a.disabledReason || a.label"
          :aria-label="a.accessibilityLabel || a.label"
          :aria-description="a.enabled === false ? a.disabledReason : undefined"
          @click="select(a)"
        >
          <span class="flare-action-panel__ico" :style="{ '--flare-action-tile-bg': `var(--flare-color-tile-${toneFor(a)}-background)`, '--flare-action-tile-fg': `var(--flare-color-tile-${toneFor(a)}-foreground)` }">
            <component :is="a.icon" v-if="a.icon && typeof a.icon !== 'string'" />
            <FlareGlyph v-else :icon="glyphFor(a)" :size="24" />
          </span>
          <span class="flare-action-panel__label">{{ a.label }}</span>
          <span v-if="a.badge" class="flare-action-panel__badge">{{ a.badge }}</span>
          <small v-if="a.hint" class="flare-action-panel__hint">{{ a.hint }}</small>
        </button>
        <span v-for="s in items.filter(isSkeleton)" :key="s.id" class="flare-action-panel__tile is-skeleton" aria-hidden="true" data-action-skeleton="true">
          <FlareSkeleton variant="tile" />
        </span>
      </div>
    </div>
    <nav v-if="paged && pages.length > 1" class="flare-action-panel__dots">
      <button
        v-for="(_, index) in pages"
        :key="index"
        type="button"
        :aria-label="t('composer.page', { page: index + 1 })"
        :aria-current="page === index ? 'page' : undefined"
        @click="goTo(index)"
      ><span /></button>
    </nav>
  </div>
</template>

<style scoped>
/* The prototype's 聊天工具 grid: 81 tall tiles 10 apart (4 across), a tinted 44 badge over a 13/500 label. */
.flare-action-panel {
  --flare-action-panel-gap: var(--flare-size-spacing-2sm);
  --flare-action-panel-row: 81px;
  padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-2sm) 18px;
  background: var(--flare-color-bg-primary);
}
.flare-action-panel__grid {
  display: grid;
  grid-template-columns: repeat(var(--flare-action-panel-columns), minmax(0, 1fr));
  grid-auto-rows: var(--flare-action-panel-row);
  row-gap: var(--flare-action-panel-gap);
  column-gap: var(--flare-size-spacing-xs);
}
/* Desktop: at most `rows` rows, the rest scrolls inside the panel. */
.flare-action-panel[data-form-factor="desktop"] .flare-action-panel__pages {
  max-height: calc(var(--flare-action-panel-rows) * var(--flare-action-panel-row) + (var(--flare-action-panel-rows) - 1) * var(--flare-action-panel-gap));
  overflow-y: auto;
  overscroll-behavior: contain;
}
/* Phone: one page per snap point; every page keeps the full height so the panel never jumps. */
.flare-action-panel[data-form-factor="mobile"] .flare-action-panel__pages {
  display: flex;
  overflow-x: auto;
  scroll-snap-type: x mandatory;
  overscroll-behavior-x: contain;
  scrollbar-width: none;
}
.flare-action-panel[data-form-factor="mobile"] .flare-action-panel__pages::-webkit-scrollbar { display: none; }
.flare-action-panel[data-form-factor="mobile"] .flare-action-panel__grid {
  flex: 0 0 100%;
  grid-template-rows: repeat(var(--flare-action-panel-rows), var(--flare-action-panel-row));
  scroll-snap-align: start;
  scroll-snap-stop: always;
}
.flare-action-panel__tile {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-2xs);
  min-width: 0;
  min-height: var(--flare-size-layout-touch-target-min);
  padding: var(--flare-size-spacing-2xs) 0;
  border: none;
  border-radius: var(--flare-size-radius-md);
  color: var(--flare-color-text-primary);
  background: none;
  font-family: inherit;
  cursor: pointer;
}
.flare-action-panel__tile:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
/* A loading plugin tile: the icon square and a short label bar, in the kit Skeleton's tint (still under reduced motion). */
.flare-action-panel__tile.is-skeleton { cursor: default; }
.flare-action-panel__ico {
  flex: none;
  width: var(--flare-size-component-action-tile-size);
  height: var(--flare-size-component-action-tile-size);
  border-radius: 11px;
  color: var(--flare-action-tile-fg);
  background: var(--flare-action-tile-bg);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: var(--flare-size-font-size-5xl);
}
.flare-action-panel__label {
  max-width: 100%;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: var(--flare-size-font-size-md);
  font-weight: 500;
  line-height: 1.48;
  color: inherit;
}
.flare-action-panel__ico :deep(svg) { width: 24px; height: 24px; }
.flare-action-panel__badge,
.flare-action-panel__hint { color: var(--flare-color-text-tertiary); font-size: var(--flare-size-font-size-xs); }
.flare-action-panel__tile:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-action-panel__dots { display: flex; justify-content: center; min-height: var(--flare-size-layout-touch-target-min); margin-top: var(--flare-size-spacing-xs); }
.flare-action-panel__dots button { display: flex; align-items: center; justify-content: center; width: var(--flare-size-layout-touch-target-min); min-height: var(--flare-size-layout-touch-target-min); padding: var(--flare-size-spacing-sm); border: 0; background: transparent; cursor: pointer; }
.flare-action-panel__dots span { display: block; width: 5px; height: 5px; border-radius: var(--flare-size-radius-full, 999px); background: var(--flare-color-border-primary); transition: width var(--flare-component-motion-fast); }
.flare-action-panel__dots [aria-current] span { width: 12px; background: var(--flare-color-primary); }
.flare-action-panel__dots button:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
</style>
