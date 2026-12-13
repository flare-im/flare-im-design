import { computed, ref, type Ref } from "vue";
import type { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

/** A sideways swipe at least this long pages the gallery. */
const SWIPE_PAGE_PX = 60;

/** Gallery paging: the position line and a sideways swipe while the image is not zoomed in. */
export function useImagePreviewPaging(
  props: { readonly galleryIndex?: number; readonly galleryCount?: number },
  context: {
    t: ReturnType<typeof useFlareI18nOptional>["t"];
    scale: Ref<number>;
    onPrevious: () => void;
    onNext: () => void;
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
  const swipeStart = ref<{ x: number; y: number } | null>(null);

  function onPointerDown(e: PointerEvent) {
    swipeStart.value = pages.value && scale.value <= 1 ? { x: e.clientX, y: e.clientY } : null;
  }

  function onPointerUp(e: PointerEvent) {
    const start = swipeStart.value;
    swipeStart.value = null;
    if (!start || !pages.value || scale.value > 1) return;
    const dx = e.clientX - start.x;
    const dy = e.clientY - start.y;
    if (Math.abs(dx) < SWIPE_PAGE_PX || Math.abs(dx) <= Math.abs(dy)) return;
    if (dx < 0 && hasNext.value) context.onNext();
    else if (dx > 0 && hasPrevious.value) context.onPrevious();
  }

  return { pages, hasPrevious, hasNext, positionText, positionLabel, swipeStart, onPointerDown, onPointerUp };
}
