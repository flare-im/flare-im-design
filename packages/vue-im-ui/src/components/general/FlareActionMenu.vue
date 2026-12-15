<script setup lang="ts">
/**
 * A small menu of actions — the "new", "more" and context menus of an IM app. On
 * pointer devices it is anchored to its trigger (or to a point, for a context menu);
 * on phones it defaults to a bottom sheet. The quick launcher anchors on both and supports
 * selecting by sliding from the trigger. One item model and one grouping
 * rule on four platforms (spec ActionMenu), drawing the shared `FlareActionItem`.
 * Selecting an action closes the menu, returns focus to the trigger, then reports its id.
 *
 * The trigger is the default slot's first element: it gets the click that toggles the
 * menu and `aria-haspopup` / `aria-expanded` / `aria-controls`.
 */
import { Comment, Fragment, cloneVNode, computed, nextTick, onScopeDispose, ref, useId, useSlots, watch, type Component, type VNode } from "vue";
import { NPopover } from "naive-ui";
import FlareBottomSheet from "./FlareBottomSheet.vue";
import FlareActionMenuList from "./FlareActionMenuList.vue";
import FlareActionMenuAnchor from "./FlareActionMenuAnchor.vue";
import { useOverlayMotion } from "./overlay-motion";
import { useActionMenuSlide } from "./action-menu-slide";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import type { FlareActionItem, FlareActionMenuPresentation } from "../../shared/contracts/action-menu";

defineOptions({ inheritAttrs: false });

const props = withDefaults(
  defineProps<{
    /** Actions in display order; an icon is a kit glyph name or a glyph component. */
    items: FlareActionItem<string | Component>[];
    /** The menu's accessible name; also the sheet title on phones. */
    label: string;
    /** Controlled open state; leave it unset and the trigger opens and closes the menu. */
    open?: boolean;
    /** Anchor at a viewport point instead of the trigger (a context menu). */
    x?: number;
    y?: number;
    placement?: "bottom-start" | "bottom-end" | "top-start" | "top-end" | "right-start" | "left-start" | "left";
    /** Anchored action strips may lay out horizontally; sheets stay vertical. */
    orientation?: 'vertical' | 'horizontal';
    presentation?: FlareActionMenuPresentation;
    /** Use the kit modal on desktop without runtime style injection, and a sheet on compact screens. */
    overlay?: boolean;
    /** `click`: the trigger toggles the menu. `manual`: the slot is only the anchor and `open` decides. */
    trigger?: "click" | "manual";
    /** A fixed width for the anchored menu as a CSS length (a message's menu: messageContextMenuWidth). */
    width?: string;
    /** A press-and-slide launcher below the trigger or beside a rail (right-start). */
    quick?: boolean;
    /** The phone sheet draws `label` as its heading with a close key. */
    titled?: boolean;
    /** Titled sheets normally link to pages. Direct actions omit the trailing chevrons. */
    navigates?: boolean;
  }>(),
  { open: undefined, x: undefined, y: undefined, placement: "bottom-end", presentation: "auto", trigger: "click", orientation: 'vertical', navigates: undefined },
);
const emit = defineEmits<{
  (e: "select", id: string): void;
  (e: "update:open", open: boolean): void;
}>();

const slots = useSlots();
const platform = useFlarePlatformSafe();
const menuId = `flare-action-menu-${useId()}`;
/** Opened at a point (a right click): the denser context menu. */
const context = computed(() => props.x !== undefined && props.y !== undefined);
// Beside a point (a message's menu) the menu stands off it by 8, 4 below. Beside its trigger (the rail's ＋) it opens
// 8 past the rail's edge — 12 beyond the 48 key, less the popover's own 6 — and 5 below the key's top.
const listStyle = computed(() => ({
  transformOrigin: "inherit",
  ...(props.width ? { width: props.width, minWidth: 0 } : {}),
  ...(props.placement === "right-start"
    ? context.value ? { marginInlineStart: "8px", marginTop: "4px" } : { marginInlineStart: "14px", marginTop: "5px" }
    : {}),
}));
const innerOpen = ref(false);
const hasVisibleItems = computed(() => props.items.some((item) => item.visible !== false));
const isOpen = computed(() => (props.open ?? innerOpen.value) && hasVisibleItems.value);
const side = computed(() => props.placement === "right-start");
const { press, onClickCapture, sliding, highlighted } = useActionMenuSlide({
  id: menuId,
  open: isOpen,
  available: () => hasVisibleItems.value,
  show: onTriggerClick,
  dismiss: () => close(true),
  select: onSelect,
});
watch(hasVisibleItems, (available) => {
  if (props.quick && !available && (props.open ?? innerOpen.value)) setOpen(false);
});
const resolvedPresentation = computed<"anchored" | "sheet">(() => {
  if (props.presentation !== "auto") return props.presentation;
  return platform.capabilities.value.bottomSheet ? "sheet" : "anchored";
});
// NPopover positions the board. Keep that anchor only for the inert leave frame.
const motion = useOverlayMotion(() => "menu");
const anchorVisible = ref(false);

let returnFocusTo: HTMLElement | null = null;
let disposed = false;
onScopeDispose(() => { disposed = true; });

function triggerElement(): HTMLElement | null {
  if (typeof document === "undefined") return null;
  return document.querySelector<HTMLElement>(`[data-action-menu-trigger="${menuId}"]`);
}

function setOpen(next: boolean): void {
  if (props.open === undefined) innerOpen.value = next;
  emit("update:open", next);
}

// Immediate: a menu mounted already open (a message menu mounts on first use) still records
// where focus returns.
watch(isOpen, (open) => {
  if (!open) {
    returnFocusTo = null;
    return;
  }
  if (!returnFocusTo && typeof document !== "undefined") {
    const active = document.activeElement;
    returnFocusTo = active instanceof HTMLElement && active !== document.body ? active : triggerElement();
  }
}, { immediate: true });

