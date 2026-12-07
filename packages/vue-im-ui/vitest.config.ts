import path from "node:path";
import { fileURLToPath } from "node:url";

import vue from "@vitejs/plugin-vue";
import { defineConfig } from "vitest/config";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "../..");
const vueImUiRoot = path.resolve(__dirname, "src");

export default defineConfig({
  plugins: [vue()],
  resolve: {
    alias: [
      {
        find: "@flare-im/design-vue/style.css",
        replacement: path.join(vueImUiRoot, "design-system/styles/index.css"),
      },
      {
        find: "@flare-im/design-vue/theme",
        replacement: path.join(vueImUiRoot, "design-system/theme/index.ts"),
      },
      {
        find: "@flare-im/design-vue/i18n",
        replacement: path.join(vueImUiRoot, "shared/i18n/index.ts"),
      },
      {
        find: "@flare-im/design-vue/components",
        replacement: path.join(vueImUiRoot, "components/index.ts"),
      },
      {
        find: "@flare-im/design-vue/utils",
        replacement: path.join(vueImUiRoot, "utils/index.ts"),
      },
      {
        find: "@flare-im/design-vue/composables",
        replacement: path.join(vueImUiRoot, "composables/index.ts"),
      },
      {
        find: "@flare-im/design-vue/contracts",
        replacement: path.join(vueImUiRoot, "shared/contracts/index.ts"),
      },
      {
        find: "@flare-im/design-vue",
        replacement: path.join(vueImUiRoot, "index.ts"),
      },
    ],
  },
  server: {
    fs: {
      allow: [repoRoot],
    },
  },
  test: {
    environment: "node",
    // Keep component and utility tests in the same discovery window.
    include: ["src/**/*.test.ts"],
  },
});
