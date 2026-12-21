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
