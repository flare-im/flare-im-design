import { onScopeDispose, watch, type Ref } from "vue";
import { motionTiming, usePageVisible, useReducedMotion } from "../../composables/motion";

/** Drive scrollTop from the token curve, without asking the browser to scroll any ancestor. */
export function useContactIndex(list: Ref<HTMLElement | null>) {
  const reduced = useReducedMotion();
  const visible = usePageVisible();
  let current: { clock: Animation; frame: number; target: number } | undefined;
  function stop() {
    if (!current) return;
    cancelAnimationFrame(current.frame);
    current.clock.cancel();
    current = undefined;
  }
  function settle() {
    if (current && list.value) list.value.scrollTop = current.target;
    stop();
  }
  watch([reduced, visible], settle);
  watch(list, stop);
  onScopeDispose(stop);

  function jump(letter: string, direct = false) {
    stop();
    const el = list.value;
    // A sticky heading has already moved. Its group still starts at the true letter offset.
    const group = el?.querySelector<HTMLElement>(`[data-index-letter="${letter}"]`)?.parentElement;
    if (!el || !group) return;
    const start = el.scrollTop;
    const offset = group.getBoundingClientRect().top - el.getBoundingClientRect().top;
    const target = Math.max(0, Math.min(start + offset, el.scrollHeight - el.clientHeight));
    if (start === target) return;
    if (direct || reduced.value || !el.animate) { el.scrollTop = target; return; }
    const timing = motionTiming(el, "normal");
    if (!timing.duration) { el.scrollTop = target; return; }
    const clock = el.animate([], timing);
    const tick = () => {
      if (current?.clock !== clock) return;
      const progress = clock.effect?.getComputedTiming().progress;
      if (progress != null) el.scrollTop = start + (target - start) * progress;
      current.frame = requestAnimationFrame(tick);
    };
    current = { clock, frame: requestAnimationFrame(tick), target };
    clock.onfinish = () => { if (current?.clock === clock) settle(); };
  }
  return { jump, stop };
}
