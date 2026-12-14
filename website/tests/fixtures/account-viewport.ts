import { useFlareAdaptiveProvider } from "../../../packages/vue-im-ui/src/composables/useAdaptiveMode";
import { useViewportProvider } from "../../../packages/vue-im-ui/src/composables/useViewport";
import { useFlarePlatformProvider } from "../../../packages/vue-im-ui/src/shared/platform/useFlarePlatform";

// These fixtures mount outside the preview's FlareUiProvider. Keep the screen,
// wallet and bottom-sheet capabilities on the same form factor.
export function useAccountViewport() {
  useViewportProvider();
  useFlarePlatformProvider({ adaptive: useFlareAdaptiveProvider() });
}
