import { computed, onMounted, onScopeDispose, ref } from "vue";

/** One grant, valid only for this viewer. The host has already applied the server deadline. */
export type FlareEphemeralContent = { remainingMs: number } & ({ text: string } | { image: Blob });

export function useEphemeralViewerViewModel(
  props: { photo: boolean; consume: () => Promise<FlareEphemeralContent | null> },
  dismiss: () => void,
) {
  const state = ref<"opening" | "failed" | "expired" | "ready" | "closed">("opening");
  const text = ref("");
  const image = ref("");
  const seconds = ref(0);
  const initial = ref(0);
  const progress = computed(() => seconds.value / initial.value);
  let expiry: ReturnType<typeof setTimeout> | undefined;
  let countdown: ReturnType<typeof setInterval> | undefined;

  function forget() {
    clearTimeout(expiry);
    clearInterval(countdown);
    text.value = "";
    if (image.value) URL.revokeObjectURL(image.value);
    image.value = "";
  }
  function close() {
    if (state.value === "closed") return;
    state.value = "closed";
    forget();
    dismiss();
  }
  function failed() {
    if (state.value === "closed") return;
    forget();
    state.value = "failed";
  }
  function checkVisibility() {
    if (document.hidden) close();
  }

  async function consume() {
    try {
      const grant = await props.consume();
      if (state.value !== "opening") return;
      if (!grant || !Number.isFinite(grant.remainingMs) || grant.remainingMs <= 0) {
        state.value = "expired";
        return;
      }
      const duration = Math.min(grant.remainingMs, props.photo ? 86_400_000 : 10_000);
      expiry = setTimeout(close, duration);
      if (props.photo && "image" in grant) {
        image.value = URL.createObjectURL(grant.image);
      } else if (!props.photo && "text" in grant && grant.text) {
        text.value = grant.text;
        seconds.value = initial.value = Math.ceil(duration / 1000);
        const until = performance.now() + duration;
        countdown = setInterval(() => { seconds.value = Math.max(0, Math.ceil((until - performance.now()) / 1000)); }, 1000);
      } else return failed();
      state.value = "ready";
    } catch {
      failed();
    }
  }

  onMounted(() => {
    if (document.hidden) return close();
    window.addEventListener("blur", close);
    window.addEventListener("pagehide", close);
    document.addEventListener("visibilitychange", checkVisibility);
    void consume();
  });
  onScopeDispose(() => {
    state.value = "closed";
    forget();
    window.removeEventListener("blur", close);
    window.removeEventListener("pagehide", close);
    document.removeEventListener("visibilitychange", checkVisibility);
  });
  return { state, text, image, seconds, progress, close, failed };
}
