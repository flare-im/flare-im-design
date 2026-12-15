import { computed, onActivated, onBeforeUnmount, onDeactivated, onMounted, ref, shallowRef, watch } from "vue";
import type { FlarePluginViewModel } from "../../../shared/contracts/plugin-ui";

/** The host verifies each request. Only this component receives the temporary presentation. */
export type FlareAccountReveal = (masked: FlarePluginViewModel) => Promise<FlarePluginViewModel | undefined>;

export function useAccountBalanceViewModel(props: {
  view: FlarePluginViewModel; viewerId?: string; visible: boolean; offline: boolean;
  busyActionId?: string; onRevealBalance?: FlareAccountReveal;
}) {
  const revealed = shallowRef<FlarePluginViewModel>();
  const verifying = ref(false);
  const foreground = ref(typeof document === "undefined" || !document.hidden);
  const failed = ref(false);
  let generation = 0;
  function mask() {
    generation++;
    revealed.value = undefined;
    verifying.value = failed.value = false;
  }
  function dismiss() { foreground.value = false; mask(); }
  function resume() { foreground.value = !document.hidden; }
  function visibility() { mask(); resume(); }
  watch([() => props.viewerId, () => props.visible, () => props.offline, () => props.view, () => props.onRevealBalance],
    mask, { flush: "sync" });
  onDeactivated(dismiss);
  onActivated(resume);
  onMounted(() => {
    window.addEventListener("blur", dismiss);
    window.addEventListener("pagehide", dismiss);
    window.addEventListener("focus", resume);
    window.addEventListener("pageshow", resume);
    document.addEventListener("visibilitychange", visibility);
  });
  onBeforeUnmount(() => {
    dismiss();
    window.removeEventListener("blur", dismiss);
    window.removeEventListener("pagehide", dismiss);
    window.removeEventListener("focus", resume);
    window.removeEventListener("pageshow", resume);
    document.removeEventListener("visibilitychange", visibility);
  });
  const hidden = computed(() => !revealed.value);
  const canReveal = computed(() => foreground.value && props.visible && !props.offline && !props.busyActionId
    && !verifying.value && props.view.available && Boolean(props.onRevealBalance));
  async function toggleBalance() {
    if (revealed.value) return mask();
    if (!canReveal.value || !props.onRevealBalance) return;
    const mine = ++generation;
    verifying.value = true;
    failed.value = false;
    try {
      const result = await props.onRevealBalance(props.view);
      if (generation === mine && result?.available) revealed.value = result;
    } catch {
      if (generation === mine) failed.value = true;
    } finally {
      if (generation === mine) verifying.value = false;
    }
  }
  return { hidden, canReveal, toggleBalance, failed, display: computed(() => revealed.value ?? props.view) };
}
