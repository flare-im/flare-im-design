import { onBeforeUnmount, shallowRef, watch, type Ref } from "vue";
import {
  FlareConnectionNoticeTracker,
  type FlareConnectionNoticeModel,
  type FlareConnectionStatus,
} from "../utils/connectionNotice";

/**
 * Feeds `status` (the latest `connection://status`, null before the first) to a tracker and answers what the
 * notice shows now, waking when the presentation can next change. Shared by FlareConnectionNotice (the strip)
 * and FlareConnectionLabel (the title slot).
 */
export function useConnectionNotice(status: () => FlareConnectionStatus | null | undefined): Ref<FlareConnectionNoticeModel> {
  const tracker = new FlareConnectionNoticeTracker();
  const model = shallowRef<FlareConnectionNoticeModel>(tracker.present(Date.now()));
  let timer: ReturnType<typeof setTimeout> | undefined;

  function refresh() {
    if (timer !== undefined) clearTimeout(timer);
    timer = undefined;
    const now = Date.now();
    model.value = tracker.present(now);
    const next = tracker.nextChangeAt(now);
    if (next !== null) timer = setTimeout(refresh, Math.max(0, next - now));
  }

  watch(
    status,
    (current) => {
      tracker.observe(current ?? { phase: "idle" }, Date.now());
      refresh();
    },
    { immediate: true, deep: true },
  );
  onBeforeUnmount(() => {
    if (timer !== undefined) clearTimeout(timer);
  });
  return model;
}
