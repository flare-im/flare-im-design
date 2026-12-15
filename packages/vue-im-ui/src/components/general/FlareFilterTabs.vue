<script lang="ts">
import type { Component } from "vue";

export interface FlareFilterTabOption {
  value: string;
  label: string;
  badge?: number;
  /** There are more than `badge` (the server had more than it counted): the badge reads 99+ (spec/count-badge-vectors.json). */
  badgeMore?: boolean;
  /** Optional leading icon (any Vue component, e.g. a `@vicons` glyph). */
  icon?: Component;
}
</script>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, ref, watch, type CSSProperties } from "vue";
import { animateFlare, stopMotion } from "../../composables/motion";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { flareCountBadgeDrawn, flareCountBadgeText } from "../../shared/contracts/count-badge";

// Replaces per-app filter rows. Grid mode keeps every option visible in a
// fixed-width pane instead of introducing horizontal scrolling.
const props = withDefaults(defineProps<{
  options: FlareFilterTabOption[];
  layout?: "scroll" | "wrap" | "grid";
  columns?: number;
  ariaLabel?: string;
  /**
   * `filled`(默认)每个选项各是一颗带底色的药丸 —— 适合浮在内容上的筛选条。
   * `quiet` 只有文字和一道下划线:一条常驻在列表顶上的筛选,摆成一排带底色的药丸时,
   * 会和它上面的搜索框叠成两排同色圆角,一屏里最先看见的是三块灰底而不是列表本身。
   *
   * 与 FlareSearchBar 的 `appearance` 是同一套词(filled / quiet):问的是同一个问题 ——
   * 这个控件自己画不画一块面。所以两边必须用同一个词,不能一边叫 chip 一边叫 filled。
   */
  appearance?: "filled" | "quiet";
  /**
   * `md`(默认)是独立成段的一行筛选。
   * `lg` 只给 quiet:宽屏列表顶上那条兼作页头的筛选 —— 15px 标签、整条 60 高(layout.headerHeight)、下划线 24。
   * `sm` 是**辅助条件**的紧凑胶囊:搜索页那种「输入框下面跟一排类型」的位置 ——
   * 默认尺寸在那里一颗 48 高、两排就吃掉近百像素,读起来像一排大按钮而不是筛选条件。
   * 视觉box 收到 30,触达区由 ::after 撑到触达目标(48,与 FlareButton 同一套做法);这一排自己是滚动容器,
   * 所以容器要给 ::after 留出高度(见样式),否则撑出去的部分会被它自己裁掉。
   */
  size?: "md" | "sm" | "lg";
  /**
   * false while what the tabs filter is loading: the row dims to the disabled opacity and takes no picks until it is
   * enabled again (a plugin page's filters while it refreshes or loads more).
   */
  enabled?: boolean;
}>(), { layout: "scroll", columns: 4, ariaLabel: undefined, appearance: "filled", size: "md", enabled: true });
const { t } = useFlareI18nOptional();
const active = defineModel<string>({ default: "" });
const emit = defineEmits<{ (e: "change", value: string): void }>();
/** `trailing`: keys after the tabs on the same bar (a scope filter), outside the tablist and under the same rule. */
defineSlots<{ trailing?(): unknown }>();

const layoutStyle = computed<CSSProperties>(() => ({
  "--flare-filter-columns": String(Math.max(1, Math.floor(props.columns))),
} as CSSProperties));
const tabStop = computed(() => props.options.find((option) => option.value === active.value) ?? props.options[0]);
const list = ref<HTMLElement>();
const line = () => list.value?.querySelector<HTMLElement>(".flare-filter-tab__line");
function center(el: HTMLElement) {
  const { left, width } = el.getBoundingClientRect();
  return left + width / 2;
}

// Measure the outgoing rule in flight. The new one stays centered by CSS on resize,
// badge updates and font changes, including unequal-width and RTL tabs.
watch(active, async (target) => {
  const previous = line();
  if (!previous) return;
  const start = center(previous);
  stopMotion(previous);
  await nextTick();
  const next = line();
  if (!next || active.value !== target) return;
  const distance = start - center(next);
  if (distance) animateFlare(next, { translate: `${distance}px` }, "normal");
});
onBeforeUnmount(() => {
  const current = line();
  if (current) stopMotion(current);
});

