// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, ref } from "vue";
import { expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlareMediaProvider } from "../../composables/useMediaResolver";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { provideTimelineImageGallery } from "./timelineImageGallery";
import TimelineGalleryPreview from "./TimelineGalleryPreview.vue";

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
