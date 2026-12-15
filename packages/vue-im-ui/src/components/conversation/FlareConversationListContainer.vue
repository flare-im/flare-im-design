<script setup lang="ts">
import { computed, getCurrentInstance, provide, ref, watch } from "vue";
import { flareSearchFilters } from "../../shared/search-filters";
import { vFlareMotion } from "../../composables/motion";
import { flareViewPresentation, type FlareViewState } from "../../shared/contracts/application";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareSkeleton from "../general/FlareSkeleton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";

const props = withDefaults(defineProps<{
  state?: FlareViewState<readonly unknown[]>;
  filterKey?: string;
  loadingMore?: boolean;
  label?: string;
  retryLabel?: string;
  /** The failed list's second line ("请稍后再试，你可以继续使用其他页面。") under `state.error`. */
  errorDescription?: string;
  loadMoreLabel?: string;
  /** Share the inset for a workbench search entry and its filters. */
  appearance?: "default" | "workspace";
  /** Use the grouped page background when the scrollable rows sit on a canvas. */
  surface?: "surface" | "canvas";
  /** The container's own words for an empty list; `state.emptyTitle` overrides it per state. */
  emptyTitle?: string;
  /**
   * A refresh asked for through `refresh` is running: the indicator stays at the top of the list and the pull does not
   * ask again until it clears.
   */
  refreshing?: boolean;
}>(), { state: () => ({ status: "ready" }), surface: "surface", loadingMore: false, label: "", retryLabel: "", errorDescription: "", loadMoreLabel: "", emptyTitle: "", refreshing: false });
const emit = defineEmits<{
  (event: "retry"): void;
  (event: "loadMore"): void;
  /**
   * Fresh data, asked for by pulling the top of the list down on touch. There is no refresh key: a list recovers
   * through the retry of its failure state. Only while bound, and only over rows (a loading, empty or failed list has
   * its own states). The host reports the running refresh through `refreshing`.
   */
  (event: "refresh"): void;
}>();
const instance = getCurrentInstance();
const { t } = useFlareI18nOptional();
const canRetry = computed(() => Boolean(instance?.vnode.props?.onRetry));
const canLoadMore = computed(() => props.state.hasMore && !props.loadingMore && Boolean(instance?.vnode.props?.onLoadMore));
/** Rows, rows under a banner, or a state of its own — one rule, shared with the other three kits. */
const presentation = computed(() => flareViewPresentation(props.state.status, props.state.stale));
const awaitingFirstRows = ref(props.state.status === "loading" && !props.state.stale);
watch(() => props.state.status, (status) => {
  if (status === "ready" || status === "empty") awaitingFirstRows.value = false;
});

// ── refresh: pull on touch ─────────────────────────────────────────────────────────────────────────────────
/** Read at render time, so a host that binds `refresh` later gets the gesture. */
const filters = ref<HTMLElement>();
const search = ref<HTMLElement>();
if (props.filterKey !== undefined) provide(flareSearchFilters, filters);
function keepQueryFocus(event: MouseEvent) {
  if (props.filterKey !== undefined && event.button === 0 && search.value?.contains(document.activeElement)) event.preventDefault();
}

function canRefresh(): boolean {
  return Boolean(instance?.vnode.props?.onRefresh) && presentation.value !== "state";
}
const PULL_THRESHOLD = 64;
const PULL_MAX = 96;
const body = ref<HTMLElement | null>(null);
const pull = ref(0);
let pullStartY: number | null = null;
const armed = computed(() => pull.value >= PULL_THRESHOLD);
const indicatorText = computed(() => {
  if (props.refreshing) return t("listRefresh.refreshing");
  return armed.value ? t("listRefresh.release") : t("listRefresh.pull");
});
function onTouchStart(event: TouchEvent): void {
  pullStartY = null;
  pull.value = 0;
  if (!canRefresh() || props.refreshing || event.touches?.length !== 1 || (body.value?.scrollTop ?? 0) > 0) return;
  pullStartY = event.touches[0]?.clientY ?? null;
}
function onTouchMove(event: TouchEvent): void {
  if (pullStartY === null) return;
  if (event.touches.length !== 1 || (body.value?.scrollTop ?? 0) > 0) {
    pullStartY = null;
    pull.value = 0;
    return;
  }
  const dy = (event.touches?.[0]?.clientY ?? pullStartY) - pullStartY;
  if (dy <= 0) {
    pull.value = 0;
    return;
  }
  // Resist the finger: half its travel, up to the cap.
  pull.value = Math.min(PULL_MAX, dy / 2);
  if (event.cancelable) event.preventDefault();
}
function onTouchEnd(event: TouchEvent): void {
  if (pullStartY === null) return;
  pullStartY = null;
  const fire = armed.value && event.type === "touchend";
  pull.value = 0;
  if (fire && canRefresh() && !props.refreshing) emit("refresh");
}
</script>

