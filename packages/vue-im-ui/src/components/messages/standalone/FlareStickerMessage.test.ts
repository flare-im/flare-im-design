// @vitest-environment happy-dom
import { mount, flushPromises } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import FlareStickerMessage from "./FlareStickerMessage.vue";

describe("FlareStickerMessage", () => {
  // A sticker sent by pack and id carries no url: it plays (every frame) once its address comes back.
  it("plays an animated sticker it had to look up", async () => {
    const w = mount(FlareStickerMessage, { props: { animated: true, loadSrc: async () => "https://cdn.test/cat.gif" } });
    await flushPromises();
    expect(w.get("img").attributes("src")).toBe("https://cdn.test/cat.gif");
    expect(w.find(".fm-sticker__thumb").exists()).toBe(false);
  });

  it("keeps the frozen first frame when the sticker does not play or its address never comes", async () => {
    const still = mount(FlareStickerMessage, { props: { animated: false, loadSrc: async () => "https://cdn.test/cat.gif" } });
    const lost = mount(FlareStickerMessage, { props: { animated: true, loadSrc: async () => undefined } });
    await flushPromises();
    expect(still.find(".fm-sticker__thumb").exists()).toBe(true);
    expect(lost.find(".fm-sticker__thumb").exists()).toBe(true);
  });
});
