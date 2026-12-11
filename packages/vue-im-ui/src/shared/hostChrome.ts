// A plugin page opened by a host sits under the host's navigation bar: the host draws the title and the back key.
// The plugin Web SDK provides this under the shared `Symbol.for` key for a `page` opening (its `FLARE_HOST_CHROME`),
// so the kit and the SDK need no dependency on each other. Outside a host (docs, review desk) nothing is provided
// and pages draw their own header.
import { inject, provide, toValue, watch, type InjectionKey, type MaybeRefOrGetter } from "vue";

export interface FlareHostChrome {
  setTitle(title: string): void;
}

export const flareHostChromeKey = Symbol.for("flare.plugin.hostChrome") as InjectionKey<FlareHostChrome | null>;

/**
 * Claims the host's navigation bar for the outermost page and keeps the host title in step with `title`.
 * Returns null below that page (a sheet or nested screen keeps its own header) and outside a host.
 */
export function useFlareHostChrome(title?: MaybeRefOrGetter<string | undefined>): FlareHostChrome | null {
  const chrome = inject(flareHostChromeKey, null);
  if (!chrome) return null;
  provide(flareHostChromeKey, null);
  if (title !== undefined) {
    watch(() => toValue(title)?.trim(), value => { if (value) chrome.setTitle(value); }, { immediate: true });
  }
  return chrome;
}
