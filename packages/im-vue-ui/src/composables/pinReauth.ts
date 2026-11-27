import { onBeforeUnmount, shallowRef } from "vue";
import { PinReauthNativeProvider, type PinReauthProviderOptions, type PinReauthState } from "@flare-im/im-typescript-sdk";
/** Shared presentation adapter. Applications only inject their existing SDK and platform CAPTCHA host. */
export function createPinReauthUi(options: PinReauthProviderOptions) {
  const provider = new PinReauthNativeProvider(options);
  const state = shallowRef<Readonly<PinReauthState>>(provider.coordinator.state);
  const stop = provider.coordinator.subscribe(value => { state.value = value; });
  const visibility = () => { if (document.hidden && provider.coordinator.state.submitting) provider.cancel(); };
  if (typeof document !== "undefined") document.addEventListener("visibilitychange", visibility);
  onBeforeUnmount(() => { if (typeof document !== "undefined") document.removeEventListener("visibilitychange", visibility); stop(); provider.cancel(); });
  return { provider, state };
}
export type PinReauthUi = ReturnType<typeof createPinReauthUi>;
