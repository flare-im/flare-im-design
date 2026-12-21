// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { flushPromises, mount } from "@vue/test-utils";
import { h, type Component } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { FlareMediaResolver } from "../../shared/contracts/media";
import type { MessageLike } from "../../shared/contracts/messageRow";
import {
  imageFrameHeight,
  imageFrameSize,
  imagePictureHints,
  placeholderBackground,
  resolveTimelineAlbumMaxWidth,
  resolveTimelineImageMaxHeight,
  resolveTimelineImageMaxWidth,
} from "../../utils/imageFrame";
import { buildMediaResolveRequest } from "../../utils/mediaResolveRequest";
import FlareImageMessage from "./standalone/FlareImageMessage.vue";
import ImageView from "./MessagesView/views/ImageView.vue";
import MessageList from "./MessageList.vue";

/** The shared table (`spec/image-frame-vectors.json`); the three native kits read the same file. */
const frames = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/image-frame-vectors.json"), "utf8")) as {
  cases: { id: string; maxWidth: number; maxHeight?: number; width: number | null; height: number | null; frameWidth: number; frameHeight: number; tallCropped: boolean }[];
  boundedCases: { id: string; maxWidth: number; maxHeight: number; width: number | null; height: number | null; frameWidth: number; frameHeight: number; tallCropped: boolean }[];
  timelineCases: { id: string; viewportHeight: number | null; viewportWidth: number | null; desktop: boolean; effectiveMaxHeight: number; maxWidth: number; albumMaxWidth: number }[];
};
const PLACEHOLDER = "data:image/bmp;base64,Qk0=";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; document.body.innerHTML = ""; });

function provided(render: () => ReturnType<typeof h>, mediaResolver?: FlareMediaResolver) {
  host = mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc", mediaResolver },
    slots: { default: render },
    attachTo: document.body,
  });
  return host;
}

describe("picture frame", () => {
  it.each(frames.cases)("$id", ({ maxWidth, maxHeight, width, height, frameWidth, frameHeight, tallCropped }) => {
    const got = imageFrameSize(maxWidth, width, height, maxHeight);
    expect(got.width).toBeCloseTo(frameWidth, 2);
    expect(got.height).toBeCloseTo(frameHeight, 2);
    expect(got.tallCropped).toBe(tallCropped);
    expect(imageFrameHeight(maxWidth, width, height, maxHeight)).toBeCloseTo(frameHeight, 2);
  });

  it.each(frames.boundedCases)("bounded: $id", ({ maxWidth, maxHeight, width, height, frameWidth, frameHeight, tallCropped }) => {
    const got = imageFrameSize(maxWidth, width, height, maxHeight);
    expect(got.width).toBeCloseTo(frameWidth, 2);
    expect(got.height).toBeCloseTo(frameHeight, 2);
    expect(got.tallCropped).toBe(tallCropped);
  });

  it.each(frames.timelineCases)("timeline: $id", ({ viewportHeight, viewportWidth, desktop, effectiveMaxHeight, maxWidth, albumMaxWidth }) => {
    expect(resolveTimelineImageMaxHeight(viewportHeight, viewportWidth, { desktop })).toBe(effectiveMaxHeight);
    expect(resolveTimelineImageMaxWidth(viewportWidth)).toBeCloseTo(maxWidth, 2);
    expect(resolveTimelineAlbumMaxWidth(240, effectiveMaxHeight, viewportHeight)).toBeCloseTo(albumMaxWidth, 2);
  });

  it("reads the core's size and placeholder from the full-size picture, then the thumbnail", () => {
    expect(imagePictureHints({ source: { width: 4000, height: 3000, placeholderDataUrl: PLACEHOLDER } }))
      .toEqual({ width: 4000, height: 3000, placeholder: PLACEHOLDER });
    expect(imagePictureHints({ source: { width: 0, height: 0 }, thumbnail: { width: 800, height: 200, placeholderDataUrl: PLACEHOLDER } }))
      .toEqual({ width: 800, height: 200, placeholder: PLACEHOLDER });
    expect(imagePictureHints({})).toEqual({ width: 0, height: 0, placeholder: "" });
    // Only a data URL becomes a CSS background: an address from a message never does.
    expect(placeholderBackground("https://evil.example/x.png")).toBeUndefined();
    expect(placeholderBackground('data:image/bmp;base64,AA"); x: url("y \\')?.backgroundImage).toBe('url("data:image/bmp;base64,AA%22);%20x:%20url(%22y%20%5C")');
    expect(placeholderBackground(PLACEHOLDER)?.backgroundImage).toBe(`url("${PLACEHOLDER}")`);
  });

  it("reserves the frame from the message's picture size before the picture loads", async () => {
    const content = { contentType: "image", image: { source: { url: "https://cdn.example/p.jpg", width: 4000, height: 1000 } } };
    const view = provided(() => h(ImageView as Component, { content, isSelf: false, messageId: "m1" }));
    await flushPromises();
    const frame = view.get<HTMLElement>(".fm-img");
    expect(frame.classes()).toContain("fm-img--framed");
    expect(frame.attributes("style")).toContain("aspect-ratio: 4 / 1");
    const unsized = { contentType: "image", image: { source: { url: "https://cdn.example/q.jpg" } } };
    host?.unmount();
    const fallback = provided(() => h(ImageView as Component, { content: unsized, isSelf: false, messageId: "m2" }));
    await flushPromises();
    const ratio = /aspect-ratio: ([\d.]+)/.exec(fallback.get<HTMLElement>(".fm-img").attributes("style") ?? "")?.[1];
    expect(Number(ratio)).toBeCloseTo(4 / 3, 5);
  });

  it("renders a 9:19.5 phone screenshot without cropping and top-aligns an ultra-tall stitched image", async () => {
    const screenshot = { contentType: "image", image: { source: { url: "https://cdn.example/phone.png", width: 1170, height: 2532 } } };
    const view = provided(() => h(ImageView as Component, { content: screenshot, isSelf: false, messageId: "m-phone" }));
    await flushPromises();
    const frame = view.get<HTMLElement>(".fm-img");
    expect(frame.attributes("style")).toContain("--fm-img-max-w: min(110.9px, 75cqw)");
    expect(frame.attributes("style")).toContain("--fm-img-max-h: 240px");
    expect(frame.classes()).not.toContain("fm-img--crop-top");
    host?.unmount();

    const stitched = { contentType: "image", image: { source: { url: "https://cdn.example/stitched.png", width: 800, height: 4000 } } };
    const tallView = provided(() => h(ImageView as Component, { content: stitched, isSelf: false, messageId: "m-tall" }));
    await flushPromises();
    const tallFrame = tallView.get<HTMLElement>(".fm-img");
    expect(tallFrame.attributes("style")).toContain("--fm-img-max-w: min(96px, 75cqw)");
    expect(tallFrame.attributes("style")).toContain("--fm-img-max-h: 240px");
    expect(tallFrame.classes()).toContain("fm-img--crop-top");
  });
});

