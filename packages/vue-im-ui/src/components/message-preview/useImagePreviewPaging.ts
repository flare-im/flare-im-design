import { computed, ref, type Ref } from "vue";
import type { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

/** A sideways swipe at least this long pages the gallery. */
const SWIPE_PAGE_PX = 60;

/** One finger at normal scale pages a gallery sideways or pulls the preview down to dismiss. */
export function useImagePreviewPaging(
  props: { readonly galleryIndex?: number; readonly galleryCount?: number },
  context: {
    t: ReturnType<typeof useFlareI18nOptional>["t"];
    scale: Ref<number>;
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
  let start: { x: number; y: number; id: number; time: number } | null = null;
  const drag = ref(0);
  const backdrop = computed(() => {
    if (!drag.value || typeof window === "undefined") return undefined;
    const fade = Math.min(0.6, drag.value / window.innerHeight);
    return { background: `color-mix(in srgb, var(--flare-color-media-stage) ${100 * (1 - fade)}%, transparent)` };
  });

  function cancelSwipe() {
    start = null;
    drag.value = 0;
  }

  function onPointerDown(e: PointerEvent) {
    if (start || e.button !== 0 || scale.value > 1) return cancelSwipe();
    start = { x: e.clientX, y: e.clientY, id: e.pointerId, time: e.timeStamp };
    const target = e.currentTarget as HTMLElement;
    if (target.hasPointerCapture?.(e.pointerId) === false && e.isTrusted) target.setPointerCapture?.(e.pointerId);
  }

  function onPointerMove(e: PointerEvent) {
    if (!start || e.pointerId !== start.id) return;
    if (scale.value > 1) return cancelSwipe();
    drag.value = Math.max(0, e.clientY - start.y);
  }

  function onPointerUp(e: PointerEvent) {
    if (!start || e.pointerId !== start.id || scale.value > 1) return cancelSwipe();
    const dx = e.clientX - start.x;
    const dy = e.clientY - start.y;
    const elapsed = e.timeStamp - start.time;
    const flungDown = elapsed > 0 && drag.value > 0 && dy * 1000 / elapsed > 700;
    cancelSwipe();
    if (dy > window.innerHeight * 0.12 || (flungDown && dy > Math.abs(dx))) return context.onClose();
    if (!pages.value) return;
    if (Math.abs(dx) < SWIPE_PAGE_PX || Math.abs(dx) <= Math.abs(dy)) return;
    if (dx < 0 && hasNext.value) context.onNext();
    else if (dx > 0 && hasPrevious.value) context.onPrevious();
  }

  return { pages, hasPrevious, hasNext, positionText, positionLabel, drag, backdrop, onPointerDown, onPointerMove, onPointerUp, cancelSwipe };
}
