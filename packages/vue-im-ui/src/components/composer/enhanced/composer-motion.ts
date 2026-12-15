import { inject, nextTick, onBeforeUnmount, ref, watch, type Ref } from "vue";
import { animateFlare, stopMotion } from "../../../composables/motion";
import { useStripMotion } from "../../../composables/strip-motion";
import { flareKeyboardInset } from "../../../shared/keyboard-inset";

/** Only explicit expansion and a new reply/edit target change the reserved space. */
export function useComposerMotion(
  root: Ref<HTMLElement | null>, expanded: Ref<boolean>, stripKey: Ref<string>, conversation: () => string | undefined,
) {
  const inset = inject(flareKeyboardInset, ref(0));
  const stripSlot = useStripMotion(stripKey, conversation);
  const keyboardOpen = () => inset.value > 0;

  const fields = () => Array.from(root.value?.querySelectorAll<HTMLElement>(".composer-editor-area, .composer-input-row") ?? []);
  let revision = 0;
  function stopResize() {
    revision++;
    fields().forEach(stopMotion);
  }
  watch([expanded, keyboardOpen, conversation], stopResize, { flush: "sync" });
  onBeforeUnmount(stopResize);

  function resizeInput(next: boolean) {
    const before = inset.value ? [] : fields().map(el => ({ el, height: el.getBoundingClientRect().height }));
    expanded.value = next;
    if (!before.length) return;
    const request = revision;
    void nextTick(() => {
      if (request !== revision || inset.value) return;
      const heights = before.map(({ el }) => el.getBoundingClientRect().height);
      before.forEach(({ el, height }, i) => {
        if (height === heights[i]) return;
        animateFlare(el, { minHeight: height + "px" }, next ? "normal" : "fast", { minHeight: heights[i] + "px" });
      });
    });
  }
  return { stripSlot, resizeInput };
}
