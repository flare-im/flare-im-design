<script setup lang="ts">
import { computed, nextTick, ref, useId } from "vue";
import {
  resolveNavigationPresentation,
  type FlareApplicationResponsiveMode,
  type FlareNavigationGroup,
  type FlareNavigationIdentity,
  type FlareNavigationItem,
  type FlareNavigationPresentation,
} from "../../shared/contracts/application";
import FlareGlyph from "../general/FlareGlyph.vue";
import NavigationRailHeader from "./NavigationRailHeader.vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { safeNavigationHref } from "../../shared/contracts/url-safety";
import { flareCountBadgeText } from "../../shared/contracts/count-badge";

const props = withDefaults(defineProps<{
  groups: readonly FlareNavigationGroup[];
  activeId: string;
  responsiveMode: FlareApplicationResponsiveMode;
  presentation?: FlareNavigationPresentation;
  label?: string;
  /** 谁在用这个 app。给了就画在侧栏最上面;手机底栏不画(那里没有这个位置)。 */
  identity?: FlareNavigationIdentity;
  /**
   * 身份下面那一组高频动作(新建 / 搜索)。它们不是目的地:没有选中态,
   * 但和导航项一样通过 `navigate` 把 id 交回宿主,宿主按 id 路由。
   */
  actions?: readonly FlareNavigationItem[];
  /** The action activated by the application shell's search shortcut. */
  searchAction?: string;
  /** The action drawn as the brand ＋ whose menu the shell's new shortcut opens. */
  newAction?: string;
}>(), { label: "" });

const emit = defineEmits<{ (event: "navigate", id: string, source?: MouseEvent): void }>();

/** 侧栏才有身份/动作这一段:手机底栏是一行图标,塞不下也不该塞。 */
const showLeading = computed(
  () => resolvedPresentation.value !== "bottom" && (!!props.identity || visibleActions.value.length > 0),
);
const visibleActions = computed(() => (props.actions ?? []).filter((a) => a.visible !== false));
const headerActions = computed(() => visibleActions.value.map((action) => ({ ...action, label: itemLabel(action) })));
const header = ref<InstanceType<typeof NavigationRailHeader> | null>(null);
/** Opens an action's menu as its button would (the shell's new shortcut); false when there is none to open. */
function openMenu(id: string): Promise<boolean> {
  return header.value?.openMenu(id) ?? Promise.resolve(false);
}
defineExpose({ openMenu });
function forwardNavigation(...args: [id: string, source?: MouseEvent]): void {
  emit("navigate", ...args);
}
const { t } = useFlareI18nOptional();
const badgeDescriptionId = useId();

/**
 * The kit's own default entries carry English labels in the data contract
 * (FLARE_DEFAULT_IM_NAVIGATION / FLARE_DEFAULT_CONTACT_NAVIGATION), so they are translated here,
 * at render time, the way ConversationHeader translates its default action labels: an item whose
 * label is still the default for its id reads from the strings table, and a host's own wording is
 * left alone. The three native kits build their defaults from the strings table instead, which
 * arrives at the same words.
 */
const DEFAULT_NAVIGATION_LABELS: Record<string, string> = {
  chats: "Chats",
  contacts: "Contacts",
  profile: "Profile",
  friends: "Friends",
  groups: "Groups",
  newFriends: "New Friends",
  favorites: "Favorites",
};

function itemLabel(item: FlareNavigationItem): string {
  return item.label === DEFAULT_NAVIGATION_LABELS[item.id] ? t(`navigation.${item.id}`) : item.label;
}
const visibleGroups = computed(() => props.groups.map((group) => ({
  ...group,
  items: group.items.filter((item) => item.visible !== false),
})).filter((group) => group.items.length));
const items = computed(() => visibleGroups.value.flatMap((group) => group.items));
const resolvedPresentation = computed(() => props.presentation ?? resolveNavigationPresentation(props.responsiveMode));
// Items are buttons, or links when the host gives an `href` (Vue only).
const buttons = ref<HTMLElement[]>([]);
const isDisabled = (element: HTMLElement | undefined) => !element || element.matches(":disabled");

