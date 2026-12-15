import { computed, ref, watch, type ComputedRef, type Ref } from "vue";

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

  function startTransform(event: PointerEvent) {
    if (!canTransform.value || event.button !== 0) return;
    pointers.set(event.pointerId, event);
    if (event.isTrusted) viewportRef.value?.setPointerCapture?.(event.pointerId);
  }

  function moveTransform(event: PointerEvent) {
    const previous = pointers.get(event.pointerId);
    if (!previous) return;
    pointers.set(event.pointerId, event);
    if (pointers.size === 2) {
      const other = [...pointers.values()].find(point => point !== event)!;
      const distance = (point: PointerEvent) => Math.hypot(point.clientX - other.clientX, point.clientY - other.clientY);
      const before = distance(previous);
      if (before) scale.value = Math.max(1, clampScale(scale.value * distance(event) / before));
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
    const bounds = viewport.querySelector("img")?.getBoundingClientRect();
    const clamp = (value: number, size: number, available: number) => {
      const limit = Math.max(0, (size - available) / 2);
      return Math.min(limit, Math.max(-limit, value));
    };
    offset.value = {
      x: clamp(x, bounds?.width ?? 0, viewport.clientWidth),
      y: clamp(y, bounds?.height ?? 0, viewport.clientHeight),
    };
  }

  watch(scale, () => pan(offset.value.x, offset.value.y), { flush: "post" });

  function toggleZoom() {
    if (!canTransform.value) return;
    offset.value = { x: 0, y: 0 };
    scale.value = scale.value === 1 ? clampScale(2) : 1;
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
    scale.value = clampScale(scale.value * ZOOM_STEP);
  }

  function zoomOut() {
    scale.value = clampScale(scale.value / ZOOM_STEP);
  }

  function actualSize() {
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
    const delta = e.deltaY;
    if (delta > 0) {
      scale.value = clampScale(scale.value / ZOOM_STEP ** 0.35);
    } else if (delta < 0) {
      scale.value = clampScale(scale.value * ZOOM_STEP ** 0.35);
    }
  }

  return { toggleZoom, startTransform, moveTransform, endTransform, scale, rotateDeg, zoomPercentLabel, transformStyle, zoomIn, zoomOut, actualSize, resetView, rotateCw, onWheel };
}
