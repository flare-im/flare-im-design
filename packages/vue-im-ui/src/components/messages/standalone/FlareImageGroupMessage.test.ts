// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { useFlareMediaProvider } from "../../../composables/useMediaResolver";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import FlareImageGroupMessage from "./FlareImageGroupMessage.vue";
import ImageGroupView from "../MessagesView/views/ImageGroupView.vue";
import ImagePreviewModal from "../../message-preview/ImagePreviewModal.vue";

const album = (count: number) =>
  Array.from({ length: count }, (_, index) => ({ src: `https://cdn.example/${index}.jpg`, alt: index === 0 ? "封面" : "" }));

function simulateTileResize() {
  let resize!: (entries: { contentRect: { width: number } }[]) => void;
  vi.stubGlobal("ResizeObserver", class {
    constructor(callback: typeof resize) { resize = callback; }
    observe() {}
    disconnect() {}
  });
  vi.stubGlobal("IntersectionObserver", undefined);
  vi.stubGlobal("devicePixelRatio", 2);
  return (width: number) => resize([{ contentRect: { width } }]);
}

describe("image-group body", () => {
  afterEach(() => vi.unstubAllGlobals());

  it("names animated images on screen and on the picture button", () => {
    const wrapper = mount(FlareImageGroupMessage, { props: { images: [{ ...album(1)[0], animated: true }] } });
    expect(wrapper.get(".badge").text()).toBe("动图");
    expect(wrapper.get("button").attributes("aria-label")).toContain("动图");
  });

  it("lays tiles out by the shared rule and covers the last with the count not drawn", () => {
    const four = mount(FlareImageGroupMessage, { props: { images: album(4) } });
    expect(four.find(".fm-album__grid").attributes("style")).toContain("--fm-album-columns: 2");
    expect(four.findAll(".fm-album__tile")).toHaveLength(4);
    expect(four.find(".fm-album__more").exists()).toBe(false);

    const twelve = mount(FlareImageGroupMessage, { props: { images: album(12) } });
    const tiles = twelve.findAll(".fm-album__tile");
    expect(tiles).toHaveLength(9);
    expect(twelve.find(".fm-album__grid").attributes("style")).toContain("--fm-album-columns: 3");
    expect(tiles[8].find(".fm-album__more").text()).toBe("+4");
    expect(twelve.findAll(".fm-album__more")).toHaveLength(1);
  });

  it("names the album and every tile, and opens the tile's own image without bitmap support", async () => {
    vi.stubGlobal("createImageBitmap", undefined);
    const wrapper = mount(FlareImageGroupMessage, { props: { images: album(12), description: "周末爬山" } });
    expect(wrapper.find(".fm-album").attributes("role")).toBe("group");
    expect(wrapper.find(".fm-album").attributes("aria-label")).toContain("12");
    const buttons = wrapper.findAll("button.fm-album__open");
    expect(buttons[0].attributes("aria-label")).toContain("1");
    expect(buttons[8].attributes("aria-label")).toContain("4");
    await buttons[8].trigger("click");
    expect(wrapper.emitted("open")?.[0]).toEqual([8]);
    expect(wrapper.find(".fm-album__description").text()).toBe("周末爬山");
    expect(wrapper.find("img").attributes("alt")).toBe("封面");
  });

  it("reserves each frame and paints the core placeholder until the native fallback loads", async () => {
    vi.stubGlobal("createImageBitmap", undefined);
    const placeholder = "data:image/bmp;base64,Qk0=";
    const images = [
      { width: 4000, height: 2000, url: "blob:wide", placeholderDataUrl: placeholder },
      { width: 200, height: 500, placeholderDataUrl: placeholder },
      { width: 0, height: 0, placeholderDataUrl: "https://untrusted.example/x" },
    ];
    const content = { contentType: "image_group", image_group: { images } };
    const view = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      return () => h(ImageGroupView as Component, { isSelf: false, content });
    } }));
    const tiles = view.findAll<HTMLElement>(".fm-album__tile");
    expect(tiles.map(tile => tile.element.style.aspectRatio)).toEqual(["2.5 / 1", "1 / 1", "1 / 1"]);
    const first = tiles[0].get<HTMLImageElement>("img");
    expect(first.element.style.backgroundImage).toContain(placeholder);
    expect(tiles[1].html()).toContain(placeholder);
    expect(tiles[2].html()).not.toContain("untrusted.example");
    await first.trigger("load");
    expect(first.element.style.backgroundImage).toBe("");
    view.unmount();
  });

  it("clears the previous frame while a replacement at the same index resolves and when its URL is empty", async () => {
    vi.stubGlobal("createImageBitmap", undefined);
    const image = ref<Record<string, unknown>>({ url: "blob:first" });
    let finish!: (url: string) => void;
    const incoming = new Promise<string>(resolve => { finish = resolve; });
    const view = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      useFlareMediaProvider(request => request.fileId === "second" ? incoming : request.url ?? "");
      return () => h(ImageGroupView as Component, {
        isSelf: false, content: { contentType: "image_group", image_group: { images: [image.value] } },
      });
    } }));
    try {
      await view.get(".fm-album__tile img").trigger("load");
      const placeholderDataUrl = "data:image/bmp;base64,Qk0=";
      image.value = { imageId: "second", placeholderDataUrl };
      await nextTick();
      expect(view.find(".fm-album__tile img").exists()).toBe(false);
      expect(view.get(".fm-album__tile").html()).toContain(placeholderDataUrl);
      finish("blob:second");
      await flushPromises();
      const second = view.get<HTMLImageElement>(".fm-album__tile img");
      expect(second.attributes("src")).toBe("blob:second");
      expect(second.element.style.backgroundImage).toContain(placeholderDataUrl);
      await second.trigger("load");
      image.value = { placeholderDataUrl };
      await nextTick();
      expect(view.get(".fm-album__tile").html()).toContain(placeholderDataUrl);
    } finally { view.unmount(); }
  });

  it("limits a tall image to the tile's physical size and discards late pixels on replacement", async () => {
    const resize = simulateTileResize();
    const bitmap = { width: 2, height: 200, close: vi.fn() };
    let finish!: (value: typeof bitmap) => void;
    const decode = vi.fn(() => new Promise<typeof bitmap>(resolve => { finish = resolve; }));
    vi.stubGlobal("fetch", async () => new Response("image"));
    vi.stubGlobal("createImageBitmap", decode);
    const view = mount(FlareImageGroupMessage, { props: { images: [{ src: "blob:tall", width: 100, height: 10000 }] } });
    try {
      await nextTick();
      resize(100);
      await flushPromises();
      expect(decode).toHaveBeenCalledWith(expect.anything(), { resizeHeight: 200 });
      const old = view.get("canvas").element;
      await view.setProps({ images: [{ src: "blob:other" }] });
      finish(bitmap);
      await flushPromises();
      expect(view.get("canvas").element).not.toBe(old);
      expect(bitmap.close).toHaveBeenCalledOnce();
    } finally { view.unmount(); }
  });

  it("decodes at the visible tile width in physical pixels and still opens the full image", async () => {
    const resize = simulateTileResize();
    const bitmap = { width: 200, height: 100, close: vi.fn() };
    const decode = vi.fn(async () => bitmap);
    const drawImage = vi.fn();
    vi.stubGlobal("fetch", vi.fn(async () => new Response("image")));
    vi.stubGlobal("createImageBitmap", decode);
    const context = vi.spyOn(HTMLCanvasElement.prototype, "getContext")
      .mockReturnValue({ drawImage } as unknown as CanvasRenderingContext2D);
    const image = { width: 4000, height: 2000, url: "blob:full", description: "Beach", placeholderDataUrl: "data:image/bmp;base64,Qk0=" };
    const content = { contentType: "image_group", image_group: { images: [image] } };
    const view = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      return () => h(ImageGroupView as Component, { isSelf: false, content });
    } }));
    try {
      await flushPromises();
      expect(view.find(".fm-album__tile img").exists()).toBe(false);
      const canvas = view.get<HTMLCanvasElement>("canvas").element;
      expect(canvas.getAttribute("aria-label")).toBe("Beach");
      expect(canvas.style.backgroundImage).toContain("data:image/bmp;");
      resize(100);
      await flushPromises();
      expect(decode).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ resizeWidth: 200 }));
      expect(drawImage).toHaveBeenCalledWith(bitmap, 0, 0, 200, 100);
      expect(bitmap.close).toHaveBeenCalledOnce();
      expect(canvas.style.backgroundImage).toBe("");
      expect([canvas.width, canvas.height]).toEqual([200, 100]);
      await view.get("button.fm-album__open").trigger("click");
      expect(view.findComponent(ImagePreviewModal).props("imageSrc")).toBe("blob:full");

      // An implementation may ignore resize hints, or return a portrait for stale landscape dimensions.
      decode.mockResolvedValueOnce({ width: 220, height: 22000, close: vi.fn() });
      resize(110);
      await flushPromises();
      expect([canvas.width, canvas.height]).toEqual([3, 220]);

      // A cross-origin image can still be displayed if the browser forbids reading its bytes.
      vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new TypeError("CORS")));
      resize(115);
      await flushPromises();
      expect(view.get(".fm-album__tile img").attributes("src")).toBe("blob:full");
    } finally {
      view.unmount();
      context.mockRestore();
    }
  });

  it.each([404, 410])("loads the original without requesting the thumbnail again after HTTP %i", async status => {
    const resize = simulateTileResize();
    const thumbnailSrc = "https://cdn.example/thumbnail.jpg";
    const src = "https://cdn.example/original.jpg";
    const fetchImage = vi.fn((url: string) => url === thumbnailSrc
      ? Promise.resolve(new Response(null, { status }))
      : new Promise<Response>(() => {}));
    vi.stubGlobal("fetch", fetchImage);
    vi.stubGlobal("createImageBitmap", vi.fn());
    const view = mount(FlareImageGroupMessage, { props: { images: [{ src, thumbnailSrc }] } });
    try {
      await nextTick();
      resize(100);
      await flushPromises();
      expect(view.find("img").exists()).toBe(false);
      resize(100);
      await flushPromises();
      expect(fetchImage.mock.calls.map(([url]) => url)).toEqual([thumbnailSrc, src]);
    } finally {
      view.unmount();
    }
  });

  it("tries the indexed thumbnail, falls back to the picture and keeps its blur placeholder", async () => {
    vi.stubGlobal("createImageBitmap", undefined);
    const placeholder = "data:image/bmp;base64,Qk0=";
    const deny = ref(false);
    const host = defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      useFlareMediaProvider(request => {
        if (request.fileId === "thumb") {
          if (deny.value) throw new Error("denied");
          return "https://cdn.example/thumb.jpg";
        }
        return request.url ?? "";
      });
      return () => h(ImageGroupView as Component, {
        isSelf: false,
        content: { contentType: "image_group", image_group: {
          images: [{ url: "https://cdn.example/first.jpg" },
            { url: "https://cdn.example/full.jpg", placeholderDataUrl: placeholder }],
          thumbnails: [{ imageIndex: 1, thumbnail: { imageId: "thumb" } }],
        } },
      });
    } });
    const view = mount(host);
    const [first, second] = view.findAll(".fm-album__tile");
    expect(first.get("img").attributes("src")).toBe("https://cdn.example/first.jpg");
    expect(second.get("img").attributes("src")).toBe("https://cdn.example/thumb.jpg");
    await second.get("img").trigger("error");
    expect(second.get("img").attributes("src")).toBe("https://cdn.example/full.jpg");
    await second.get("img").trigger("error");
    expect(second.find("img").exists()).toBe(false);
    expect(second.html()).toContain(placeholder);
    view.unmount();

    deny.value = true;
    const denied = mount(host);
    expect(denied.findAll(".fm-album__tile")[1].get("img").attributes("src")).toBe("https://cdn.example/full.jpg");
    denied.unmount();
  });

  it("draws nothing for an album without images", () => {
    expect(mount(FlareImageGroupMessage, { props: { images: [] } }).find(".fm-album").exists()).toBe(false);
  });

  it("dispatches a runtime album through the public body and previews the tile that was opened", async () => {
    const content = {
      contentType: "image_group",
      image_group: {
        description: "",
        images: [
          { imageId: "a", url: "https://cdn.example/a.jpg" },
          { imageId: "b", url: "https://cdn.example/b.jpg" },
        ],
      },
    };
    const wrapper = mount(defineComponent({
      setup() {
        useFlareI18nProvider("en-US");
        return () => h(ImageGroupView as Component, { isSelf: false, messageId: "m1", content });
      },
    }));
    const body = wrapper.findComponent(FlareImageGroupMessage);
    expect(body.props("images")).toHaveLength(2);
    // The literal "[Album] N photos" title is gone: the album is named for assistive technology instead.
    expect(wrapper.text()).not.toContain("Album");
    await wrapper.findAll("button.fm-album__open")[1].trigger("click");
    const preview = wrapper.findComponent(ImagePreviewModal);
    expect(preview.props("show")).toBe(true);
    expect(preview.props("imageSrc")).toBe("https://cdn.example/b.jpg");
  });
});