describe("picture loading", () => {
  it("keeps fileId when localPath is present so failed Tauri asset:// falls back to remote URL", async () => {
    const req = buildMediaResolveRequest({
      kind: "image",
      messageId: "m-local-fb",
      id: "remote-file-123",
      localPath: "/home/u/.local/share/app/media_cache/abc.png",
    });
    expect(req).toEqual({
      kind: "image",
      messageId: "m-local-fb",
      localPath: "/home/u/.local/share/app/media_cache/abc.png",
      fileId: "remote-file-123",
    });
    expect(buildMediaResolveRequest({ kind: "image", id: "local-image-temp", localPath: "/tmp/a.png" })?.fileId).toBeUndefined();
    expect(buildMediaResolveRequest({ kind: "image", id: "/tmp/direct.png" })?.fileId).toBeUndefined();

    const resolver = vi.fn<FlareMediaResolver>((request) =>
      request.skipLocalPreview ? "https://cdn.example/remote-signed.png" : "asset://localhost/media_cache/abc.png",
    );
    const content = {
      contentType: "image",
      image: { source: { imageId: "remote-file-123", localPath: "/home/u/.local/share/app/media_cache/abc.png", width: 800, height: 600 } },
    };
    const view = provided(() => h(ImageView as Component, { content, isSelf: true, messageId: "m-local-fb" }), resolver);
    await flushPromises();
    expect(view.get("img").attributes("src")).toBe("asset://localhost/media_cache/abc.png");
    await view.get("img").trigger("error");
    await flushPromises();
    expect(resolver).toHaveBeenLastCalledWith(expect.objectContaining({
      kind: "image",
      fileId: "remote-file-123",
      skipLocalPreview: true,
    }));
    expect(view.get("img").attributes("src")).toBe("https://cdn.example/remote-signed.png");
  });

  it("re-resolves a fresh URL when clicking reload on a failed image", async () => {
    let call = 0;
    const resolver = vi.fn<FlareMediaResolver>(async () => {
      call += 1;
      return call === 1 ? "https://cdn.example/expired.png?sig=1" : "https://cdn.example/fresh.png?sig=2";
    });
    const content = {
      contentType: "image",
      image: { source: { imageId: "img-retry-1", width: 800, height: 600 } },
    };
    const view = provided(() => h(ImageView as Component, { content, isSelf: false, messageId: "m-retry" }), resolver);
    await flushPromises();
    expect(view.get("img").attributes("src")).toBe("https://cdn.example/expired.png?sig=1");

    await view.get("img").trigger("error");
    await flushPromises();
    expect(view.get(".fm-img").classes()).toContain("fm-img--failed");

    await view.get(".fm-img").trigger("click");
    await flushPromises();
    expect(resolver).toHaveBeenCalledTimes(2);
    expect(view.get("img").attributes("src")).toBe("https://cdn.example/fresh.png?sig=2");
    expect(view.get(".fm-img").classes()).not.toContain("fm-img--failed");
  });
  it("uses the thumbnail's own source in the timeline and asks for the original only on preview", async () => {
    const original = "https://cdn.example/original.png";
    const thumbnail = "https://cdn.example/thumbnail.png";
    const resolver = vi.fn<FlareMediaResolver>((request) => request.url || request.localPath || thumbnail);
    const content = { contentType: "image", image: {
      source: { url: original, width: 1200, height: 800 },
      thumbnail: { imageId: "preview-file", width: 120, height: 80 },
      localPath: "/local/original.png",
    } };
    const view = provided(() => h(ImageView as Component, { content, isSelf: false, messageId: "m1" }), resolver);
    await flushPromises();

    expect(resolver.mock.calls).toEqual([[{ kind: "imageThumbnail", messageId: "m1", fileId: "preview-file" }]]);
    expect(view.get("img").attributes("src")).toBe(thumbnail);

    await view.get(".fm-img").trigger("click");
    await flushPromises();
    expect(resolver).toHaveBeenCalledTimes(2);
    expect(resolver).toHaveBeenLastCalledWith(expect.objectContaining({ kind: "image", messageId: "m1", url: original }));
    expect(document.body.querySelector(".image-preview-modal__img")?.getAttribute("src")).toBe(original);
  });

  it("uses the original once when the message has no addressable thumbnail", async () => {
    const original = "https://cdn.example/original.png";
    const resolver = vi.fn<FlareMediaResolver>((request) => request.url || "");
    const content = { contentType: "image", image: {
      source: { url: original },
      thumbnail: { width: 120, height: 80 },
    } };
    const view = provided(() => h(ImageView as Component, { content, isSelf: false, messageId: "m1" }), resolver);
    await flushPromises();

    expect(resolver.mock.calls).toEqual([[{ kind: "image", messageId: "m1", url: original }]]);
    expect(view.get("img").attributes("src")).toBe(original);
  });

  it("draws the placeholder until the first picture loads, then keeps the old picture while a new source loads", async () => {
    const view = mount(FlareImageMessage, { props: { src: "", loading: true, placeholder: PLACEHOLDER, maxWidth: 290, aspectRatio: 4 / 3 } });
    host = view;
    const message = view;
    // Still resolving: the blurred placeholder fills the frame instead of the icon.
    expect(view.get<HTMLElement>(".ph--picture").element.style.backgroundImage).toContain(PLACEHOLDER);
    await message.setProps({ src: "https://cdn.example/a.jpg", loading: false });
    const first = view.get<HTMLImageElement>("img");
    expect(first.element.style.backgroundImage).toContain(PLACEHOLDER);
    await first.trigger("load");
    expect(first.element.style.backgroundImage).toBe("");

    await message.setProps({ src: "https://cdn.example/b.jpg" });
    const second = view.get<HTMLImageElement>("img");
    // The same element: the browser keeps drawing the old picture until the new one has loaded.
    expect(second.element).toBe(first.element);
    expect(second.attributes("src")).toBe("https://cdn.example/b.jpg");
    expect(second.element.style.backgroundImage).toBe("");
    expect(view.find(".ph").exists()).toBe(false);
  });
});