function onTriggerClick(): void {
  if (!hasVisibleItems.value) return;
  if (isOpen.value) {
    close(true);
    return;
  }
  returnFocusTo = triggerElement();
  setOpen(true);
}

function close(restoreFocus: boolean): void {
  if (!isOpen.value) return;
  const target = returnFocusTo;
  setOpen(false);
  if (restoreFocus && target?.isConnected) target.focus({ preventScroll: true });
  // Controlled hosts can replace the trigger during this render. Resolve the current
  // node after the update, without taking focus from a newly opened editor/dialog.
  if (restoreFocus) void nextTick(() => {
    if (disposed || isOpen.value) return;
    const active = document.activeElement;
    const closingMenu = document.getElementById(menuId);
    if (active === document.body || active === target || closingMenu?.contains(active)) {
      (triggerElement() ?? (target?.isConnected ? target : null))?.focus({ preventScroll: true });
    }
  });
}

function onSelect(id: string): void {
  if (!isOpen.value || !props.items.some(item => item.id === id && item.visible !== false && item.enabled !== false)) return;
  close(true);
  emit("select", id);
}

function onTriggerKey(event: KeyboardEvent) {
  if (event.isComposing || !["ArrowDown", "ArrowUp"].includes(event.key)) return;
  event.preventDefault();
  if (!isOpen.value) onTriggerClick();
  void nextTick(() => {
    const rows = document.getElementById(menuId)?.querySelectorAll<HTMLElement>("[data-action-menu-item]");
    if (rows?.length) rows[event.key === "ArrowUp" ? rows.length - 1 : 0].focus();
  });
}

function onClickOutside(event: MouseEvent): void {
  // A click on the trigger toggles the menu itself; treating it as "outside" would reopen it.
  const target = event.target;
  if (target instanceof Element && target.closest(`[data-action-menu-trigger="${menuId}"]`)) return;
  close(false);
}

/**
 * The trigger: the default slot's first element, marked and (for `click`) wired. It is
 * rendered as that element itself, never wrapped, so the anchored menu measures the real
 * trigger box.
 */
function triggerVNode(): VNode | null {
  const node = (slots.default?.() ?? []).find((child) => child.type !== Comment && child.type !== Fragment && typeof child.type !== "symbol");
  if (!node) return null;
  return props.trigger === "click"
    ? cloneVNode(node, {
        "data-action-menu-trigger": menuId,
        "aria-haspopup": "menu",
        "aria-expanded": isOpen.value,
        "aria-controls": isOpen.value ? menuId : undefined,
        onClick: onTriggerClick,
        ...(props.quick ? {
          "data-quick-trigger": "",
          style: { touchAction: "none", userSelect: "none", WebkitTouchCallout: "none" },
          onPointerdown: (event: PointerEvent) => press(event, side.value),
          onContextmenu: (event: Event) => event.preventDefault(),
          onKeydown: onTriggerKey,
          onClickCapture,
        } : {}),
      })
    : cloneVNode(node, { "data-action-menu-trigger": menuId });
}
</script>

<template>
  <template v-if="quick">
    <component :is="triggerVNode()" v-if="$slots.default" />
    <FlareActionMenuAnchor
      v-if="isOpen"
      :anchor="triggerElement"
      :label="label"
      :side="side"
      :sliding="sliding"
      @dismiss="close(true)"
      @detach="close(false)"
    >
      <FlareActionMenuList
        :menu-id="menuId"
        :items="items"
        :label="label"
        presentation="anchored"
        :quick="side ? 'side' : 'below'"
        :sliding="sliding"
        :highlighted="highlighted"
        @select="onSelect"
        @escape="close(true)"
        @tab="close(false)"
      />
    </FlareActionMenuAnchor>
  </template>
  <NPopover
    v-else-if="resolvedPresentation === 'anchored' && !overlay"
    :show="isOpen || (hasVisibleItems && anchorVisible)"
    trigger="manual"
    raw
    :show-arrow="false"
    :placement="placement"
    :x="x"
    :y="y"
    :animated="false"
    class="flare-action-menu-popover"
    :style="{ boxShadow: 'none', pointerEvents: isOpen ? undefined : 'none' }"
    @clickoutside="onClickOutside"
  >
    <template v-if="$slots.default" #trigger>
      <component :is="triggerVNode()" />
    </template>
    <transition appear :css="false" @enter="motion.enter" @leave="motion.leave"
      @after-enter="anchorVisible = true" @after-leave="anchorVisible = false">
      <FlareActionMenuList
        v-if="isOpen"
        :menu-id="menuId"
        :items="items"
        :label="label"
        presentation="anchored"
        :orientation="orientation"
        :context="context"
        :style="listStyle"
        @select="onSelect"
        @escape="close(true)"
        @tab="close(false)"
      />
    </transition>
  </NPopover>
  <template v-else>
    <component :is="triggerVNode()" v-if="$slots.default" />
    <!-- `label` 总是这张面板的可及名称;只有 `titled` 才画成标题(带关闭键),别的菜单每一条都是一句完整的动作。 -->
    <FlareBottomSheet :open="isOpen" :presentation="overlay ? 'auto' : 'sheet'" variant="menu" :title="label" :title-hidden="!titled" :show-close="titled" @close="close(true)">
      <FlareActionMenuList
        v-if="isOpen"
        :menu-id="menuId"
        :items="items"
        :label="label"
        presentation="sheet"
        :navigates="navigates ?? titled"
        @select="onSelect"
        @escape="close(true)"
        @tab="close(false)"
      />
    </FlareBottomSheet>
  </template>
</template>
