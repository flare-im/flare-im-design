import { computed, nextTick, ref, type ComputedRef, type Ref } from "vue";
import { animateFlare, stopMotion } from "../../composables/motion";
import type { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

/** A sideways swipe at least this long pages the gallery. */
const SWIPE_PAGE_PX = 60;

/** One finger at normal scale pages a gallery sideways or pulls the preview down to dismiss. */
export function useImagePreviewPaging(
  props: { readonly galleryIndex?: number; readonly galleryCount?: number },
  context: {
    t: ReturnType<typeof useFlareI18nOptional>["t"];
    scale: Ref<number>;
    viewportRef?: Ref<HTMLElement | null>;
    isLongScrollable?: ComputedRef<boolean>;
    onPrevious: () => void;
    onNext: () => void;
    onClose: () => void;
  },
) {
  const { t, scale } = context;
  // A gallery pages with the side keys, the arrow keys and a sideways swipe; a single image shows none of it.
  const pages = computed(() => props.galleryIndex != null && (props.galleryCount ?? 0) > 1);
  const hasPrevious = computed(() => pages.value && props.galleryIndex! > 0);
  const hasNext = computed(() => pages.value && props.galleryIndex! < props.galleryCount! - 1);
  const positionText = computed(() => `${(props.galleryIndex ?? 0) + 1} / ${props.galleryCount ?? 0}`);
  const positionLabel = computed(() =>
    t('imagePreviewModal.position', { index: (props.galleryIndex ?? 0) + 1, count: props.galleryCount ?? 0 }),
  );
  let start: {
    x: number; y: number; offsetX: number; offsetY: number;
    id: number; time: number; el: HTMLElement; axis?: "x" | "y"; scrolled: boolean;
  } | null = null;
  const drag = ref(0);
  const slide = ref(0);
  const swipeStyle = computed(() => slide.value || drag.value
    ? { translate: `${slide.value}px ${drag.value}px` } : undefined);
  const backdrop = computed(() => {
    if (!drag.value || typeof window === "undefined") return undefined;
    const fade = Math.min(0.6, drag.value / window.innerHeight);
    return { background: `color-mix(in srgb, var(--flare-color-media-stage) ${100 * (1 - fade)}%, transparent)`, transition: "none" };
  });

  function cancelSwipe() {
    start = null;
    drag.value = 0;
    slide.value = 0;
  }

  function onPointerDown(e: PointerEvent, pointers: number) {
    if (e.button !== 0) return;
    const target = e.currentTarget as HTMLElement;
    const isLongTouch = Boolean(context.isLongScrollable?.value) && e.pointerType === "touch";
    if (e.isTrusted && !isLongTouch) target.setPointerCapture?.(e.pointerId);
    if (pointers !== 1 || scale.value !== 1) return cancelSwipe();
    const el = target.firstElementChild as HTMLElement;
    const [x, y] = getComputedStyle(el).translate.split(" ").map(parseFloat);
    stopMotion(el);
    slide.value = x || 0;
    drag.value = y || 0;
    const scrolled = (context.viewportRef?.value?.scrollTop ?? 0) > 0;
    start = { x: e.clientX, y: e.clientY, offsetX: slide.value, offsetY: drag.value, id: e.pointerId, time: e.timeStamp, el, scrolled };
  }

  function onPointerMove(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    if (scale.value !== 1) return cancelSwipe();
    const dx = e.clientX - start.x + start.offsetX;
    const dy = e.clientY - start.y + start.offsetY;
    if ((context.viewportRef?.value?.scrollTop ?? 0) > 0) start.scrolled = true;
    if (dx || dy) start.axis ??= Math.abs(dx) > Math.abs(dy) ? "x" : "y";
    if (start.axis === "x") {
      slide.value = (dx < 0 ? hasNext.value : hasPrevious.value) ? dx : 0;
    } else if (context.isLongScrollable?.value) {
      // On a scrollable tall phone image, scrolling mid/near-top or returning back to the top
      // must never accidentally dismiss the preview; only a fresh pull-down from rest at scrollTop=0 may dismiss.
      if (start.scrolled || dy < 0) {
        drag.value = 0;
      } else {
        drag.value = Math.max(0, dy);
      }
    } else {
      drag.value = Math.max(0, dy);
    }
  }

  function onPointerUp(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    const { el, x, y, scrolled } = start;
    const moved = drag.value > 0;
    const elapsed = e.timeStamp - start.time;
    const released = e.type === "pointerup";
    if (released) onPointerMove(e);
    const dx = slide.value;
    const dy = drag.value;
    const nowScrolled = scrolled || (context.viewportRef?.value?.scrollTop ?? 0) > 0;
    // A previous animation contributes to the painted offset, never to a fresh command.
    const travel = e.clientX - x;
    const down = e.clientY - y;
    const flungDown = elapsed > 0 && moved && down * 1000 / elapsed > 700;
    cancelSwipe();
    if (released && !nowScrolled && dy > 0 && (down > window.innerHeight * 0.12 || flungDown)) return context.onClose();
    if (released && travel * dx > 0 && Math.abs(travel) >= SWIPE_PAGE_PX) {
      const remaining = Math.max(0, (el.parentElement?.clientWidth ?? 0) - Math.abs(dx));
      const index = props.galleryIndex!;
      const step = dx < 0 ? 1 : -1;
      if (step > 0) context.onNext();
      else context.onPrevious();
      void nextTick(() => {
        if (remaining && el.isConnected && props.galleryIndex === index + step) {
          animateFlare(el, { translate: `${step * remaining}px 0px` }, "fast");
        }
      });
    } else if (dx || dy) {
      animateFlare(el, { translate: `${dx}px ${dy}px` }, "fast");
    }
  }

  return { pages, hasPrevious, hasNext, positionText, positionLabel, drag, swipeStyle, backdrop, onPointerDown, onPointerMove, onPointerUp, cancelSwipe };
}
