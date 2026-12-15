// @vitest-environment happy-dom
import { mount, flushPromises } from "@vue/test-utils";
import { describe, expect, it, vi } from "vitest";
import { flareDesignTokens } from "@flareim/design-tokens";
import StickerView from "../MessagesView/views/StickerView.vue";
import FlareEmojiMessage from "./FlareEmojiMessage.vue";
import FlareStickerMessage from "./FlareStickerMessage.vue";
import { freezeStickerToStaticDataUrl } from "../../composer/FrozenStickerThumb/freezeStickerFrame";

describe("FlareStickerMessage", () => {
  const side = flareDesignTokens.sizes.component.messageStickerSize;

  it("reserves the 240px pack size until the source dimensions are available", async () => {
    const emoji = mount(FlareEmojiMessage, { props: { loadSrc: async () => "/pack.webp" } });
    const sticker = mount(FlareStickerMessage, { props: { src: "/cat.webp" } });
    await flushPromises();
    for (const box of [emoji.get("img").element, sticker.get<HTMLElement>(".fm-sticker__thumb").element]) {
      expect([box.style.width, box.style.height]).toEqual(["120px", "120px"]);
    }
    const plain = mount(FlareEmojiMessage, { props: { emoji: "😊" } });
    expect(plain.get("span").text()).toBe("😊");
    expect(plain.find("img").exists()).toBe(false);
  });

  it.each([
    [400, 200, side, `${parseFloat(side) / 2}px`],
    [240, 240, "120px", "120px"],
    [64, 80, "32px", "40px"],
    [64, 0, "120px", "120px"],
  ] as const)("fits a %i × %i sticker at two pixels per point or better", (width, height, w, h) => {
    const content = { contentType: "sticker", sticker: { url: "/cat.webp", width, height } };
    const view = mount(StickerView, { props: { content, isSelf: true, playAnimated: true } });
    const { style } = view.get("img").element;
    expect([style.width, style.height]).toEqual([w, h]);
  });

  it("uses the loaded pixels for pack-only stickers and emoji, and forgets the previous image", async () => {
    const emoji = mount(FlareEmojiMessage, { props: { loadSrc: async () => "/pack.webp" } });
    const sticker = mount(FlareStickerMessage, { props: { animated: true, loadSrc: async () => "/small.webp" } });
    await flushPromises();
    for (const view of [emoji, sticker]) {
      const img = view.get("img");
      Object.defineProperties(img.element, { naturalWidth: { value: 198 }, naturalHeight: { value: 150 } });
      await img.trigger("load");
      expect([img.element.style.width, img.element.style.height]).toEqual(["99px", "75px"]);
      await view.setProps({ loadSrc: async () => "/next.webp" });
      await flushPromises();
      expect(view.get("img").element.style.width).toBe("120px");
    }
  });

  it("keeps a paused sticker sharp even if its picker thumbnail is already cached", async () => {
    vi.stubGlobal("IntersectionObserver", undefined);
    vi.stubGlobal("fetch", async () => new Response("image"));
    vi.stubGlobal("createImageBitmap", async () => ({ width: 480, height: 270, close() {} }));
    const context = vi.spyOn(HTMLCanvasElement.prototype, "getContext")
      .mockReturnValue({ drawImage: vi.fn() } as unknown as CanvasRenderingContext2D);
    const encode = vi.spyOn(HTMLCanvasElement.prototype, "toDataURL").mockImplementation(function (this: HTMLCanvasElement) {
      return `data:image/png,${this.width}x${this.height}`;
    });
    try {
      const src = "/large.webp";
      expect(await freezeStickerToStaticDataUrl(src)).toBe("data:image/png,96x54");
      const sticker = mount(FlareStickerMessage, { props: { src, animated: false } });
      await flushPromises();
      const image = sticker.get("img");
      expect(image.attributes("src")).toBe("data:image/png,320x180");
      Object.defineProperties(image.element, { naturalWidth: { value: 320 }, naturalHeight: { value: 180 } });
      await image.trigger("load");
      const { style } = sticker.get<HTMLElement>(".fm-sticker__thumb").element;
      expect([style.width, style.height]).toEqual(["160px", "90px"]);
      sticker.unmount();
    } finally {
      encode.mockRestore();
      context.mockRestore();
      vi.unstubAllGlobals();
    }
  });

  // A sticker sent by pack and id carries no url: it plays (every frame) once its address comes back.
  it("plays an animated sticker it had to look up", async () => {
    const w = mount(FlareStickerMessage, { props: { animated: true, loadSrc: async () => "https://cdn.test/cat.gif" } });
    await flushPromises();
    expect(w.get("img").attributes("src")).toBe("https://cdn.test/cat.gif");
    expect(w.find(".fm-sticker__thumb").exists()).toBe(false);
  });

  it("freezes a paused sticker and labels a failed animation for sighted and screen reader users", async () => {
    const still = mount(FlareStickerMessage, { props: { animated: false, loadSrc: async () => "https://cdn.test/cat.gif" } });
    const lost = mount(FlareStickerMessage, { props: { animated: true, loadSrc: async () => undefined } });
    await flushPromises();
    expect(still.find(".fm-sticker__thumb").exists()).toBe(true);
    const failure = lost.get("[role=img]");
    expect(failure.text()).toMatch(/贴纸加载失败|sticker/i);
    expect(failure.attributes("aria-label")).toBe(failure.text());
    expect(lost.find("[aria-busy]").exists()).toBe(false);
  });
});