function badgeText(item: FlareNavigationItem): string {
  if (!item.badge) return "";
  if (item.badge.kind === "dot") return "";
  if (item.badge.kind === "mention") return item.badge.label ?? "@";
  return flareCountBadgeText(item.badge.count, item.badge.more);
}

function badgeLabel(item: FlareNavigationItem): string | undefined {
  if (!item.badge) return undefined;
  return item.badge.label || (item.badge.kind === "dot" ? t("settingsRow.badge") : badgeText(item));
}

/**
 * A link item routes in place on a plain click; a modified click (new tab or window, download) or a
 * middle click is the browser's, and the host is not told.
 */
/** The link an item renders: none when it is disabled, and only an href the gate accepts. */
function itemHref(item: FlareNavigationItem): string | undefined {
  return item.disabled ? undefined : safeNavigationHref(item.href) ?? undefined;
}
function onItemClick(event: MouseEvent, item: FlareNavigationItem): void {
  if (itemHref(item)) {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
  }
  emit("navigate", item.id);
}

async function moveFocus(current: number, delta: number): Promise<void> {
  const candidates = items.value.map((item, index) => ({ item, index })).filter(({ item }) => !item.disabled);
  if (!candidates.length) return;
  const at = Math.max(0, candidates.findIndex(({ index }) => index === current));
  const next = candidates[(at + delta + candidates.length) % candidates.length].index;
  await nextTick();
  buttons.value[next]?.focus();
}

function onKeydown(event: KeyboardEvent, index: number): void {
  const vertical = resolvedPresentation.value !== "bottom";
  const previous = vertical ? event.key === "ArrowUp" : event.key === "ArrowLeft";
  const next = vertical ? event.key === "ArrowDown" : event.key === "ArrowRight";
  if (previous || next) {
    event.preventDefault();
    void moveFocus(index, previous ? -1 : 1);
  } else if (event.key === "Home" || event.key === "End") {
    event.preventDefault();
    const target = event.key === "Home" ? buttons.value.find((button) => !isDisabled(button)) : [...buttons.value].reverse().find((button) => !isDisabled(button));
    target?.focus();
  }
}
</script>

<template>
  <nav class="flare-adaptive-navigation" :data-presentation="resolvedPresentation" :aria-label="label || undefined">
    <!-- 身份 → 新建 / 搜索 → 导航。手机底栏是一行图标,没有这个纵向位置,所以只在侧栏画。 -->
    <NavigationRailHeader
      v-if="showLeading"
      ref="header"
      :identity="identity"
      :actions="headerActions"
      :search-action="searchAction"
      :new-action="newAction"
      @navigate="forwardNavigation"
    />
    <div
      v-for="(group, groupIndex) in visibleGroups"
      :key="group.id"
      class="flare-adaptive-navigation__group"
      :class="{ 'is-trailing': visibleGroups.length > 1 && groupIndex === visibleGroups.length - 1 }"
      role="group"
      :aria-label="group.label || undefined"
    >
      <span v-if="group.label && resolvedPresentation === 'expandedSidebar'" class="flare-adaptive-navigation__group-label">{{ group.label }}</span>
      <component
        :is="itemHref(item) ? 'a' : 'button'"
        v-for="item in group.items"
        :key="item.id"
        :ref="(element: unknown) => { if (element) buttons[items.indexOf(item)] = element as HTMLElement }"
        :type="itemHref(item) ? undefined : 'button'"
        :href="itemHref(item)"
        class="flare-adaptive-navigation__item"
        :class="{ 'is-active': item.id === activeId }"
        :disabled="itemHref(item) ? undefined : item.disabled"
        :aria-current="item.id === activeId ? 'page' : undefined"
        :aria-label="item.accessibilityLabel || itemLabel(item)"
        :aria-describedby="item.badge ? `${badgeDescriptionId}-${items.indexOf(item)}` : undefined"
        :title="resolvedPresentation === 'rail' ? itemLabel(item) : undefined"
        @click="onItemClick($event, item)"
        @keydown="onKeydown($event, items.indexOf(item))"
      >
        <span class="flare-adaptive-navigation__icon">
          <FlareGlyph :icon="item.icon || 'comment'" size="lg" />
          <span
            v-if="item.badge"
            class="flare-adaptive-navigation__badge"
            :data-kind="item.badge.kind"
            aria-hidden="true"
          >{{ badgeText(item) }}</span>
        </span>
        <span class="flare-adaptive-navigation__label">{{ itemLabel(item) }}</span>
        <span v-if="item.badge" :id="`${badgeDescriptionId}-${items.indexOf(item)}`" hidden>{{ badgeLabel(item) }}</span>
      </component>
    </div>
  </nav>