<template>
  <section class="flare-list-container" :data-appearance="appearance" :data-surface="surface" :aria-label="label || undefined">
    <div v-if="$slots.header" class="flare-list-container__header"><slot name="header" /></div>
    <div v-if="$slots.search" ref="search" class="flare-list-container__search"><slot name="search" /></div>
    <div v-if="$slots.filters" ref="filters" class="flare-list-container__filters" @mousedown="keepQueryFocus"><slot name="filters" /></div>
    <div v-if="$slots.status" class="flare-list-container__status"><slot name="status" /></div>
    <div v-if="$slots.pinned && state.status === 'ready'" class="flare-list-container__pinned"><slot name="pinned" /></div>
    <div
      ref="body"
      v-flare-motion="{ key: awaitingFirstRows || filterKey || false, kind: 'peer' }"
      class="flare-list-container__body"
      :aria-busy="state.status === 'loading' || refreshing || undefined"
      @touchstart.passive="onTouchStart"
      @touchmove="onTouchMove"
      @touchend.passive="onTouchEnd"
      @touchcancel.passive="onTouchEnd"
    >
      <div
        v-if="canRefresh() && (pull > 0 || refreshing)"
        class="flare-list-container__pull"
        :class="{ 'is-armed': armed, 'is-refreshing': refreshing }"
        :style="{ height: `${refreshing ? PULL_THRESHOLD / 1.5 : pull}px` }"
        role="status"
        data-list-pull="true"
      >{{ indicatorText }}</div>
      <template v-if="presentation === 'state'">
        <FlareSkeleton v-if="state.status === 'loading'" variant="conversation" :rows="8" role="status" />
        <FlareEmptyState v-else-if="state.status === 'empty'" class="flare-list-container__state" :title="state.emptyTitle || emptyTitle" />
        <!-- 一条都没有、而且是失败：这一屏上没有别的东西了，所以失败本身就是这一屏的内容。
             改前这里只画一条横幅，下面留一整片空白 —— 空列表有完整空态，彻底加载不出来
             反而只有一条细带，更严重的状态给了更弱的表达，而且恢复入口是带子右端的一个小链接。
             读不出不是警报：中性的 cloud-off 主色图标，一颗主按钮（原型 #start-error-error）。 -->
        <FlareEmptyState
          v-else-if="state.status === 'error'"
          class="flare-list-container__state"
          icon="cloud-off"
          :title="state.error || ''"
          :description="errorDescription || undefined"
          :action-text="canRetry ? retryLabel : undefined"
          @action="emit('retry')"
        />
        <FlareStatusBanner v-else :tone="'neutral'" :text="state.error || ''" :action-text="canRetry ? retryLabel : undefined" @action="emit('retry')" />
      </template>
      <template v-else>
        <!-- A failed refresh over rows worth keeping: the failure is a banner, the rows stay readable. -->
        <FlareStatusBanner
          v-if="presentation === 'contentWithNotice'"
          class="flare-list-container__stale"
          :tone="state.status === 'error' ? 'danger' : 'neutral'"
          :text="state.error || ''"
          :action-text="canRetry ? retryLabel : undefined"
          @action="emit('retry')"
        />
        <slot />
      </template>
    </div>
    <div v-if="$slots.archived && state.status === 'ready'" class="flare-list-container__archived"><slot name="archived" /></div>
    <button v-if="canLoadMore" type="button" class="flare-list-container__more" @click="emit('loadMore')"><slot name="loadMore">{{ loadMoreLabel }}</slot></button>
    <div v-if="loadingMore" class="flare-list-container__loading-more" role="status"><FlareSkeleton variant="conversation" :rows="1" /></div>
    <footer v-if="$slots.footer" class="flare-list-container__footer"><slot name="footer" /></footer>
  </section>
</template>

<style scoped>
.flare-list-container { display: flex; flex-direction: column; width: 100%; height: 100%; min-width: 0; min-height: 0; overflow: hidden; box-sizing: border-box; background: var(--flare-color-bg-primary); }
.flare-list-container[data-surface="canvas"] { background: var(--flare-color-bg-secondary); }
.flare-list-container__header,
.flare-list-container__search,
.flare-list-container__filters,
.flare-list-container__status,
.flare-list-container__pinned,
.flare-list-container__archived,
.flare-list-container__footer { flex: none; }
.flare-list-container__filters { padding-inline: var(--flare-size-spacing-sm); }
.flare-list-container__filters:first-child { padding-inline-start: 0; }
/* Entry rows placed above the list (a settings list, full-bleed) carry the rows' own inset, not the tabs': the list is
   pulled out over the padding, since :has() is past the Firefox 113 floor. */
.flare-list-container:not([data-appearance="workspace"]) > .flare-list-container__filters > :deep(.flare-settings) { margin-inline: calc(-1 * var(--flare-size-spacing-sm)); }
.flare-list-container:not([data-appearance="workspace"]) > .flare-list-container__filters:first-child > :deep(.flare-settings) { margin-inline-start: 0; }
/* Workspace: the search entry sits 16 in under the header; the filter bar spans the column and draws its own rule. */
.flare-list-container[data-appearance="workspace"] .flare-list-container__search {
  margin: var(--flare-size-spacing-3xs) var(--flare-size-spacing-lg) 0;
}
.flare-list-container[data-appearance="workspace"] .flare-list-container__filters { padding-inline: 0; }
/* A list's empty or failed state sits a little below the top, not glued to the filters. */
.flare-list-container__state { margin-block-start: 12vh; }
.flare-list-container__body { flex: 1; min-width: 0; min-height: 0; overflow-x: hidden; overflow-y: auto; overscroll-behavior-y: contain; }
/* Pull to refresh: the band grows with the finger and says what letting go will do. */
.flare-list-container__pull {
  display: flex;
  align-items: flex-end;
  justify-content: center;
  overflow: hidden;
  padding-bottom: var(--flare-size-spacing-xs);
  box-sizing: border-box;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-tertiary);
}
.flare-list-container__pull.is-armed,
.flare-list-container__pull.is-refreshing { color: var(--flare-color-text-secondary); }
@media (prefers-reduced-motion: no-preference) {
  .flare-list-container__pull:not(.is-refreshing) { transition: height var(--flare-transition-fast); }
}
.flare-list-container__more { min-height: var(--flare-size-layout-touch-target); border: 0; border-top: 1px solid var(--flare-color-border-secondary); color: var(--flare-color-text-link); background: var(--flare-color-bg-primary); cursor: pointer; }
.flare-list-container__more:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-list-container__loading-more { flex: none; padding: var(--flare-size-spacing-sm); }
</style>
