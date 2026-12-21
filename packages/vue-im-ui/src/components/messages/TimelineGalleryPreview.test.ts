// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, ref } from "vue";
import { afterEach, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlareMediaProvider } from "../../composables/useMediaResolver";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { defaultMessageLifecycle } from "../../shared/contracts/message-lifecycle";
import { provideTimelineImageGallery } from "./timelineImageGallery";
import TimelineGalleryPreview from "./TimelineGalleryPreview.vue";

afterEach(() => { document.body.innerHTML = ""; });

it.each(["replace", "deleted", "recalled"] as const)("keeps the open gallery across an equivalent update, then retires it on %s", async change => {
  const album = (other: string) => ({
    clientMsgId: "m", timelineKey: "m",
    content: { contentType: "image_group", image_group: { images: [{ imageId: "a" }, { imageId: other }] } },
  } as unknown as MessageLike);
  const messages = ref([album("b")]);
  const wrapper = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      const gallery = provideTimelineImageGallery(() => messages.value);
      gallery.report("m", 0, { fullUrl: "blob:one", alt: "", download: null, downloading: false });
      gallery.open("m", 0);
      return () => h(TimelineGalleryPreview, { gallery });
    },
  }));
  try {
    await flushPromises();
    const image = document.querySelector(".image-preview-modal__img");
    expect(image).not.toBeNull();
    messages.value = [album("b")];
    await flushPromises();
    expect(document.querySelector(".image-preview-modal__img")).toBe(image);
    messages.value = change === "replace" ? [album("c")] : [{ ...album("b"), lifecycle: { ...defaultMessageLifecycle, mutation: change } }];
    await flushPromises();
    expect(document.querySelector(".image-preview-modal")).toBeNull();
  } finally { wrapper.unmount(); }
});

it("re-resolves only the failed album original, retains its thumbnail and discards a late reply after recall", async () => {
  const messages = ref([{
    messageId: "m", clientMsgId: "m", timelineKey: "m",
    content: { contentType: "image_group", image_group: { images: [{ imageId: "a" }, { imageId: "b" }] } },
  } as unknown as MessageLike]);
  let resolve!: (url: string) => void;
  const lookup = vi.fn(() => new Promise<string>(done => { resolve = done; }));
  const wrapper = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      useFlareMediaProvider(lookup);
      const gallery = provideTimelineImageGallery(() => messages.value);
      gallery.report("m", 1, { fullUrl: "blob:obsolete", thumbnail: "blob:thumb", alt: "", download: null, downloading: false });
      gallery.open("m", 1);
      return () => h(TimelineGalleryPreview, { gallery });
    },
  }));
  try {
    await flushPromises();
    document.querySelector(".image-preview-modal__img")!.dispatchEvent(new Event("error"));
    await flushPromises();
    expect(document.querySelector(".image-preview-modal__fallback")?.getAttribute("src")).toBe("blob:thumb");
    document.querySelector<HTMLButtonElement>(".image-preview-modal__retry")!.click();
    await flushPromises();
    expect(lookup).toHaveBeenCalledWith(expect.objectContaining({ skipLocalPreview: true, fileId: "b", messageId: "m", mediaIndex: 1 }));
    messages.value = [];
    await flushPromises();
    resolve("blob:forbidden");
    await flushPromises();
    expect(document.querySelector(".image-preview-modal")).toBeNull();
  } finally { wrapper.unmount(); }
});