</template>

<style scoped>
.flare-adaptive-navigation {
  display: flex;
  gap: var(--flare-size-spacing-xs);
  height: 100%;
  box-sizing: border-box;
  color: var(--flare-color-text-secondary);
  background: var(--flare-color-bg-secondary);
}
.flare-adaptive-navigation:not([data-presentation="bottom"]) {
  flex-direction: column;
  width: var(--flare-size-layout-navigation-rail-width);
  padding: 14px var(--flare-size-spacing-xs) var(--flare-size-spacing-md);
  border-inline-end: 1px solid var(--flare-color-border-primary);
  /* 竖栏可以比它的内容矮(身份 + 动作 + 导航加起来不止一屏,外壳又是 overflow:hidden),
     那时底下的导航项会被直接裁掉 —— 看不见,也点不到。给它自己滚。 */
  overflow-y: auto;
  overscroll-behavior: contain;
  scrollbar-width: none;
}
.flare-adaptive-navigation:not([data-presentation="bottom"])::-webkit-scrollbar { width: 0; }
.flare-adaptive-navigation[data-presentation="rail"] { gap: var(--flare-size-spacing-2xs); background: var(--flare-color-bg-secondary); }
.flare-adaptive-navigation[data-presentation="sidebar"],
.flare-adaptive-navigation[data-presentation="expandedSidebar"] { width: var(--flare-size-layout-primary-pane-min-width); padding-inline: var(--flare-size-spacing-sm); }
.flare-adaptive-navigation[data-presentation="expandedSidebar"] { width: var(--flare-size-layout-primary-pane-default-width); }
.flare-adaptive-navigation[data-presentation="bottom"] {
  flex-direction: row;
  width: 100%;
  height: auto;
  padding: var(--flare-size-spacing-2xs) max(var(--flare-size-spacing-sm), env(safe-area-inset-right)) env(safe-area-inset-bottom) max(var(--flare-size-spacing-sm), env(safe-area-inset-left));
  overflow-x: auto;
  border-top: 1px solid var(--flare-color-border-primary);
  background: var(--flare-color-bg-primary);
}
.flare-adaptive-navigation__group { display: flex; flex-direction: column; gap: var(--flare-size-spacing-xs); width: 100%; min-width: 0; }
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__group { display: contents; }
.flare-adaptive-navigation[data-presentation="rail"] .flare-adaptive-navigation__group.is-trailing { margin-block-start: auto; }
.flare-adaptive-navigation__group-label { padding: var(--flare-size-spacing-md) var(--flare-size-spacing-sm) var(--flare-size-spacing-xs); color: var(--flare-color-text-tertiary); font-size: var(--flare-size-font-size-xs); font-weight: 600; }
.flare-adaptive-navigation__item {
  position: relative;
  display: flex;
  flex: none;
  align-items: center;
  justify-content: flex-start;
  gap: var(--flare-size-spacing-sm);
  min-width: var(--flare-size-layout-touch-target);
  min-height: var(--flare-size-layout-touch-target);
  padding: var(--flare-size-spacing-sm);
  border: 0;
  border-radius: var(--flare-size-radius-md);
  color: inherit;
  background: transparent;
  cursor: pointer;
  font: inherit;
  text-align: start;
  transition: color var(--flare-transition-fast), background-color var(--flare-transition-fast);
  /* A link item looks like a button item. */
  text-decoration: none;
}
.flare-adaptive-navigation[data-presentation="rail"] .flare-adaptive-navigation__item {
  align-self: center;
  flex-direction: column;
  justify-content: center;
  gap: 3px;
  width: calc(var(--flare-size-layout-navigation-rail-width) - var(--flare-size-spacing-sm));
  height: 60px;
  padding: 0;
  border-radius: var(--flare-size-radius-lg);
}
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__item {
  flex: 1 1 var(--flare-size-layout-touch-target);
  min-width: var(--flare-size-layout-touch-target);
  flex-direction: column;
  gap: 2px;
  min-height: 51px;
  padding-block: var(--flare-size-spacing-xs);
  padding-inline: 2px;
}
.flare-adaptive-navigation__item:hover:not(:disabled) { background: var(--flare-color-bg-hover); }
/* 活跃态只由图标和文字的颜色表达。底部栏原来还在活跃项外面画一块 bg-selected 胶囊 ——
   一行四项里只有一项带底色,那块色块比它要标示的图标还显眼,而且 iOS 一直是只用颜色。
   侧边 rail / sidebar 保留底色:那里是列表式的选中行,与 FlareSettingsList 同一套语法。 */
