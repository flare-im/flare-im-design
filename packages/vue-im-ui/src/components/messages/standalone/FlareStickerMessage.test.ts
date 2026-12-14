// @vitest-environment happy-dom
import { mount, flushPromises } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import { flareDesignTokens } from "@flareim/design-tokens";
import StickerView from "../MessagesView/views/StickerView.vue";
import FlareEmojiMessage from "./FlareEmojiMessage.vue";
import FlareStickerMessage from "./FlareStickerMessage.vue";

describe("FlareStickerMessage", () => {
  const side = flareDesignTokens.sizes.component.messageStickerSize;

  it("uses the sticker token for a sent pack emoji and stickers without dimensions", async () => {
    const emoji = mount(FlareEmojiMessage, { props: { loadSrc: async () => "/pack.webp" } });
    const sticker = mount(FlareStickerMessage, { props: { src: "/cat.webp" } });
    await flushPromises();
    for (const box of [emoji.get("img").element, sticker.get<HTMLElement>(".fm-sticker__thumb").element]) {
      expect([box.style.width, box.style.height]).toEqual([side, side]);
    }
    const plain = mount(FlareEmojiMessage, { props: { emoji: "😊" } });
    expect(plain.get("span").text()).toBe("😊");
    expect(plain.find("img").exists()).toBe(false);
  });

  it.each([
    [400, 200, side, `${parseFloat(side) / 2}px`],
    [64, 80, "64px", "80px"],
    [64, 0, side, side],
  ] as const)("fits a %i × %i sticker without enlarging small images", (width, height, w, h) => {
    const content = { contentType: "sticker", sticker: { url: "/cat.webp", width, height } };
    const view = mount(StickerView, { props: { content, isSelf: true, playAnimated: true } });
    const { style } = view.get("img").element;
    expect([style.width, style.height]).toEqual([w, h]);
  });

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
