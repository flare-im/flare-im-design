// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { expect, it } from "vitest";
import FlareStickerMessage from "./FlareStickerMessage.vue";

it("tries the pack, then the remote sticker, then a visible label", async () => {
  const sticker = mount(FlareStickerMessage, { props: {
    src: "https://example.org/remote.png", loadSrc: async () => "local.png", animated: true, fallbackText: "failed",
  } });
  await flushPromises();
  expect(sticker.get("img").attributes("src")).toBe("local.png");
  await sticker.get("img").trigger("error");
  expect(sticker.get("img").attributes("src")).toBe("https://example.org/remote.png");
  await sticker.get("img").trigger("error");
  expect(sticker.get("[role=img]").text()).toBe("failed");
  sticker.unmount();
});
