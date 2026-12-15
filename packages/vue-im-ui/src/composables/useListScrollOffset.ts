import { watch, type Ref } from "vue";

/** Apply a host's saved offset only once the list is populated and measurable. */
export function useListScrollOffset(
  root: Ref<HTMLElement | null>, offset: Ref<number | undefined>, ready: () => boolean, measure?: () => void,
) {
  watch([root, ready, offset], ([list, populated, top], _, cleanup) => {
    if (!list || !populated || top == null || !Number.isFinite(top) || top < 0 || list.scrollTop === top) return;
    function apply() {
      if (!list?.clientHeight) return;
      observer?.disconnect();
      list.scrollTop = top!;
      measure?.();
    }
    const observer = typeof ResizeObserver === "undefined" ? undefined : new ResizeObserver(apply);
    observer?.observe(list);
    cleanup(() => observer?.disconnect());
    apply();
  }, { flush: "post" });
  return () => {
    if (offset.value != null && ready() && root.value?.clientHeight) offset.value = root.value.scrollTop;
  };
}