function message(id: string, minute: number, content: Record<string, unknown>): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: content as MessageLike["content"], status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {},
  };
}

describe("conversation gallery", () => {
  it("tells the host each picture it shows, once, and draws its thumbnail until the full size loads", async () => {
    const shown: [string, number][] = [];
    const timeline = [
      message("1", 0, { contentType: "image", image: {
        source: { url: "https://cdn.example/1.jpg" }, thumbnail: { url: "https://cdn.example/1-thumb.jpg" },
      } }),
      message("2", 1, { contentType: "image", image: { source: { url: "https://cdn.example/2.jpg" } } }),
    ];
    const view = provided(() => h(MessageList as Component, {
      currentUserId: "me", hasOlder: false, messages: timeline,
      onGalleryShow: (id: string, index: number) => shown.push([id, index]),
    }));
    await flushPromises();
    await view.findAll(".fm-img")[0].trigger("click");
    await flushPromises();
    expect(shown).toEqual([["server-1", 0]]);
    const modal = document.body.querySelector<HTMLElement>(".image-preview-modal")!;
    expect(modal.querySelector(".image-preview-modal__underlay")?.getAttribute("src")).toBe("https://cdn.example/1-thumb.jpg");
    modal.querySelector(".image-preview-modal__img")!.dispatchEvent(new Event("load"));
    await flushPromises();
    // happy-dom reports no natural size, so a load reads as a failure; the underlay goes with the loading state either way.
    expect(modal.querySelector(".image-preview-modal__underlay")).toBeNull();
    modal.querySelector<HTMLButtonElement>("button[aria-label='Next image']")!.click();
    await flushPromises();
    modal.querySelector<HTMLButtonElement>("button[aria-label='Next image']")!.click();
    await flushPromises();
    expect(shown).toEqual([["server-1", 0], ["server-2", 0]]);
  });
});
