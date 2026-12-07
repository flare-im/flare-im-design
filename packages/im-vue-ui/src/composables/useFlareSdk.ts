/** The IM client injection: the app root calls provideFlareSdk once, components under it call useFlareSdk. */

import { inject, provide, type InjectionKey } from "vue";
import type { FlareImClient, NativeBridge } from "@flare-im/core-sdk";
import type { WithIm } from "@flare-im/im-typescript-sdk";

/** A Core client with `im.*` on it, as `withIm(coreClient)` returns it. */
export type FlareImSdk = WithIm<FlareImClient & { readonly bridge: NativeBridge }>;

const KEY: InjectionKey<FlareImSdk> = Symbol("flare-im-sdk");

export function provideFlareSdk(sdk: FlareImSdk): void {
  provide(KEY, sdk);
}

export function useFlareSdk(): FlareImSdk {
  const sdk = inject(KEY);
  if (!sdk) {
    throw new Error(
      "@flare-im/im-vue-ui: the IM client is not provided — call provideFlareSdk(withIm(coreClient)) at app root",
    );
  }
  return sdk;
}
