// @vitest-environment node
import { expect, it } from "vitest";
import { createSSRApp, h, ref } from "vue";
import { renderToString } from "vue/server-renderer";
import { useImagePreviewPaging } from "./useImagePreviewPaging";

it("renders the gallery position without viewport styles on the server", async () => {
  const app = createSSRApp({
    setup() {
      const { drag, backdrop, positionText } = useImagePreviewPaging({ galleryIndex: 1, galleryCount: 3 }, {
        t: key => key, scale: ref(1), onPrevious() {}, onNext() {}, onClose() {},
      });
      drag.value = 20;
      return () => h("div", { style: backdrop.value }, positionText.value);
    },
  });
  const html = await renderToString(app);
  expect(html).toContain("2 / 3");
  expect(html).not.toContain("background");
});