it("hides viewer fileName on PC while preserving save fileName and switches to phone chrome without strip/time on touch input", async () => {
  const savedNames: string[] = [];
  const messages = ref([{
    messageId: "m1", clientMsgId: "m1", timelineKey: "m1",
    senderId: "u1", senderDisplayName: "安娜", createdAt: 1_736_922_600_000,
    content: { contentType: "image_group", image_group: { images: [{ imageId: "a" }, { imageId: "b" }] } },
  } as unknown as MessageLike]);

  const mountMode = (capabilities: { pointer: "fine" | "coarse"; hover: boolean }) => mount(defineComponent({
    setup() {
      const gallery = provideTimelineImageGallery(() => messages.value);
      gallery.report("m1", 0, { fullUrl: "blob:one", thumbnail: "blob:t1", alt: "图1", download: null, downloading: false });
      gallery.report("m1", 1, { fullUrl: "blob:two", thumbnail: "blob:t2", alt: "图2", download: null, downloading: false });
      gallery.open("m1", 0);
      return () => h(FlareUiProvider, { themeMode: "light", locale: "zh-CN", layoutMode: "auto", platform: { capabilities } }, {
        default: () => h(TimelineGalleryPreview, {
          gallery,
          menuConfig: {
            mediaSave: (_msg, idx) => ({
              downloading: false,
              saved: false,
              fileName: idx === 1 ? "album_second.png" : "album_first.png",
              run: () => savedNames.push(idx === 1 ? "album_second.png" : "album_first.png"),
            }),
          },
        }),
      });
    },
  }));

  const pc = mountMode({ pointer: "fine", hover: true });
  try {
    await flushPromises();
    const modal = document.querySelector<HTMLElement>(".image-preview-modal")!;
    expect(modal.classList.contains("image-preview-modal--phone")).toBe(false);
    expect(modal.textContent).toContain("安娜");
    expect(modal.textContent).not.toContain("album_first.png");
    expect(modal.querySelector(".image-preview-modal__time")).not.toBeNull();
    expect(modal.querySelector(".image-preview-modal__strip")).not.toBeNull();
    modal.querySelector<HTMLButtonElement>("button[aria-label='下载图片']")!.click();
    expect(savedNames).toEqual(["album_first.png"]);
  } finally { pc.unmount(); }

  const phone = mountMode({ pointer: "coarse", hover: false });
  try {
    await flushPromises();
    const modal = document.querySelector<HTMLElement>(".image-preview-modal")!;
    expect(modal.classList.contains("image-preview-modal--phone")).toBe(true);
    expect(modal.textContent).toContain("安娜");
    expect(modal.textContent).not.toContain("album_first.png");
    expect(modal.querySelector(".image-preview-modal__time")).toBeNull();
    expect(modal.querySelector(".image-preview-modal__strip")).toBeNull();
    expect(modal.querySelector(".image-preview-modal__bottom-bar")).not.toBeNull();
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }));
    await flushPromises();
    expect(modal.querySelector(".image-preview-modal__position [aria-hidden='true']")?.textContent).toBe("2 / 2");
    modal.querySelector<HTMLButtonElement>(".image-preview-modal__bottom-bar button[aria-label='下载图片']")!.click();
    expect(savedNames).toEqual(["album_first.png", "album_second.png"]);
  } finally { phone.unmount(); }
});

