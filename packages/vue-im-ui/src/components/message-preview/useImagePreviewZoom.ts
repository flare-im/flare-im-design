import { computed, onBeforeUnmount, ref, watch, type ComputedRef, type Ref } from "vue";
import { animateFlare, stopMotion } from "../../composables/motion";

const ZOOM_STEP = 1.15;

/** The viewer's transform: zoom within the host's range, quarter-turn rotation and the wheel. */
export function useImagePreviewZoom(
  props: { readonly zoomMin: number; readonly zoomMax: number },
  viewportRef: Ref<HTMLElement | null>,
  canTransform: ComputedRef<boolean>,
) {
  const scale = ref(1);
  const rotateDeg = ref(0);

  const offset = ref({ x: 0, y: 0 });
  const pointers = new Map<number, PointerEvent>();
  const transformEl = ref<HTMLElement | null>(null);
  watch(transformEl, (_, previous) => { if (previous) stopMotion(previous); }, { flush: "sync" });
  onBeforeUnmount(() => { if (transformEl.value) stopMotion(transformEl.value); });

  function takeZoom(press = false) {
    const el = transformEl.value;
    if (!el) return;
    // Resume direct manipulation from the painted matrix, even while zoom is returning to fit.
    const style = getComputedStyle(el);
    if (style.transform.startsWith("matrix(") && typeof DOMMatrixReadOnly !== "undefined") {
      const matrix = new DOMMatrixReadOnly(style.transform);
      const shown = Math.hypot(matrix.a, matrix.b);
      if (shown > 1) {
        const [x, y] = style.translate.split(" ").map(parseFloat);
        scale.value = clampScale(shown);
        pan(x || 0, y || 0);
      }
    }
    // Paging takes over a returning swipe at scale 1 and reads its offset before stopping it.
    if (!press || scale.value !== 1) stopMotion(el);
  }

  function startTransform(event: PointerEvent) {
    if (event.button !== 0) return pointers.size;
    if (!pointers.size) takeZoom(true);
    pointers.set(event.pointerId, event);
    return pointers.size;
  }

  function moveTransform(event: PointerEvent) {
    const previous = pointers.get(event.pointerId);
    if (!previous || !canTransform.value) return;
    pointers.set(event.pointerId, event);
    if (pointers.size === 2) {
      const other = [...pointers.values()].find(point => point !== event)!;
      const distance = (point: PointerEvent) => Math.hypot(point.clientX - other.clientX, point.clientY - other.clientY);
      const before = distance(previous);
      if (before) {
        // The stationary finger is the fixed point of this incremental two-finger transform.
        zoomAt(Math.max(1, clampScale(scale.value * distance(event) / before)), other);
      }
    } else if (scale.value > 1) {
      pan(offset.value.x + event.clientX - previous.clientX, offset.value.y + event.clientY - previous.clientY);
    }
  }

  function endTransform(event: PointerEvent) {
    pointers.delete(event.pointerId);
  }

  function imageBox(): { width: number; height: number; viewportWidth: number; viewportHeight: number; image: HTMLImageElement | null } {
    const viewport = viewportRef.value;
    const image = viewport?.querySelector<HTMLImageElement>(".image-preview-modal__img") ?? viewport?.querySelector("img") ?? null;
    const turned = rotateDeg.value % 180 !== 0;
    const rawW = image?.offsetWidth || image?.clientWidth || 0;
    const rawH = image?.offsetHeight || image?.clientHeight || 0;
    return {
      width: turned ? rawH : rawW,
      height: turned ? rawW : rawH,
      viewportWidth: viewport?.clientWidth ?? 0,
      viewportHeight: viewport?.clientHeight ?? 0,
      image,
    };
  }

  function verticalOverflow(nextScale = scale.value): number {
    const { height, viewportHeight } = imageBox();
    if (!height || !viewportHeight) return 0;
    return Math.max(0, (height * nextScale - viewportHeight) / 2);
  }

  function pan(x: number, y: number) {
    const { width, height, viewportWidth, viewportHeight } = imageBox();
    if (!viewportRef.value) return;
    const clamp = (value: number, size: number, available: number) => {
      const base = available > 0 ? available : size;
      const limit = Math.max(0, (size * scale.value - base) / 2);
      return Math.min(limit, Math.max(-limit, value));
    };
    offset.value = {
      x: clamp(x, width, viewportWidth),
      y: clamp(y, height, viewportHeight),
    };
  }

  function panBy(dx: number, dy: number) {
    takeZoom();
    pan(offset.value.x + dx, offset.value.y + dy);
  }

  watch(scale, () => pan(offset.value.x, offset.value.y), { flush: "post" });

  function zoomAt(next: number, point: MouseEvent) {
    const rect = viewportRef.value?.getBoundingClientRect();
    if (!rect) return;
    const ratio = next / scale.value;
    const x = point.clientX - rect.left - rect.width / 2;
    const y = point.clientY - rect.top - rect.height / 2;
    scale.value = next;
    pan(x - (x - offset.value.x) * ratio, y - (y - offset.value.y) * ratio);
  }

  function toggleZoom(event: MouseEvent) {
    if (!canTransform.value || pointers.size || !transformEl.value) return;
    const from = transformStyle.value;
    zoomAt(scale.value === 1 ? clampScale(2) : 1, event);
    animateFlare(transformEl.value, from, "normal");
  }

  function toggleZoomFromCenter() {
    if (!canTransform.value) return;
    takeZoom();
    if (scale.value > 1) {
      resetView();
    } else {
      offset.value = { x: 0, y: 0 };
      scale.value = clampScale(2);
    }
  }

  const zoomPercentLabel = computed(() => `${Math.round(scale.value * 100)}%`);

  const transformStyle = computed(() => ({
    translate: offset.value.x || offset.value.y ? `${offset.value.x}px ${offset.value.y}px` : undefined,
    transform: `rotate(${rotateDeg.value}deg) scale(${scale.value})`,
    transformOrigin: 'center center',
  }));

  function clampScale(v: number): number {
    const lo = props.zoomMin;
    const hi = props.zoomMax;
    return Math.min(hi, Math.max(lo, v));
  }

  function zoomIn() {
    takeZoom();
    scale.value = clampScale(scale.value * ZOOM_STEP);
  }

  function zoomOut() {
    takeZoom();
    scale.value = clampScale(scale.value / ZOOM_STEP);
  }

  function fitToViewport() {
    if (transformEl.value) stopMotion(transformEl.value);
    pointers.clear();
    offset.value = { x: 0, y: 0 };
    scale.value = 1;
  }

  function actualSize() {
    if (transformEl.value) stopMotion(transformEl.value);
    pointers.clear();
    const { image, width, height } = imageBox();
    const turned = rotateDeg.value % 180 !== 0;
    const naturalW = turned ? (image?.naturalHeight ?? 0) : (image?.naturalWidth ?? 0);
    const naturalH = turned ? (image?.naturalWidth ?? 0) : (image?.naturalHeight ?? 0);
    const ratioW = naturalW > 0 && width > 0 ? naturalW / width : 1;
    const ratioH = naturalH > 0 && height > 0 ? naturalH / height : 1;
    const target = clampScale(Math.max(1, ratioW, ratioH));
    scale.value = target;
    // Tall images start from their top edge at 1:1 so headers are immediately readable.
    const topY = verticalOverflow(target);
    offset.value = { x: 0, y: topY };
  }

  function resetView() {
    fitToViewport();
    rotateDeg.value = 0;
    viewportRef.value?.scrollTo({ left: 0, top: 0 });
  }

  function rotateCw() {
    fitToViewport();
    rotateDeg.value = (rotateDeg.value + 90) % 360;
  }

  function onWheel(e: WheelEvent) {
    if (!canTransform.value) return;
    takeZoom();
    // When zoomed into a tall image, plain wheel scrolls vertically through it; Ctrl/Meta+wheel always zooms.
    if (!e.ctrlKey && !e.metaKey && scale.value > 1 && verticalOverflow() > 0) {
      pan(offset.value.x - e.deltaX, offset.value.y - e.deltaY);
      return;
    }
    const delta = e.deltaY;
    if (delta > 0) {
      scale.value = clampScale(scale.value / ZOOM_STEP ** 0.35);
    } else if (delta < 0) {
      scale.value = clampScale(scale.value * ZOOM_STEP ** 0.35);
    }
  }

  return { transformEl, toggleZoom, toggleZoomFromCenter, startTransform, moveTransform, endTransform, scale, rotateDeg, zoomPercentLabel, transformStyle, zoomIn, zoomOut, actualSize, resetView, rotateCw, onWheel, panBy };
}
