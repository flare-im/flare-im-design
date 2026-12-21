import { computed, ref, watch, type ComputedRef, type Ref } from "vue";

const PULL_THRESHOLD = 64;
const PULL_MAX = 96;

/** Touch pull-to-refresh gesture state for a scrollable plugin page. */
export function usePluginPullRefresh(options: {
  scroller: Ref<HTMLElement | null>;
  canRefresh: ComputedRef<boolean>;
  refreshing: () => boolean;
  resetDeps: () => readonly unknown[];
  t: (key: string) => string;
  onPull: () => void;
}) {
  const pull = ref(0);
  let startY: number | null = null;
  const armed = computed(() => pull.value >= PULL_THRESHOLD);
  const indicatorText = computed(() =>
    armed.value ? options.t("pluginView.releaseToRefresh") : options.t("pluginView.pullToRefresh"),
  );
  function onTouchStart(event: TouchEvent): void {
    if (!options.canRefresh.value || options.refreshing() || (options.scroller.value?.scrollTop ?? 0) > 0) return;
    startY = event.touches[0]?.clientY ?? null;
  }
  function onTouchMove(event: TouchEvent): void {
    if (startY === null) return;
    const dy = (event.touches[0]?.clientY ?? startY) - startY;
    if (dy <= 0) {
      pull.value = 0;
      return;
    }
    // Resist the finger: half its travel, up to the cap.
    pull.value = Math.min(PULL_MAX, dy / 2);
    if (event.cancelable) event.preventDefault();
  }
  function cancelPull(): void {
    startY = null;
    pull.value = 0;
  }
  function onTouchEnd(): void {
    if (startY === null) return;
    const fire = armed.value && options.canRefresh.value;
    cancelPull();
    if (fire) options.onPull();
  }
  watch(options.resetDeps, cancelPull);
  return { pull, armed, indicatorText, onTouchStart, onTouchMove, onTouchEnd, cancelPull };
}
