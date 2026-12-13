import { computed, ref, type ComputedRef, type Ref } from "vue";

const ZOOM_STEP = 1.15;

/** The viewer's transform: zoom within the host's range, quarter-turn rotation and the wheel. */
export function useImagePreviewZoom(
  props: { readonly zoomMin: number; readonly zoomMax: number },
  viewportRef: Ref<HTMLElement | null>,
  canTransform: ComputedRef<boolean>,
) {
  const scale = ref(1);
  const rotateDeg = ref(0);

  const zoomPercentLabel = computed(() => `${Math.round(scale.value * 100)}%`);

  const transformStyle = computed(() => ({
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
    scale.value = 1;
  }

  function resetView() {
    scale.value = 1;
    rotateDeg.value = 0;
    viewportRef.value?.scrollTo({ left: 0, top: 0 });
  }

  function rotateCw() {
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

  return { scale, rotateDeg, zoomPercentLabel, transformStyle, zoomIn, zoomOut, actualSize, resetView, rotateCw, onWheel };
}
