<script setup lang="ts">
// Reusable adaptive surface for short, focused tasks — Select, TimePicker, DatePicker, forms,
// confirms and prompts. `presentation="auto"` is a bottom sheet on the phone form factor and
// otherwise hands the same content to FlareModal (delegation, not a second dialog). A centered
// box on its own is FlareModal; a side panel is FlareDrawer — the former `dialog` / `drawer`
// values are gone, so there is one implementation of each.
// 滚动锁、焦点陷阱、Escape、平台返回键、传送目标都来自 `useFlareModalSurface` —— 那一份
// 实现为所有模态面共用。底部面板那一支在这里登记自己的面;交给 FlareModal 时由它登记,
// 这里不再重复登记(否则栈、锁计数与返回键认领都会翻倍)。
import { computed, getCurrentInstance, nextTick, onBeforeUnmount, ref, watch } from "vue";
import FlareIconButton from "./FlareIconButton.vue";
import { flareIcons } from "../../shared/icons";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareModal from "./FlareModal.vue";
import { useFlareVisibleViewport } from "../../shared/useVisibleViewport";
import { useOverlayMotion } from "./overlay-motion";
import { useFlareModalSurface } from "../../shared/useModalSurface";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import { provideFlareSheetHeader } from "../../shared/sheetHeader";
import { flareLayout } from "../../design-system/theme/layout-tokens";

/** How the surface appears: `auto` is a bottom sheet on phones and a FlareModal elsewhere; `sheet` always a sheet. */
export type FlareSheetPresentation = "auto" | "sheet";

const props = withDefaults(
  defineProps<{
    open: boolean;
    /** Prevent closing while an operation owns the draft. */
    dismissible?: boolean;
    /** Optional explicit dismissal control; useful for content/detail sheets. */
    showClose?: boolean;
    /** Optional header: centered on a sheet, leading when handed to FlareModal. */
    title?: string;
    /**
     * 只把 `title` 当可及名称用，不画那行可见标题。
     * 动作面板就是这种：底下每一条都是一句完整的动作，上面再写一遍面板叫什么
     * （「新建」）只是重复了刚才点的那颗按钮 —— 但读屏仍然需要这个名字。
     */
    titleHidden?: boolean;
    /** Cap the surface height (e.g. "72vh"). */
    maxHeight?: string;
    /**
     * 定高模式：面占满整个 `maxHeight`,内容撑满把手(和标题)下方的剩余高度并自己负责滚动 ——
     * 自带标题栏、需要定高的内容(位置选点、联系人选择)直接放进来,宿主不再写定高容器。
     * 这时内容若用 `useFlareSheetOwnHeader()` 声明了自带标题,面就只把 `title` 当可及名称。
     */
    fill?: boolean;
    /**
     * 交给 FlareModal 时这张面有多宽(转成 FlareModal 的 `width`)。
     *
     * 为什么要给个 prop:这个组件的根是 `<Teleport>`,Vue 无处安放透传属性,宿主写
     * 的 `class` 会连着一行告警被丢掉;而自定义属性顺 DOM 继承,面被传送到浮层容器
     * 之后也收不到宿主那边设的值。全局搜索的 720px 弹窗宽度就这么静默失效过。
     */
    dialogWidth?: string;
    /** Leave a small margin around the phone sheet so all four corners are visible. */
    inset?: boolean;
    /** Let stateless content switch surfaces on resize while open. */
    adaptWhileOpen?: boolean;
    presentation?: FlareSheetPresentation;
    /**
     * `message`: a message's long-press sheet (P5-2) — the messageSheet component tokens (corner 18, handle 34×4, at
     * most 520 wide and centred on a wide touch screen); the handle stays put while the content scrolls.
     */
    /** `menu`: an action menu's sheet — corner 22, handle 32×4, edge-to-edge rows; a shown title leads with its close key over a hairline. */
    variant?: "default" | "message" | "menu";
  }>(),
  { maxHeight: "72vh", dismissible: true, showClose: false, presentation: "auto", titleHidden: false, fill: false, variant: "default" },
);
const motion = useOverlayMotion(() => "sheet");
const emit = defineEmits<{ (e: "close"): void }>();
const { t } = useFlareI18nOptional();
const instance = getCurrentInstance();
const platform = useFlarePlatformSafe();
const sheetEl = ref<HTMLElement | null>(null);

