/** FlareSdk 注入：应用根 provideFlareSdk 一次，组件树内 useFlareSdk 消费。 */

import { inject, provide, type InjectionKey } from "vue";
import type { FlareSdk } from "@flare-im/im-typescript-sdk";

const KEY: InjectionKey<FlareSdk> = Symbol("flare-im-sdk");

export function provideFlareSdk(sdk: FlareSdk): void {
  provide(KEY, sdk);
}

export function useFlareSdk(): FlareSdk {
  const sdk = inject(KEY);
  if (!sdk) {
    throw new Error(
      "@flare-im/im-vue-ui: FlareSdk not provided — call provideFlareSdk(createFlareSdk(bridge)) at app root",
    );
  }
  return sdk;
}
