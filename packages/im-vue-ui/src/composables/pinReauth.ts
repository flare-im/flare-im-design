import { onBeforeUnmount, shallowRef } from "vue";
import { PinReauthCancelled, createPinReauthCoordinator, type PinReauthProviderOptions, type PinReauthState } from "@flareim/im-typescript-sdk";
/** Shared presentation adapter. Applications only inject their existing SDK and platform CAPTCHA host. */
export function createPinReauthUi(options: PinReauthProviderOptions) {
  const coordinator = createPinReauthCoordinator(options);
  const state = shallowRef<Readonly<PinReauthState>>(coordinator.state);
  const stop = coordinator.subscribe(value => { state.value = value; });
  const visibility = () => { if (document.hidden && coordinator.state.submitting) coordinator.cancel(); };
  if (typeof document !== "undefined") document.addEventListener("visibilitychange", visibility);
  onBeforeUnmount(() => { if (typeof document !== "undefined") document.removeEventListener("visibilitychange", visibility); stop(); coordinator.cancel(); });
  async function reauthenticate(
    request: Parameters<typeof coordinator.verifyChallenge>[1] & { pluginId: string; challenge: unknown },
    signal: AbortSignal,
    isCurrent: () => boolean,
  ) {
    try {
      return await coordinator.verifyChallenge({ pluginId: request.pluginId, signal, isCurrent }, request, request.challenge);
    } catch (error) {
      if (error instanceof PinReauthCancelled) return null;
      throw error;
    }
  }
  return { coordinator, state, reauthenticate };
}
export type PinReauthUi = ReturnType<typeof createPinReauthUi>;