function resolvePresentation(): "sheet" | "dialog" {
  if (props.presentation === "sheet") return "sheet";
  return platform.capabilities.value.bottomSheet ? "sheet" : "dialog";
}
// auto 在打开的那一刻判定一次,关掉之前不变:开着时跨过断点(或壳层切了形态)若换成另一支,
// 插槽会被重挂载 —— 输入框里的字、滚动位置、选择器的搜索词都会丢,出场动画也会重播。
// 同步 watch:在这一次渲染之前就换好,打开那一帧画的就是新判定的那一支。
const openingPresentation = ref(resolvePresentation());
const resolvedPresentation = computed(() => props.adaptWhileOpen ? resolvePresentation() : openingPresentation.value);
watch(
  () => props.open,
  (isOpen) => {
    if (isOpen) openingPresentation.value = resolvePresentation();
  },
  { flush: "sync" },
);

const sheetStyle = computed(() => {
  const maxHeight = visibleViewportStyle.value ? `min(${props.maxHeight}, var(--flare-visible-viewport-height))` : props.maxHeight;
  return props.fill ? { maxHeight, height: maxHeight } : { maxHeight };
});
// 内容声明了自带标题栏:定高模式下不再画第二个标题,title 只作可及名称。
const contentOwnsHeader = provideFlareSheetHeader();
const headingHidden = computed(() => props.titleHidden || (props.fill && contentOwnsHeader.value));

// 平台返回键只在宿主真的接了 close 时才接管:会话行各自挂着一张关着的面板,
// 没人听 close 的那些不该把返回键吞掉。交给 FlareModal 时也一样:只有宿主听了 close,
// 才把监听转给它 —— FlareModal 的认领条件看的正是自己有没有 onClose。
function hostListensClose(): boolean {
  return Boolean(instance?.vnode.props?.onClose);
}
function modalListeners(): Record<string, () => void> {
  return hostListensClose() ? { onClose: () => emit("close") } : {};
}

const { overlayContainer, stackIndex } = useFlareModalSurface({
  open: () => props.open && resolvedPresentation.value === "sheet",
  surface: sheetEl,
  dismissible: () => props.dismissible,
  nativeBack: hostListensClose,
  onRequestClose: () => emit("close"),
});
const { style: visibleViewportStyle } = useFlareVisibleViewport(() => props.open && resolvedPresentation.value === "sheet" && (overlayContainer.value === "body" || (typeof document !== "undefined" && overlayContainer.value === document.body)));
let drag: { pointerId: number; startY: number; offset: number; height: number } | undefined;
function startSwipe(event: PointerEvent) {
  const panel = sheetEl.value;
  if (drag || !panel || !props.dismissible || event.pointerType === "mouse") return;
  // Take over at the painted position even when a previous settle is still in flight.
  const transform = getComputedStyle(panel).transform;
  const offset = transform && transform !== "none" ? new DOMMatrixReadOnly(transform).m42 : 0;
  drag = { pointerId: event.pointerId, startY: event.clientY, offset, height: panel.offsetHeight };
  motion.stop();
  moveSwipe(event);
  (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);
  window.addEventListener("blur", cancelSwipe);
}
function moveSwipe(event: PointerEvent) {
  const panel = sheetEl.value;
  if (!drag || drag.pointerId !== event.pointerId || !panel) return;
  const dy = Math.max(0, drag.offset + event.clientY - drag.startY);
  const y = drag.height ? Math.min(dy, drag.height) : dy;
  panel.style.transform = `translateY(${y}px)`;
  if (drag.height && panel.parentElement) {
    const visible = 100 * (1 - y / drag.height);
    panel.parentElement.style.backgroundColor = `color-mix(in srgb, var(--flare-sheet-scrim) ${visible}%, transparent)`;
  }
}
function releaseSwipe() {
  drag = undefined;
  window.removeEventListener("blur", cancelSwipe);
}
function settleSwipe() {
  const panel = sheetEl.value;
  if (!props.open || drag || !panel?.parentElement) return;
  motion.reset(panel.parentElement);
  panel.style.transform = "";
  panel.parentElement.style.backgroundColor = "";
}
function cancelSwipe() {
  if (!drag) return;
  releaseSwipe();
  settleSwipe();
}
function endSwipe(event: PointerEvent) {
  if (!drag || drag.pointerId !== event.pointerId) return;
  if (event.type !== "pointerup") return cancelSwipe();
  moveSwipe(event);
  const distance = event.clientY - drag.startY;
  releaseSwipe();
  if (props.dismissible && distance >= flareLayout.touchTarget) {
    emit("close");
    // A guarded host may leave the sheet open.
    void nextTick(settleSwipe);
  } else settleSwipe();
}
watch(() => props.dismissible, value => { if (!value) cancelSwipe(); });
watch(() => props.open, value => { if (!value) releaseSwipe(); });
onBeforeUnmount(() => { if (drag) releaseSwipe(); });
</script>