.flare-adaptive-navigation__item.is-active { color: var(--flare-color-primary-text); background: var(--flare-color-bg-selected); }
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__item.is-active { background: transparent; }
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__item:hover:not(:disabled) { background: transparent; }
/* The chosen root's glyph is drawn heavier with a faint fill of its own colour, on the rail and the bottom bar alike. */
.flare-adaptive-navigation__item.is-active .flare-adaptive-navigation__icon :deep(svg) { stroke-width: 2.15; fill: color-mix(in srgb, currentColor 9%, transparent); }
.flare-adaptive-navigation__item:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-adaptive-navigation__item:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
.flare-adaptive-navigation__icon { position: relative; display: inline-flex; align-items: center; justify-content: center; width: var(--flare-size-icon-size-lg); height: var(--flare-size-icon-size-lg); }
/* The count rides the glyph's corner, cut out of the bar by a ring in the bar's own ground. */
.flare-adaptive-navigation__badge { --flare-navigation-badge-ring: var(--flare-color-bg-secondary); position: absolute; inset-block-start: -8px; inset-inline-end: -13px; min-width: 20px; height: 20px; padding: 0 var(--flare-size-spacing-xs); box-sizing: border-box; border: 2px solid var(--flare-navigation-badge-ring); border-radius: var(--flare-size-radius-full); color: var(--flare-color-message-outgoing-foreground); background: var(--flare-color-error); font-size: var(--flare-size-font-size-xs); font-weight: 600; line-height: 16px; text-align: center; font-variant-numeric: tabular-nums; }
.flare-adaptive-navigation__item.is-active .flare-adaptive-navigation__badge { --flare-navigation-badge-ring: var(--flare-color-bg-selected); }
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__badge { --flare-navigation-badge-ring: var(--flare-color-bg-primary); }
.flare-adaptive-navigation__badge[data-kind="dot"] { inset-block-start: -2px; inset-inline-end: calc(-1 * var(--flare-size-spacing-xs)); min-width: var(--flare-size-spacing-sm); width: var(--flare-size-spacing-sm); height: var(--flare-size-spacing-sm); padding: 0; }
.flare-adaptive-navigation__badge[data-kind="mention"] { background: var(--flare-color-important); }
.flare-adaptive-navigation__label { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: var(--flare-size-font-size-sm); font-weight: 500; }
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__label { font-size: var(--flare-size-font-size-xs); line-height: 1.25; }
/* The glyph sits in a 29-high slot, so an item is 52.8 and the bar with its 6 top padding is 60. */
.flare-adaptive-navigation[data-presentation="bottom"] .flare-adaptive-navigation__icon { margin-block: 2.5px; }
.flare-adaptive-navigation[data-presentation="rail"] .flare-adaptive-navigation__label {
  display: block;
  max-width: 100%;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  line-height: 1.2;
}
.flare-adaptive-navigation[data-presentation="rail"] .flare-adaptive-navigation__item.is-active .flare-adaptive-navigation__label {
  color: var(--flare-color-primary-text);
  font-weight: 600;
}
@media (prefers-reduced-motion: reduce) {
  .flare-adaptive-navigation__item { transition: none; }
}
</style>
