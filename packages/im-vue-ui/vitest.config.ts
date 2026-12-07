import { fileURLToPath } from "node:url";
import { defineConfig } from "vitest/config";

// The kit (@flare-im/design-vue) is the host's: the apps provide it, and here it is the sibling vue-im-ui package,
// as the apps read it in their local mode.
const kit = (path: string) => fileURLToPath(new URL(`../vue-im-ui/src/${path}`, import.meta.url));
const coreSdk = (path: string) => fileURLToPath(new URL(`../../../flare-im-core-sdk/packages/flare-core-typescript-sdk/src/${path}`, import.meta.url));

export default defineConfig({
  resolve: {
    alias: [
      { find: "@flare-im/design-vue/contracts", replacement: kit("shared/contracts/index.ts") },
      { find: "@flare-im/design-vue/i18n", replacement: kit("shared/i18n/index.ts") },
      { find: "@flare-im/design-vue/utils", replacement: kit("utils/index.ts") },
      { find: "@flare-im/core-sdk/lifecycle", replacement: coreSdk("lifecycle/index.ts") },
      { find: "@flare-im/core-sdk/model", replacement: coreSdk("generated/model/index.ts") },
      { find: "@flare-im/core-sdk/bridge/flareSdkException", replacement: coreSdk("generated/bridge/flareSdkException.ts") },
      { find: "@flare-im/core-web-update", replacement: new URL("../../../flare-im-client-runtime/packages/update/flare-core-web-update/src/index.ts", import.meta.url).pathname },
    ],
  },
  test: {
    include: ["test/**/*.test.ts"],
    environment: "happy-dom",
  },
});