<template>
  <FlareModal
    v-if="resolvedPresentation === 'dialog'"
    :open="open"
    :title="title"
    :title-hidden="headingHidden"
    :dismissible="dismissible"
    :max-height="maxHeight"
    :width="dialogWidth"
    :fill="fill"
    :scrollable="!fill"
    :show-close="showClose"
    v-bind="modalListeners()"
  >
    <div v-if="fill" class="flare-sheet__fill"><slot /></div>
    <slot v-else />
  </FlareModal>
  <Teleport v-else :to="overlayContainer">
    <transition appear :css="false" @enter="motion.enter" @leave="motion.leave">
      <div v-if="open" class="flare-overlay-scrim flare-sheet-scrim" :class="{ 'flare-sheet-scrim--message': variant === 'message' }" :style="[{ zIndex: `calc(var(--flare-z-index-modal) + ${stackIndex})` }, visibleViewportStyle]" @click="dismissible && emit('close')">
        <div
          ref="sheetEl"
          class="flare-sheet"
          :class="{ 'flare-sheet--fill': fill, 'flare-sheet--inset': inset, 'flare-sheet--message': variant === 'message', 'flare-sheet--menu': variant === 'menu' }"
          :style="sheetStyle"
          role="dialog"
          :aria-label="title"
          aria-modal="true"
          tabindex="-1"
          data-flare-presentation="sheet"
          @click.stop
        >
          <div class="flare-sheet__grab-area" aria-hidden="true"
            @pointerdown="startSwipe" @pointermove="moveSwipe" @pointerup="endSwipe"
            @pointercancel="endSwipe" @lostpointercapture="endSwipe">
            <div class="flare-sheet__grip" />
          </div>
          <div v-if="showClose" class="flare-sheet__header" data-flare-overlay-chrome>
            <div v-if="title && !headingHidden" class="flare-sheet__title">{{ title }}</div>
            <FlareIconButton class="flare-sheet__close" :icon="flareIcons.close" :ariaLabel="t('common.close')" size="sm" :disabled="!dismissible" @click="emit('close')" />
          </div>
          <div v-else-if="title && !headingHidden" class="flare-sheet__title">{{ title }}</div>
          <div v-if="fill" class="flare-sheet__fill"><slot /></div>
          <div v-else-if="variant === 'message'" class="flare-sheet__scroll"><slot /></div>
          <slot v-else />
        </div>
      </div>
    </transition>
  </Teleport>
</template>

