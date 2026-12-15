import { inject, nextTick, onBeforeUnmount, ref, watch, type Ref } from "vue";
import { animateFlare, playMotion, stopMotion } from "./motion";
import { flareKeyboardInset } from "../shared/keyboard-inset";

/** Measure a local strip, never the surrounding editor. The old action leaves immediately. */
export function useStripMotion(key: Ref<string>, scope: () => string | undefined) {
  const inset = inject(flareKeyboardInset, ref(0));
  const target = ref<HTMLElement>();
  watch([key, scope, () => inset.value > 0], ([next, id, ime], [previous, oldId, oldIme], invalidate) => {
    const slot = target.value;
    if (!slot) return;
    if (ime || oldIme || id !== oldId || next === previous) return stopMotion(slot);
    const before = slot.getBoundingClientRect().height;
    stopMotion(slot);
    let current = true;
    invalidate(() => { current = false; });
    void nextTick(() => {
      if (!current || slot !== target.value) return;
      const after = slot.getBoundingClientRect().height;
      if (after !== before) {
        animateFlare(slot, { height: before + "px" }, next ? "normal" : "fast", { height: after + "px" });
      } else if (previous && next) playMotion(slot, "peer");
    });
  });
  onBeforeUnmount(() => { if (target.value) stopMotion(target.value); });
  return target;
}