it("remounts the preview image on retry when the resolver returns the same signed URL (sameUrl: true) and on a fresh URL (sameUrl: false)", async () => {
  const single = (id: string) => ({
    messageId: id, clientMsgId: id, timelineKey: id,
    content: { contentType: "image", image: { source: { imageId: "orig-20" }, thumbnail: { imageId: "thumb-20" } } },
  } as unknown as MessageLike);

  // Case 1: sameUrl === true (e.g., AccessMemo cache hit after transient 503) — single and repeated retry.
  {
    const messages = ref([single("m20-same")]);
    let pendingResolve!: (url: string) => void;
    let calls = 0;
    const lookup = vi.fn(() => {
      calls += 1;
      if (calls === 1) return Promise.resolve("https://media.local/obj/orig-20?sig=same");
      return new Promise<string>((done) => { pendingResolve = done; });
    });
    const wrapper = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        useFlareMediaProvider(lookup);
        const gallery = provideTimelineImageGallery(() => messages.value);
        gallery.report("m20-same", 0, { fullUrl: "", thumbnail: "https://media.local/obj/thumb-20?sig=t", alt: "seq20", download: null, downloading: false });
        gallery.open("m20-same", 0);
        return () => h(TimelineGalleryPreview, { gallery });
      },
    }));
    try {
      await flushPromises();
      const view = document.querySelector(".image-preview-modal")!;
      const img1 = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(img1.getAttribute("src")).toBe("https://media.local/obj/orig-20?sig=same");
      img1.dispatchEvent(new Event("error"));
      await flushPromises();
      expect(document.querySelector(".image-preview-modal__fallback")?.getAttribute("src")).toBe("https://media.local/obj/thumb-20?sig=t");
      document.querySelector<HTMLButtonElement>(".image-preview-modal__retry")!.click();
      await flushPromises();
      expect(lookup).toHaveBeenCalledTimes(2);
      expect(lookup).toHaveBeenLastCalledWith(expect.objectContaining({ skipLocalPreview: true, fileId: "orig-20", messageId: "m20-same" }));
      // While re-resolve is still in flight, do not prematurely remount the failed <img>.
      expect(document.querySelector<HTMLImageElement>(".image-preview-modal__img")).toBe(img1);

      pendingResolve("https://media.local/obj/orig-20?sig=same");
      await flushPromises();
      const img2 = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(img2).not.toBe(img1);
      expect(img2.getAttribute("src")).toBe("https://media.local/obj/orig-20?sig=same");

      // Second consecutive same-URL failure + retry also remounts cleanly.
      img2.dispatchEvent(new Event("error"));
      await flushPromises();
      document.querySelector<HTMLButtonElement>(".image-preview-modal__retry")!.click();
      await flushPromises();
      pendingResolve("https://media.local/obj/orig-20?sig=same");
      await flushPromises();
      const img3 = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(img3).not.toBe(img2);
      Object.defineProperty(img3, "naturalWidth", { value: 93, configurable: true });
      Object.defineProperty(img3, "naturalHeight", { value: 155, configurable: true });
      img3.dispatchEvent(new Event("load"));
      await flushPromises();
      expect(document.querySelector(".image-preview-modal")).toBe(view);
      expect(document.querySelector(".image-preview-modal__stage")?.getAttribute("data-image-state")).toBe("ready");
    } finally { wrapper.unmount(); }
  }

  // Case 2: sameUrl === false (re-signed fresh URL) — single remount only after fresh URL arrives.
  {
    const messages = ref([single("m20-fresh")]);
    let pendingResolve!: (url: string) => void;
    let calls = 0;
    const lookup = vi.fn(() => {
      calls += 1;
      if (calls === 1) return Promise.resolve("https://media.local/obj/orig-20?sig=v1");
      return new Promise<string>((done) => { pendingResolve = done; });
    });
    const wrapper = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        useFlareMediaProvider(lookup);
        const gallery = provideTimelineImageGallery(() => messages.value);
        gallery.report("m20-fresh", 0, { fullUrl: "", thumbnail: "https://media.local/obj/thumb-20?sig=t", alt: "seq20", download: null, downloading: false });
        gallery.open("m20-fresh", 0);
        return () => h(TimelineGalleryPreview, { gallery });
      },
    }));
    try {
      await flushPromises();
      const img1 = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      img1.dispatchEvent(new Event("error"));
      await flushPromises();
      document.querySelector<HTMLButtonElement>(".image-preview-modal__retry")!.click();
      await flushPromises();
      expect(document.querySelector<HTMLImageElement>(".image-preview-modal__img")).toBe(img1);
      pendingResolve("https://media.local/obj/orig-20?sig=v2");
      await flushPromises();
      const img2 = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(img2).not.toBe(img1);
      expect(img2.getAttribute("src")).toBe("https://media.local/obj/orig-20?sig=v2");
      Object.defineProperty(img2, "naturalWidth", { value: 93, configurable: true });
      Object.defineProperty(img2, "naturalHeight", { value: 155, configurable: true });
      img2.dispatchEvent(new Event("load"));
      await flushPromises();
      expect(document.querySelector(".image-preview-modal__stage")?.getAttribute("data-image-state")).toBe("ready");
    } finally { wrapper.unmount(); }
  }
});