<style scoped>
.flare-sheet-scrim {
  position: fixed;
  inset: 0;
  z-index: var(--flare-z-index-modal);
  display: flex;
  align-items: flex-end;
  justify-content: center;
  --flare-sheet-scrim: var(--flare-color-scrim);
  background: var(--flare-sheet-scrim);
}
/* A message's long-press sheet dims the timeline less (messageSheetScrim .32); every other sheet uses scrim (.40). */
.flare-sheet-scrim--message {
  --flare-sheet-scrim: var(--flare-color-message-sheet-scrim);
}
.flare-sheet {
  box-sizing: border-box;
  min-width: 0;
  width: 100%;
  max-width: var(--flare-size-layout-bubble-max-width);
  display: flex;
  flex-direction: column;
  padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-sm) calc(var(--flare-size-spacing-sm) + env(safe-area-inset-bottom, 0px));
  background: var(--flare-color-bg-primary);
  border-radius: var(--flare-size-radius-2xl) var(--flare-size-radius-2xl) 0 0;
  box-shadow: var(--flare-shadow-lg);
  outline: none;
  /* 这张面自己封了高度,那就得自己负责滚 —— 不然内容比上限高时,底下那几行谁也够不着
     (消息长按操作表就这么把「删除」挡在过 482px 的外面)。内部已经有滚动容器的宿主不受
     影响:它撑不出去,这一层永远不会出现第二根滚动条。 */
  overflow-y: auto;
  overscroll-behavior: contain;
}
.flare-sheet--inset {
  margin: 0 var(--flare-size-spacing-sm) var(--flare-size-spacing-sm);
  border-radius: var(--flare-size-radius-2xl);
}
/* 定高模式:内容自己滚,这一层不再滚;内容撑满剩下的高度。 */
.flare-sheet--fill { overflow: hidden; }
.flare-sheet__fill { display: flex; flex: 1 1 auto; flex-direction: column; min-height: 0; }
.flare-sheet__fill > :deep(*) { flex: 1 1 auto; min-height: 0; }
.flare-sheet__grab-area { flex: none; display: grid; place-items: center; min-height: var(--flare-size-spacing-lg); touch-action: none; }
.flare-sheet__grip { width: 36px; height: 4px; border-radius: 999px; background: var(--flare-color-border-primary); }
.flare-sheet__header { display: flex; align-items: center; padding-inline: var(--flare-size-spacing-sm); }
.flare-sheet__close { margin-inline-start: auto; }
.flare-sheet__header .flare-sheet__title { flex: 1; padding-inline-start: var(--flare-size-layout-control-height-sm); }
.flare-sheet__title { flex: none; padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-md) var(--flare-size-spacing-sm); font-size: var(--flare-size-font-size-md); font-weight: 500; color: var(--flare-color-text-tertiary); text-align: center; }

/* A message's long-press sheet: its own corner, handle and width, no shadow (the scrim lifts it); the handle stays put
   and the content scrolls. */
.flare-sheet--message {
  max-width: var(--flare-size-component-message-sheet-max-width);
  padding: 0 0 env(safe-area-inset-bottom, 0px);
  border-radius: var(--flare-size-component-message-sheet-radius) var(--flare-size-component-message-sheet-radius) 0 0;
  box-shadow: none;
  overflow: hidden;
}
/* The handle sits in a 90 × 24 grab target (prototype). */
.flare-sheet--message .flare-sheet__grab-area {
  align-self: center;
  width: 90px;
  min-height: var(--flare-size-spacing-2xl);
}
.flare-sheet--message .flare-sheet__grip {
  width: var(--flare-size-component-message-sheet-handle-width);
  height: var(--flare-size-component-message-sheet-handle-height);
  border-radius: var(--flare-size-radius-sm);
  background: var(--flare-color-text-disabled);
}
.flare-sheet__scroll { flex: 1 1 auto; min-height: 0; overflow-y: auto; overscroll-behavior: contain; }

/* An action menu's sheet: no shadow (the scrim lifts it), rows run edge to edge; its title (新建) is a page-size heading
   on the root header's inset (19) with an ink close key. */
.flare-sheet--menu {
  padding: var(--flare-size-spacing-2sm) 0 calc(var(--flare-size-spacing-lg) + env(safe-area-inset-bottom, 0px));
  border-radius: var(--flare-size-radius-sheet) var(--flare-size-radius-sheet) 0 0;
  box-shadow: none;
}
.flare-sheet--menu .flare-sheet__grab-area { min-height: 4px; }
.flare-sheet--menu .flare-sheet__grip { width: 32px; }
.flare-sheet--menu .flare-sheet__header {
  min-height: 56px;
  padding: 0 var(--flare-size-spacing-md) 0 19px;
  border-bottom: 1px solid var(--flare-color-border-primary);
}
.flare-sheet--menu .flare-sheet__close { color: var(--flare-color-text-primary); }
.flare-sheet--menu .flare-sheet__header .flare-sheet__title {
  padding: 0;
  font-size: var(--flare-text-screen-title-mobile-font-size);
  font-weight: 600;
  color: var(--flare-color-text-primary);
  text-align: start;
}
</style>