function select(value: string): void {
  if (!props.enabled) return;
  active.value = value;
  emit("change", value);
}

function onKeydown(event: KeyboardEvent): void {
  if (!props.enabled || event.defaultPrevented || event.isComposing || event.altKey || event.ctrlKey || event.metaKey) return;
  const { key, currentTarget } = event;
  if (key !== "ArrowLeft" && key !== "ArrowRight" && key !== "Home" && key !== "End") return;
  const list = currentTarget as HTMLElement;
  const tabs = Array.from(list.querySelectorAll<HTMLButtonElement>(":scope > .flare-filter-tab"));
  const current = tabs.indexOf(event.target as HTMLButtonElement);
  if (current < 0) return;

  const forward = (key === "ArrowRight") !== (getComputedStyle(list).direction === "rtl");
  const next =
    key === "Home" ? 0
    : key === "End" ? tabs.length - 1
    : (current + (forward ? 1 : -1) + tabs.length) % tabs.length;
  event.preventDefault();
  tabs[next].focus();
  if (next !== current) select(props.options[next].value);
}
</script>

<template>
  <div
    class="flare-filter-tabs"
    :class="[`flare-filter-tabs--${layout}`, `flare-filter-tabs--${appearance}`, `flare-filter-tabs--size-${size}`, { 'is-disabled': !enabled }]"
    :style="layoutStyle"
  >
    <div ref="list" class="flare-filter-tabs__list" role="tablist" :aria-label="ariaLabel ?? t('common.filters')" @keydown="onKeydown">
      <button
        v-for="option in options"
        :key="option.value"
        type="button"
        role="tab"
        class="flare-filter-tab"
        :class="{ 'flare-filter-tab--active': active === option.value }"
        :aria-selected="active === option.value"
        :tabindex="option === tabStop ? 0 : -1"
        :disabled="!enabled"
        @click="select(option.value)"
      >
        <component :is="option.icon" v-if="option.icon" class="flare-filter-tab__icon" />
        {{ option.label }}
        <span v-if="flareCountBadgeDrawn(option.badge, option.badgeMore)" class="flare-filter-tab__badge">{{ flareCountBadgeText(option.badge, option.badgeMore) }}</span>
        <span v-if="appearance === 'quiet' && active === option.value" class="flare-filter-tab__line" aria-hidden="true" />
      </button>
    </div>
    <div v-if="$slots.trailing" class="flare-filter-tabs__trailing"><slot name="trailing" /></div>
  </div>
</template>

<style scoped>
.flare-filter-tabs {
  display: flex;
  align-items: center;
  min-width: 0;
}
.flare-filter-tabs__list {
  display: flex;
  flex: 1;
  align-items: center;
  gap: 6px;
  min-width: 0;
  overflow-x: auto;
  padding: 2px;
  scrollbar-width: none;
}
.flare-filter-tabs__list::-webkit-scrollbar {
  display: none;
}
.flare-filter-tabs__trailing {
  display: flex;
  flex: none;
  align-items: center;
  color: var(--flare-color-text-secondary);
}
/* A trailing icon key is the prototype's `.icon` on wide layouts: 38x36, radius md (a phone keeps its 44 hit area). */
.flare-filter-tabs__trailing :deep(.flare-icon-button:not(.is-phone)) {
  height: var(--flare-size-layout-control-height-md);
  min-height: max(var(--flare-size-layout-control-height-md), var(--flare-icon-button-target-min, 0px));
  border-radius: var(--flare-size-radius-md);
}

.flare-filter-tabs--wrap .flare-filter-tabs__list {
  flex-wrap: wrap;
  overflow-x: hidden;
}

.flare-filter-tabs--grid .flare-filter-tabs__list {
  display: grid;
  grid-template-columns: repeat(var(--flare-filter-columns), minmax(0, 1fr));
  gap: 4px;
  overflow: hidden;
  padding: 3px;
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
}

