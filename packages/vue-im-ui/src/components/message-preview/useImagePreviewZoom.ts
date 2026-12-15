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

  function pan(x: number, y: number) {
    const viewport = viewportRef.value;
    if (!viewport) return;
    const image = viewport.querySelector("img");
    const turned = rotateDeg.value % 180 !== 0;
    const clamp = (value: number, size: number, available: number) => {
      const limit = Math.max(0, (size * scale.value - Math.min(available, size)) / 2);
      return Math.min(limit, Math.max(-limit, value));
    };
    offset.value = {
      x: clamp(x, (turned ? image?.offsetHeight : image?.offsetWidth) ?? 0, viewport.clientWidth),
      y: clamp(y, (turned ? image?.offsetWidth : image?.offsetHeight) ?? 0, viewport.clientHeight),
    };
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

  function actualSize() {
    if (transformEl.value) stopMotion(transformEl.value);
    pointers.clear();
    offset.value = { x: 0, y: 0 };
    scale.value = 1;
  }

  function resetView() {
    actualSize();
    rotateDeg.value = 0;
    viewportRef.value?.scrollTo({ left: 0, top: 0 });
  }

  function rotateCw() {
    actualSize();
    rotateDeg.value = (rotateDeg.value + 90) % 360;
  }

  function onWheel(e: WheelEvent) {
    if (!canTransform.value) return;
    takeZoom();
    const delta = e.deltaY;
    if (delta > 0) {
      scale.value = clampScale(scale.value / ZOOM_STEP ** 0.35);
    } else if (delta < 0) {
      scale.value = clampScale(scale.value * ZOOM_STEP ** 0.35);
    }
  }

  return { transformEl, toggleZoom, startTransform, moveTransform, endTransform, scale, rotateDeg, zoomPercentLabel, transformStyle, zoomIn, zoomOut, actualSize, resetView, rotateCw, onWheel };
}
