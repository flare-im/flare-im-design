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
        find: "@flareim/design-vue/style.css",
        replacement: path.join(vueImUiRoot, "design-system/styles/index.css"),
      },
      {
        find: "@flareim/design-vue/theme",
        replacement: path.join(vueImUiRoot, "design-system/theme/index.ts"),
      },
      {
        find: "@flareim/design-vue/i18n",
        replacement: path.join(vueImUiRoot, "shared/i18n/index.ts"),
      },
      {
        find: "@flareim/design-vue/components",
        replacement: path.join(vueImUiRoot, "components/index.ts"),
      },
      {
        find: "@flareim/design-vue/utils",
        replacement: path.join(vueImUiRoot, "utils/index.ts"),
      },
      {
        find: "@flareim/design-vue/composables",
        replacement: path.join(vueImUiRoot, "composables/index.ts"),
      },
      {
        find: "@flareim/design-vue/contracts",
        replacement: path.join(vueImUiRoot, "shared/contracts/index.ts"),
      },
      {
        find: "@flareim/design-vue",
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