.flare-filter-tab {
  flex: none;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 6px var(--flare-size-spacing-2md);
  font: inherit;
  font-size: 13px;
  font-weight: 500;
  line-height: 1.2;
  color: var(--flare-color-text-secondary);
  background: var(--flare-color-bg-secondary);
  border: 1px solid transparent;
  border-radius: 999px;
  cursor: pointer;
  white-space: nowrap;
  transition:
    color var(--flare-transition-fast),
    background-color var(--flare-transition-fast);
}

.flare-filter-tab:hover {
  color: var(--flare-color-text-primary);
}

.flare-filter-tab--active {
  color: var(--flare-color-primary-text);
  background: color-mix(in srgb, var(--flare-color-primary) 12%, transparent);
  border-color: color-mix(in srgb, var(--flare-color-primary) 26%, transparent);
  font-weight: 600;
}

.flare-filter-tab__icon {
  display: inline-flex;
  width: 15px;
  height: 15px;
  flex: none;
}
.flare-filter-tab__icon :deep(svg) {
  width: 100%;
  height: 100%;
}

.flare-filter-tab__badge {
  min-width: 16px;
  height: 16px;
  padding: 0 5px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-size: 11px;
  font-weight: 600;
  color: #fff;
  background: var(--flare-color-primary);
  border-radius: 999px;
}

.flare-filter-tab:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
}

.flare-filter-tabs--grid .flare-filter-tab {
  width: 100%;
  min-width: 0;
  justify-content: center;
  padding-inline: 6px;
  overflow: hidden;
  border-radius: calc(var(--flare-size-radius-md) - 2px);
  background: transparent;
  text-overflow: ellipsis;
}

.flare-filter-tabs--grid .flare-filter-tab--active {
  border-color: transparent;
  background: var(--flare-color-bg-primary);
  box-shadow: var(--flare-shadow-sm);
}

/* A filled row's pills keep the height they are drawn at; each one's hit area reaches the touch target around it
   (::after, the same as FlareButton). The row is its own scroll container (overflow-x: auto makes overflow-y auto),
   so it carries the room the hit areas need as padding and takes it back with a negative margin: the layout still
   holds the pill plus 2px, nothing is clipped and the row never scrolls vertically. The grid and quiet rows draw a
   surface or a rule of their own and grow to the touch target on coarse pointers instead. */
.flare-filter-tabs--filled:not(.flare-filter-tabs--grid) .flare-filter-tabs__list {
  padding-block: var(--flare-size-spacing-2sm);
  margin-block: calc(var(--flare-size-spacing-3xs) - var(--flare-size-spacing-2sm));
}
.flare-filter-tabs--filled:not(.flare-filter-tabs--grid) .flare-filter-tab { position: relative; }
.flare-filter-tabs--filled:not(.flare-filter-tabs--grid) .flare-filter-tab::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: max(100%, var(--flare-size-layout-touch-target));
  height: max(100%, var(--flare-size-layout-touch-target));
}
@media (pointer: coarse) {
  .flare-filter-tabs--grid .flare-filter-tab {
    min-height: var(--flare-size-layout-touch-target);
  }
  /* Overrides the kit's coarse-pointer floor on buttons, which would grow the pill itself. */
  .flare-filter-tabs--filled:not(.flare-filter-tabs--grid) .flare-filter-tab { min-height: auto; }
}
.flare-filter-tabs.is-disabled { opacity: var(--flare-opacity-disabled); }
.flare-filter-tabs.is-disabled .flare-filter-tab { cursor: default; }

/* ── sm:辅助条件用的紧凑胶囊 ────────────────────────────────────────────────
   视觉 30 高、12px 字、10px 内距,一排放得下更多条件,结果也能早一百多像素出现。
   触达区不缩:与 md 相同,::after 把命中区撑到触达区大小(见上面 filled 那一段),
   容器的内距与负外距让版面仍只占 36。这里要显式写 min-height 压过 (pointer: coarse) 的地板。 */
