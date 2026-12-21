// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref, type Component } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { FlareMediaResolver } from "../../shared/contracts/media";
import type { MessageLike } from "../../shared/contracts/messageRow";
import {
  IMAGE_FRAME_MAX_HEIGHT,
  IMAGE_FRAME_MAX_WIDTH,
  imageFrameSize,
  resolveTimelineAlbumMaxWidth,
  resolveTimelineImageMaxHeight,
  resolveTimelineImageMaxWidth,
} from "../../utils/imageFrame";
import { TimelineViewportStabilityTracker } from "./timelineImageMetrics";
import FlareImageGroupMessage from "./standalone/FlareImageGroupMessage.vue";
import ImageGroupView from "./MessagesView/views/ImageGroupView.vue";
import FlareImageMessage from "./standalone/FlareImageMessage.vue";
import MessageList from "./MessageList.vue";

const PLACEHOLDER = "data:image/bmp;base64,Qk0=";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => {
  host?.unmount();
  host = undefined;
  document.body.innerHTML = "";
  vi.unstubAllGlobals();
});

function message(id: string, minute: number, content: Record<string, unknown>): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`,
    clientMsgId: `client-${id}`,
    senderId: "ivy",
    senderDisplayName: "Ivy",
    conversationSeq: minute,
    createdAt,
    clientCreatedAt: createdAt,
    messageType: 1,
    content: content as MessageLike["content"],
    status: "read",
    isRecalled: false,
    isRead: true,
    timelineKey: `server:server-${id}`,
    timelineSortTs: createdAt,
    attributes: {},
  };
}

function stubListResizeObserver() {
  const callbacks: Array<(entries: { target: Element; contentRect: { width: number; height: number } }[]) => void> = [];
  const targets = new WeakMap<Element, (entries: { target: Element; contentRect: { width: number; height: number } }[]) => void>();
  vi.stubGlobal(
    "ResizeObserver",
    class {
      private cb: (entries: { target: Element; contentRect: { width: number; height: number } }[]) => void;
      constructor(cb: (entries: { target: Element; contentRect: { width: number; height: number } }[]) => void) {
        this.cb = cb;
        callbacks.push(cb);
      }
      observe(el: Element) {
        targets.set(el, this.cb);
      }
      unobserve() {}
      disconnect() {}
    },
  );
  return {
    resize(el: HTMLElement, width: number, height: number) {
      Object.defineProperty(el, "clientWidth", { configurable: true, value: width });
      Object.defineProperty(el, "clientHeight", { configurable: true, value: height });
      const cb = targets.get(el);
      cb?.([{ target: el, contentRect: { width, height } }]);
    },
  };
}

function mountTimeline(
  messages: readonly MessageLike[],
  options: { locale?: "zh-CN" | "en-US"; layoutMode?: "pc" | "h5"; mediaResolver?: FlareMediaResolver } = {},
) {
  host = mount(FlareUiProvider, {
    props: {
      themeMode: "light",
      locale: options.locale ?? "zh-CN",
      layoutMode: options.layoutMode ?? "pc",
      mediaResolver: options.mediaResolver,
    },
    slots: {
      default: () =>
        h(MessageList as Component, {
          currentUserId: "me",
          hasOlder: false,
          messages,
        }),
    },
    attachTo: document.body,
  });
  return host;
}

describe("timeline long-image max-height formula (spec §4.2, §4.3, §4.5)", () => {
  it("defaults IMAGE_FRAME_MAX_HEIGHT to 240 and resolves all viewport tiers", () => {
    expect(IMAGE_FRAME_MAX_HEIGHT).toBe(240);
    // Desktop standard (720 x 600) -> 228
    expect(resolveTimelineImageMaxHeight(600, 720, { desktop: true })).toBe(228);
    // Desktop large (1100 x 900) -> cap 260
    expect(resolveTimelineImageMaxHeight(900, 1100, { desktop: true })).toBe(260);
    // Desktop narrow/short (420 x 440) -> floor 180
    expect(resolveTimelineImageMaxHeight(440, 420, { desktop: true })).toBe(180);
    // Compact portrait (368 x 600) -> 216
    expect(resolveTimelineImageMaxHeight(600, 368)).toBe(216);
    // Compact large portrait (408 x 700) -> cap 240
    expect(resolveTimelineImageMaxHeight(700, 408)).toBe(240);
    // Compact small portrait (338 x 460) -> 166
    expect(resolveTimelineImageMaxHeight(460, 338)).toBe(166);
    // Phone landscape (760 x 240) -> 125 (height < 420 takes priority over width >= 600)
    expect(resolveTimelineImageMaxHeight(240, 760)).toBe(125);
    // Missing viewportH fallbacks
    expect(resolveTimelineImageMaxHeight(null, null)).toBe(240);
    expect(resolveTimelineImageMaxHeight(null, 720)).toBe(240);
    expect(resolveTimelineImageMaxHeight(null, 368)).toBe(220);
    expect(resolveTimelineImageMaxHeight(null, 368, { desktop: true })).toBe(240);
  });

  it("caps low-tier fixed floor and album multiplier to leave adjacent-message space", () => {
    // Standard landscape 240 -> 125, album 143.75 (leaves 96.25px)
    expect(resolveTimelineAlbumMaxWidth(290, 125, 240)).toBeCloseTo(143.75, 2);
    // Ultra-short 200 -> floor 120, album capped at 128 (leaves 72px)
    expect(resolveTimelineImageMaxHeight(200, 360)).toBe(120);
    expect(resolveTimelineAlbumMaxWidth(290, 120, 200)).toBeLessThanOrEqual(128);
    // Extreme ultra-short 160 -> single & album both leave >= 72px adjacent message headroom
    const max160 = resolveTimelineImageMaxHeight(160, 360);
    expect(max160).toBeLessThanOrEqual(88);
    expect(max160).toBeGreaterThanOrEqual(48);
    expect(resolveTimelineAlbumMaxWidth(290, max160, 160)).toBeLessThanOrEqual(88);
    // Extreme 120 -> floor 48, leaves 72px
    expect(resolveTimelineImageMaxHeight(120, 360)).toBe(48);
    expect(resolveTimelineAlbumMaxWidth(290, 48, 120)).toBeLessThanOrEqual(48);
    // Narrow column maxWidth = min(290, timelineW * 0.75)
    expect(resolveTimelineImageMaxWidth(368)).toBeCloseTo(276, 2);
    expect(resolveTimelineImageMaxWidth(338)).toBeCloseTo(253.5, 2);
    expect(resolveTimelineImageMaxWidth(720)).toBe(IMAGE_FRAME_MAX_WIDTH);
  });

  it("keeps viewport height stable across soft-keyboard / composer shrink and updates on real resize", () => {
    const tracker = new TimelineViewportStabilityTracker();
    const initial = tracker.update({
      width: 368,
      height: 600,
      windowWidth: 390,
      windowHeight: 844,
      visualViewportHeight: 844,
      desktop: false,
      editableFocused: false,
    });
    expect(initial.maxHeight).toBe(216);

    // Soft keyboard shrinks visualViewport (iOS Safari) -> stays locked at 216
    const iosKb = tracker.update({
      width: 368,
      height: 300,
      windowWidth: 390,
      windowHeight: 844,
      visualViewportHeight: 544,
      desktop: false,
      editableFocused: true,
    });
    expect(iosKb.maxHeight).toBe(216);

    // Soft keyboard shrinks innerHeight on Android Chrome while input focused -> stays locked at 216
    const androidKb = tracker.update({
      width: 368,
      height: 310,
      windowWidth: 390,
      windowHeight: 554,
      visualViewportHeight: 554,
      desktop: false,
      editableFocused: true,
    });
    expect(androidKb.maxHeight).toBe(216);

    // Real orientation change to landscape (width changes) -> updates to 125
    const rotated = tracker.update({
      width: 760,
      height: 240,
      windowWidth: 844,
      windowHeight: 390,
      visualViewportHeight: 390,
      desktop: false,
      editableFocused: true,
    });
    expect(rotated.maxHeight).toBe(125);
  });

  it("P2-2: avoids double-counting visualViewport inset on iOS Safari initial mount and rotation with keyboard open", () => {
    // iOS Safari independent visualViewport: DOM layout height (240) did NOT shrink when visualViewport shrank to 210
    const initialWithKb = new TimelineViewportStabilityTracker().update({
      width: 760,
      height: 240,
      windowWidth: 844,
      windowHeight: 390,
      visualViewportHeight: 210,
      desktop: false,
      editableFocused: true,
    });
    expect(initialWithKb.maxHeight).toBe(125);

    // Portrait -> landscape rotation while keyboard stays open on iOS Safari (un-shrunk layout height 240)
    const tracker = new TimelineViewportStabilityTracker();
    expect(
      tracker.update({
        width: 368,
        height: 600,
        windowWidth: 390,
        windowHeight: 844,
        visualViewportHeight: 844,
        desktop: false,
        editableFocused: false,
      }).maxHeight,
    ).toBe(216);
    expect(
      tracker.update({
        width: 760,
        height: 240,
        windowWidth: 844,
        windowHeight: 390,
        visualViewportHeight: 210,
        desktop: false,
        editableFocused: true,
      }).maxHeight,
    ).toBe(125);

    // Contrast: layout genuinely shrank above visualViewport (e.g. 100dvh container at 60px with 180px keyboard)
    const shrunkContainer = new TimelineViewportStabilityTracker().update({
      width: 760,
      height: 60,
      windowWidth: 844,
      windowHeight: 390,
      visualViewportHeight: 210,
      desktop: false,
      editableFocused: true,
      layoutResizesWithVisualViewport: true,
    });
    expect(shrunkContainer.maxHeight).toBe(125);
  });
});

describe("MessageList long-image max-height integration (A-01 to A-10)", () => {
  it("A-01/A-02/A-03/A-06: applies tiered maxHeight, zero-crops 9:19.5 on desktop, and shows top-aligned Long badge after load", async () => {
    const ro = stubListResizeObserver();
    const timeline = [
      message("1", 0, { contentType: "image", image: { source: { url: "https://cdn.example/land.jpg", width: 4000, height: 3000 } } }),
      message("2", 1, { contentType: "image", image: { source: { url: "https://cdn.example/phone.png", width: 1170, height: 2532 } } }),
      message("3", 2, { contentType: "image", image: { source: { url: "https://cdn.example/stitched.png", width: 800, height: 4000 }, description: "长图说明" } }),
      message("4", 3, { contentType: "image", image: { animated: true, mimeType: "image/gif", source: { url: "https://cdn.example/tall.gif", width: 800, height: 4000 } } }),
    ];
    const view = mountTimeline(timeline, { locale: "zh-CN", layoutMode: "pc" });
    await flushPromises();
    const scroller = view.get<HTMLElement>(".message-list").element;
    ro.resize(scroller, 720, 600);
    await nextTick();

    // CSS var reflects desktop 600px -> 228px
    expect(view.get<HTMLElement>(".message-list-root").attributes("style")).toContain("--flare-timeline-image-max-height: 228px");

    const frames = view.findAll<HTMLElement>(".fm-img");
    expect(frames).toHaveLength(4);
    // A-01 landscape 4:3 -> 290 x 217.5, uncropped, no long badge
    expect(frames[0].attributes("style")).toContain("--fm-img-max-h: 217.5px");
    expect(frames[0].classes()).not.toContain("fm-img--crop-top");
    expect(frames[0].find(".fm-img__long-fade").exists()).toBe(false);
    // A-02 9:19.5 screenshot -> 105.36 x 228, uncropped, no long badge
    expect(frames[1].attributes("style")).toContain("--fm-img-max-w: min(105.36px, 75cqw)");
    expect(frames[1].attributes("style")).toContain("--fm-img-max-h: 228px");
    expect(frames[1].classes()).not.toContain("fm-img--crop-top");
    // A-03 ultra-tall stitched -> 96 x 228, top-aligned, aria-label mentions 长图
    expect(frames[2].attributes("style")).toContain("--fm-img-max-w: min(96px, 75cqw)");
    expect(frames[2].attributes("style")).toContain("--fm-img-max-h: 228px");
    expect(frames[2].classes()).toContain("fm-img--crop-top");
    expect(frames[2].attributes("aria-label")).toContain("长图");
    // Before load completes: no fade or Long badge yet
    expect(frames[2].find(".fm-img__long-fade").exists()).toBe(false);
    expect(frames[2].find(".badge").exists()).toBe(false);
    // After load completes: fade and 长图 badge appear, caption remains intact
    await frames[2].get("img").trigger("load");
    expect(frames[2].find(".fm-img__long-fade").exists()).toBe(true);
    expect(frames[2].get(".badge").text()).toBe("长图");
    expect(view.text()).toContain("长图说明");
    // GIF priority: no duplicate badge
    await frames[3].get("img").trigger("load");
    expect(frames[3].findAll(".badge")).toHaveLength(1);
    expect(frames[3].get(".badge").text()).toBe("GIF");

    // A-06 desktop narrow/short 420 x 440 -> 180px, then large 1100 x 900 -> 260px
    ro.resize(scroller, 420, 440);
    await nextTick();
    expect(view.get<HTMLElement>(".message-list-root").attributes("style")).toContain("--flare-timeline-image-max-height: 180px");
    expect(frames[1].classes()).toContain("fm-img--crop-top");

    ro.resize(scroller, 1100, 900);
    await nextTick();
    expect(view.get<HTMLElement>(".message-list-root").attributes("style")).toContain("--flare-timeline-image-max-height: 260px");
    expect(frames[1].classes()).not.toContain("fm-img--crop-top");
  });

  it("A-04: single-image album aligns with single-image cap and multi-image album shrinks in short viewports", async () => {
    const ro = stubListResizeObserver();
    vi.stubGlobal("createImageBitmap", undefined);
    const timeline = [
      message("a1", 0, {
        contentType: "image_group",
        image_group: {
          images: [{ url: "https://cdn.example/tall.png", width: 800, height: 4000 }],
        },
      }),
      message("a2", 1, {
        contentType: "image_group",
        image_group: {
          images: Array.from({ length: 4 }, (_, i) => ({ url: `https://cdn.example/${i}.jpg`, width: 1000, height: 1000 })),
        },
      }),
    ];
    const view = mountTimeline(timeline, { locale: "en-US", layoutMode: "h5" });
    await flushPromises();
    const scroller = view.get<HTMLElement>(".message-list").element;
    ro.resize(scroller, 760, 240);
    await nextTick();

    const albums = view.findAllComponents(FlareImageGroupMessage);
    expect(albums).toHaveLength(2);
    const singleTile = albums[0].get(".fm-album__tile");
    expect(singleTile.classes()).toContain("fm-album__tile--crop-top");
    expect(singleTile.attributes("style")).toContain("max-height: 125px");
    expect(albums[0].get("button.fm-album__open").attributes("aria-label")).toContain("Long");
    await singleTile.get("img").trigger("load");
    expect(singleTile.find(".fm-album__long-fade").exists()).toBe(true);
    expect(singleTile.get(".badge").text()).toBe("Long");

    // Multi-image album in landscape (effectiveMaxHeight=125) shrinks width to ~143.75px
    expect(albums[1].get(".fm-album").attributes("style")).toContain("143.75px");
  });

  it("P2-1: resets single-image album long-image fade and badge when host URL switches or fails", async () => {
    vi.stubGlobal("createImageBitmap", undefined);
    const content = ref<Record<string, unknown>>({
      contentType: "image_group",
      image_group: {
        images: [{ imageId: "tall-1", width: 800, height: 4000 }],
      },
    });
    let resolveSecond!: (url: string) => void;
    const resolver = vi.fn<FlareMediaResolver>((req) => {
      if (req.fileId === "tall-1") return "https://cdn.example/tall-1.png";
      if (req.fileId === "tall-2") return new Promise<string>((r) => { resolveSecond = r; });
      return "https://cdn.example/tall-broken.png";
    });
    host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc", mediaResolver: resolver },
      slots: {
        default: () => h(ImageGroupView as Component, { content: content.value, isSelf: false, messageId: "m-album-reset" }),
      },
      attachTo: document.body,
    });
    await flushPromises();
    const tile = host.get(".fm-album__tile");
    expect(tile.classes()).toContain("fm-album__tile--crop-top");
    expect(tile.find(".fm-album__long-fade").exists()).toBe(false);
    expect(tile.find(".badge").exists()).toBe(false);

    // Load first tall image -> fade & Long badge appear
    await tile.get("img").trigger("load");
    expect(tile.find(".fm-album__long-fade").exists()).toBe(true);
    expect(tile.get(".badge").text()).toBe("Long");

    // Switch to a new image URL (still resolving) -> fade & Long badge must reset immediately
    content.value = {
      contentType: "image_group",
      image_group: {
        images: [{ imageId: "tall-2", width: 800, height: 4000 }],
      },
    };
    await nextTick();
    await flushPromises();
    expect(tile.find(".fm-album__long-fade").exists()).toBe(false);
    expect(tile.find(".badge").exists()).toBe(false);

    // Resolve and load second image -> fade & Long badge appear again
    resolveSecond("https://cdn.example/tall-2.png");
    await flushPromises();
    await tile.get("img").trigger("load");
    expect(tile.find(".fm-album__long-fade").exists()).toBe(true);
    expect(tile.get(".badge").text()).toBe("Long");

    // Image load fails -> fade & Long badge must not linger on failure placeholder
    await tile.get("img").trigger("error");
    await flushPromises();
    expect(tile.find("img").exists()).toBe(false);
    expect(tile.find(".fm-album__long-fade").exists()).toBe(false);
    expect(tile.find(".badge").exists()).toBe(false);
  });

  it("A-05/A-09/A-10: keeps scroll position and restores focus after preview close, and locks height during composer focus shrink", async () => {
    const ro = stubListResizeObserver();
    const timeline = [
      message("1", 0, {
        contentType: "image",
        image: {
          source: { url: "https://cdn.example/full-tall.png", width: 800, height: 4000, placeholderDataUrl: PLACEHOLDER },
          thumbnail: { url: "https://cdn.example/thumb-tall.png", width: 80, height: 400, placeholderDataUrl: PLACEHOLDER },
        },
      }),
    ];
    const view = mountTimeline(timeline, { locale: "en-US", layoutMode: "pc" });
    await flushPromises();
    const scroller = view.get<HTMLElement>(".message-list").element;
    ro.resize(scroller, 720, 600);
    await nextTick();

    const trigger = view.get<HTMLButtonElement>(".fm-img");
    expect(trigger.attributes("style")).toContain("--fm-img-max-h: 228px");
    // Simulate scrolled history position in browse mode
    Object.defineProperty(scroller, "scrollHeight", { configurable: true, value: 1400 });
    scroller.scrollTop = 180;
    scroller.dispatchEvent(new Event("scroll"));
    await nextTick();

    // Simulate composer textarea focused + list height shrinking while typing
    const composer = document.createElement("textarea");
    document.body.appendChild(composer);
    composer.focus();
    ro.resize(scroller, 720, 480);
    await nextTick();
    expect(trigger.attributes("style")).toContain("--fm-img-max-h: 228px");
    expect(scroller.scrollTop).toBe(180);

    // Focus trigger and open preview -> full original URL, Esc closes & restores focus & keeps scrollTop
    trigger.element.focus();
    await trigger.trigger("click");
    await flushPromises();
    const previewImg = document.body.querySelector<HTMLImageElement>(".image-preview-modal__img");
    expect(previewImg?.getAttribute("src")).toBe("https://cdn.example/full-tall.png");

    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    await flushPromises();
    await nextTick();
    expect(document.body.querySelector(".image-preview-modal")).toBeNull();
    expect(document.activeElement).toBe(trigger.element);
    expect(scroller.scrollTop).toBe(180);

    // Failure hides long badge and supports retry
    const failedImg = mount(FlareImageMessage, {
      props: { src: "https://cdn.example/bad.png", maxWidth: "96px", maxHeight: "228px", aspectRatio: 96 / 228, tallCropped: true, cropAlign: "top" },
    });
    await failedImg.get("img").trigger("error");
    expect(failedImg.find(".fm-img__long-fade").exists()).toBe(false);
    expect(failedImg.find(".badge").exists()).toBe(false);
    await failedImg.get(".fm-img").trigger("click");
    expect(failedImg.emitted("retry")).toHaveLength(1);
    failedImg.unmount();

    expect(imageFrameSize(290, 1170, 2532).height).toBeCloseTo(240, 2);
  });

  it("R3 LI-02: multi-image albums omit 48px single-tile floor and integer-align square grids at short-viewport headroom cap", async () => {
    const ro = stubListResizeObserver();
    vi.stubGlobal("createImageBitmap", undefined);
    const makeAlbum = (id: string, seq: number, count: number, senderId: "me" | "ivy") => ({
      ...message(id, seq, {
        contentType: "image_group",
        image_group: {
          images: Array.from({ length: count }, (_, i) => ({
            url: `https://cdn.example/${id}-${i}.jpg`,
            width: 800,
            height: 800,
          })),
        },
      }),
      senderId,
    });
    const timeline = [
      makeAlbum("g1", 0, 1, "ivy"),
      makeAlbum("g2", 1, 2, "ivy"),
      makeAlbum("g3-peer", 2, 3, "ivy"),
      makeAlbum("g3-me", 3, 3, "me"),
      makeAlbum("g4", 4, 4, "ivy"),
      makeAlbum("g9", 5, 9, "me"),
    ];
    const view = mountTimeline(timeline, { locale: "zh-CN", layoutMode: "pc" });
    await flushPromises();
    const scroller = view.get<HTMLElement>(".message-list").element;

    // Short viewport matching QA LI-02: 844 x 167 -> headroomCap = 95px
    ro.resize(scroller, 844, 167);
    await nextTick();

    const albums = view.findAllComponents(FlareImageGroupMessage);
    expect(albums).toHaveLength(6);
    // Only single-image album carries the single-tile min-height class
    expect(albums[0].get(".fm-album__grid").classes()).toContain("fm-album__grid--single");
    for (const multi of albums.slice(1)) {
      expect(multi.get(".fm-album__grid").classes()).not.toContain("fm-album__grid--single");
    }
    // 2-img stays 95px; 3-img & 4-img (2x2) snap 95 -> 94px (45px integer tiles); 9-img (3x3) stays 95px (29px integer tiles)
    expect(albums[1].get(".fm-album").attributes("style")).toContain("95px");
    expect(albums[2].get(".fm-album").attributes("style")).toContain("94px");
    expect(albums[3].get(".fm-album").attributes("style")).toContain("94px");
    expect(albums[4].get(".fm-album").attributes("style")).toContain("94px");
    expect(albums[5].get(".fm-album").attributes("style")).toContain("95px");

    // 166px -> headroomCap = 94px: 9-img snaps 94 -> 92px (28px integer tiles) to avoid subpixel overflow
    ro.resize(scroller, 844, 166);
    await nextTick();
    expect(albums[4].get(".fm-album").attributes("style")).toContain("94px");
    expect(albums[5].get(".fm-album").attributes("style")).toContain("92px");

    // 168px -> headroomCap = 96px: 9-img snaps 96 -> 95px (29px integer tiles)
    ro.resize(scroller, 844, 168);
    await nextTick();
    expect(albums[4].get(".fm-album").attributes("style")).toContain("96px");
    expect(albums[5].get(".fm-album").attributes("style")).toContain("95px");
  });
});