.flare-filter-tabs--size-sm .flare-filter-tab {
  position: relative;
  min-height: 30px;
  padding: 0 var(--flare-size-spacing-sm);
  font-size: var(--flare-size-font-size-sm);
  font-weight: 500;
  line-height: 30px;
}
@media (pointer: coarse) {
  .flare-filter-tabs--size-sm .flare-filter-tab { min-height: 30px; }
}
.flare-filter-tabs--size-sm .flare-filter-tab--active { font-weight: 600; }
.flare-filter-tabs--size-sm .flare-filter-tab__badge { min-width: 14px; height: 14px; padding: 0 4px; font-size: var(--flare-size-font-size-2xs); }

/* ── quiet:文字 + 下划线 ─────────────────────────────────────────────────────
   常驻在列表顶上的那条筛选。不画药丸,所以它不会和上面的搜索框叠成两排灰圆角;
   选中用颜色 + 字重 + 一道下划线三重表达,不只靠颜色。整条一道全宽底线(连着 trailing),
   标签 14px、间距 20(--flare-filter-tabs-gap)、首项与行头像同一左缘 18(--flare-filter-tabs-inset),下划线 22x3 居中
   (--flare-filter-tabs-underline-width / -height / -radius:搜索页的类型用标签等宽的 2px 线)。 */
.flare-filter-tabs--quiet {
  padding-block-start: var(--flare-size-spacing-xs);
  padding-inline-end: var(--flare-size-spacing-2sm);
  border-block-end: 1px solid var(--flare-color-border-primary);
}
.flare-filter-tabs--quiet .flare-filter-tabs__list {
  gap: var(--flare-filter-tabs-gap, var(--flare-size-spacing-xl));
  padding: 0 0 0 var(--flare-filter-tabs-inset, 18px);
}
.flare-filter-tabs--quiet .flare-filter-tab {
  position: relative;
  gap: var(--flare-size-spacing-xs);
  min-height: var(--flare-size-layout-touch-target-min);
  padding: 0 1px;
  border: 0;
  border-radius: 0;
  background: transparent;
  font-size: var(--flare-size-font-size-lg);
}
.flare-filter-tabs--quiet .flare-filter-tab--active {
  color: var(--flare-color-primary-text);
  background: transparent;
}
.flare-filter-tab__line {
  position: absolute;
  left: 50%;
  inset-block-end: 0;
  width: var(--flare-filter-tabs-underline-width, 22px);
  height: var(--flare-filter-tabs-underline-height, 3px);
  border-radius: var(--flare-filter-tabs-underline-radius, 2px);
  background: var(--flare-color-primary);
  transform: translateX(-50%);
  pointer-events: none;
}
/* 计数在这里是补充说明,不是角标:红底白字会把「未读 3」变成三个警报中最响的一个。 */
.flare-filter-tabs--quiet .flare-filter-tab__badge {
  min-width: 0;
  height: auto;
  padding: 0;
  color: var(--flare-color-text-secondary);
  background: transparent;
  font-size: var(--flare-size-font-size-sm);
  font-weight: 500;
  font-variant-numeric: tabular-nums;
}
/* lg:宽屏列表顶上兼作页头的那条,整条 60 高。 */
.flare-filter-tabs--quiet.flare-filter-tabs--size-lg { min-height: var(--flare-size-layout-header-height); box-sizing: border-box; padding-block-start: 0; padding-inline-end: var(--flare-size-spacing-md); }
.flare-filter-tabs--quiet.flare-filter-tabs--size-lg .flare-filter-tabs__list { gap: var(--flare-filter-tabs-gap, 21px); }
.flare-filter-tabs--quiet.flare-filter-tabs--size-lg .flare-filter-tab { gap: 5px; min-height: calc(var(--flare-size-layout-header-height) - 1px); font-size: var(--flare-size-font-size-xl); }
.flare-filter-tabs--size-lg .flare-filter-tab__line { width: var(--flare-filter-tabs-underline-width, 24px); }
</style>
