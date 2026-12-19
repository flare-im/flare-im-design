// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref, type Component } from "vue";
import type { CopyImageTarget, ImageCopySource, ImageCopyState } from "../../shared/contracts/image-copy";
import { afterEach, describe, expect, it } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import MessageList from "./MessageList.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import { formatMessageTime } from "../../shared/timeline-label";

function message(id: string, minute: number, content: Record<string, unknown>): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: content as MessageLike["content"], status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {},
  };
}

const timeline = [
  message("1", 0, { contentType: "image", image: { source: { url: "https://cdn.example/1.jpg" }, description: "Sea" } }),
  message("2", 1, { contentType: "text", text: "Nice" }),
  message("3", 2, {
    contentType: "image_group",
    image_group: { images: [{ url: "https://cdn.example/2.jpg" }, { url: "https://cdn.example/3.jpg", description: "Hill" }] },
  }),
];

function mountList(messages: readonly MessageLike[], imageCopy?: ImageCopySource) {
  return mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageList as Component, { currentUserId: "me", hasOlder: false, messages, menuConfig: { imageCopy } }) },
  });
}

const modal = () => document.body.querySelector<HTMLElement>(".image-preview-modal");
const position = () => modal()?.querySelector(".image-preview-modal__position [aria-hidden='true']")?.textContent?.trim();
const shownSrc = () => modal()?.querySelector<HTMLImageElement>(".image-preview-modal__img")?.getAttribute("src");
const pageKey = (name: string) => modal()?.querySelector<HTMLButtonElement>(`button[aria-label='${name}']`);

async function press(key: string) {
  document.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true }));
  await nextTick();
}

afterEach(() => {
  document.body.innerHTML = "";
});

describe("MessageList image gallery", () => {
  it.each([false, true])("copies a Core reply's current image separately from the quoted image (envelope=%s)", async envelope => {
    const replyData = {
      quotedMessageId: "server-1",
      quotedSenderId: "ivy",
      quotedTextPreview: "Sea",
      quotedContent: { contentType: "image", source: { url: "https://cdn.example/1.jpg" } },
      currentContent: {
        contentType: "image_group",
        images: [{ source: { url: "https://cdn.example/2.jpg" } }, { source: { url: "https://cdn.example/3.jpg" } }],
      },
    };
    const quote = { messageId: "server-reply", part: "quote", imageIndex: 0 } as const;
    const reply = {
      ...message("reply", 3, { contentType: "quote", ...(envelope ? { data: replyData } : replyData) }),
      quotedImage: { target: quote, previewUrl: "https://cdn.example/1.jpg" },
    };
    const copied: CopyImageTarget[] = [];
    const host = mountList([timeline[0], reply], {
      targetForBody: (messageId, imageIndex) => ({ messageId, part: "body", imageIndex }),
      state: () => "available",
      onCopyImage: target => copied.push(target),
    });
    await flushPromises();
    const second = host.findAll("button.fm-album__open")[1];
    expect(second.exists()).toBe(true);
    await second.trigger("keydown", { key: "F10", shiftKey: true });
    const bodyMenu = host.findAllComponents(FlareActionMenu).find(menu => menu.props("open"))!;
    bodyMenu.vm.$emit("select", "copyImage");
    await host.get("[data-quote-image] button").trigger("keydown", { key: "ContextMenu" });
    const quoteMenu = host.findAllComponents(FlareActionMenu).find(menu => menu.props("open"))!;
    quoteMenu.vm.$emit("select", "copyImage");
    await second.trigger("click");
    await flushPromises();
    expect(position()).toBe("3 / 3");
    expect(shownSrc()).toBe("https://cdn.example/3.jpg");
    pageKey("Copy image")!.click();
    await press("ArrowLeft");
    pageKey("Copy image")!.click();
    expect(copied).toEqual([
      { messageId: "server-reply", part: "body", imageIndex: 1 },
      quote,
      { messageId: "server-reply", part: "body", imageIndex: 1 },
      { messageId: "server-reply", part: "body", imageIndex: 0 },
    ]);
    host.unmount();
  });

  it("copies the current message-local artwork index and preserves native copy for selection", async () => {
    const copied: CopyImageTarget[] = [];
    const state = ref<ImageCopyState>("available");
    const host = mountList(timeline, {
      targetForBody: (id, imageIndex) => ({ messageId: `canonical:${id}`, part: "body", imageIndex }),
      state: () => state.value, onCopyImage: target => copied.push(target),
    });
    await flushPromises();
    await host.findAll("button.fm-album__open")[1].trigger("click");
    await flushPromises();
    pageKey("Copy image")!.click();
    await press("ArrowLeft");
    const field = document.createElement("textarea");
    modal()!.append(field);
    const copyKey = () => new KeyboardEvent("keydown", { key: "c", ctrlKey: true, cancelable: true, bubbles: true });
    const editing = copyKey();
    field.dispatchEvent(editing);
    expect(editing.defaultPrevented).toBe(false);
    field.remove();
    const selection = document.getSelection()!;
    const text = document.createTextNode("Selectable caption");
    modal()!.append(text);
    selection.setBaseAndExtent(text, 0, text, 10);
    const selecting = copyKey();
    modal()!.dispatchEvent(selecting);
    expect(selecting.defaultPrevented).toBe(false);
    selection.removeAllRanges();
    text.remove();
    const drawing = copyKey();
    modal()!.dispatchEvent(drawing);
    expect(drawing.defaultPrevented).toBe(true);
    await press("ArrowLeft");
    pageKey("Copy image")!.click();
    expect(copied).toEqual([
      { messageId: "canonical:server-3", part: "body", imageIndex: 1 },
      { messageId: "canonical:server-3", part: "body", imageIndex: 0 },
      { messageId: "canonical:server-1", part: "body", imageIndex: 0 },
    ]);
    state.value = "preparing";
    await flushPromises();
    expect(pageKey("Preparing image…")?.getAttribute("aria-disabled")).toBe("true");
    pageKey("Preparing image…")!.click();
    expect(copied).toHaveLength(3);
    state.value = "unavailable";
    await flushPromises();
    expect(pageKey("Copy image")).toBeNull();
    host.unmount();
  });

  it("opens the conversation's gallery at the tapped picture and pages through the rest", async () => {
    const host = mountList(timeline);
    await flushPromises();
    await host.findAll("button.fm-album__open")[0].trigger("click");
    await flushPromises();

    expect(position()).toBe("2 / 3");
    expect(modal()?.querySelector(".image-preview-modal__sr")?.textContent).toBe("2 of 3");
    expect(shownSrc()).toBe("https://cdn.example/2.jpg");
    // An album's picture is saved by the browser.
    expect(modal()?.querySelector("button[aria-label='Download image']")).not.toBeNull();

    pageKey("Next image")!.click();
    await flushPromises();
    expect(position()).toBe("3 / 3");
    expect(shownSrc()).toBe("https://cdn.example/3.jpg");
    expect(pageKey("Next image")!.disabled).toBe(true);

    await press("ArrowLeft");
    await press("ArrowLeft");
    await flushPromises();
    expect(position()).toBe("1 / 3");
    expect(shownSrc()).toBe("https://cdn.example/1.jpg");
    expect(pageKey("Previous image")!.disabled).toBe(true);
    // The image message's host offers no download here.
    expect(modal()?.querySelector("button[aria-label='Download image']")).toBeNull();

    await press("Escape");
    expect(modal()).toBeNull();
    host.unmount();
  });

  it("pages with a sideways swipe and ignores one that is too short or mostly vertical", async () => {
    const host = mountList(timeline);
    await flushPromises();
    await host.get("button.fm-img").trigger("click");
    await flushPromises();
    expect(position()).toBe("1 / 3");
    const viewport = modal()!.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
    const swipe = async (dx: number, dy: number) => {
      viewport.dispatchEvent(new PointerEvent("pointerdown", { clientX: 200, clientY: 200, bubbles: true }));
      viewport.dispatchEvent(new PointerEvent("pointerup", { clientX: 200 + dx, clientY: 200 + dy, bubbles: true }));
      await flushPromises();
    };
    await swipe(-30, 0);
    expect(position()).toBe("1 / 3");
    await swipe(-70, -120);
    expect(position()).toBe("1 / 3");
    await swipe(-90, 10);
    expect(position()).toBe("2 / 3");
    await swipe(90, 0);
    expect(position()).toBe("1 / 3");
    host.unmount();
  });

  it("previews a picture alone when the list has no other picture to page to", async () => {
    const host = mountList([timeline[0]]);
    await flushPromises();
    await host.get("button.fm-img").trigger("click");
    await flushPromises();
    const preview = host.findAllComponents(ImagePreviewModal).find((modal) => modal.props("show"));
    expect(preview?.props("galleryCount")).toBe(1);
    expect(shownSrc()).toBe("https://cdn.example/1.jpg");
    expect(modal()?.querySelector(".image-preview-modal__position")).toBeNull();
    expect(modal()?.querySelector(".image-preview-modal__page")).toBeNull();
    const viewport = modal()!.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
    viewport.dispatchEvent(new PointerEvent("pointerdown", { clientY: 100, bubbles: true }));
    viewport.dispatchEvent(new PointerEvent("pointermove", { clientY: 300, bubbles: true }));
    viewport.dispatchEvent(new PointerEvent("pointerup", { clientY: 300, bubbles: true }));
    await flushPromises();
    expect(modal()).toBeNull();
    expect(host.find("button.fm-img").exists()).toBe(true);
    host.unmount();
  });

  // P6-9: the preview names who sent each picture and when, and a thumbnail strip follows the one on screen.
  it("names each picture's sender and time and pages from the thumbnail strip", async () => {
    const other = { ...message("4", 3, { contentType: "image", image: { source: { url: "https://cdn.example/4.jpg" } } }), senderId: "max", senderDisplayName: "" };
    const host = mountList([...timeline, other]);
    await flushPromises();
    await host.findAll("button.fm-album__open")[0].trigger("click");
    await flushPromises();

    expect(modal()?.querySelector(".image-preview-modal__author")?.textContent).toBe("Ivy");
    expect(modal()?.querySelector(".image-preview-modal__time")?.textContent).toContain(formatMessageTime(timeline[2].createdAt, "en-US"));
    const thumbs = () => [...modal()!.querySelectorAll<HTMLButtonElement>(".image-preview-modal__thumb")];
    expect(thumbs().map((thumb) => thumb.getAttribute("aria-label"))).toEqual(["1 of 4", "2 of 4", "3 of 4", "4 of 4"]);
    expect(thumbs()[1].getAttribute("aria-current")).toBe("true");
    expect(thumbs()[0].querySelector("img")?.getAttribute("src")).toBe("https://cdn.example/1.jpg");

    thumbs()[3].click();
    await flushPromises();
    expect(position()).toBe("4 / 4");
    expect(shownSrc()).toBe("https://cdn.example/4.jpg");
    // A sender without a display name is named by id.
    expect(modal()?.querySelector(".image-preview-modal__author")?.textContent).toBe("max");
    expect(thumbs()[3].getAttribute("aria-current")).toBe("true");
    expect(thumbs()[1].hasAttribute("aria-current")).toBe(false);

    await press("ArrowLeft");
    await flushPromises();
    expect(thumbs()[2].getAttribute("aria-current")).toBe("true");
    host.unmount();
  });

  it("draws no strip for a picture alone", async () => {
    const host = mountList([timeline[0]]);
    await flushPromises();
    await host.get("button.fm-img").trigger("click");
    await flushPromises();
    expect(modal()?.querySelector(".image-preview-modal__strip")).toBeNull();
    host.unmount();
  });

  // P6-8: with the host's save, an album picture's preview key saves that picture through it and, once saved,
  // shows it in its folder — not a second browser download.
  it("saves and locates an album picture through the host's save", async () => {
    const calls: unknown[][] = [];
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: { default: () => h(MessageList as Component, {
        currentUserId: "me", hasOlder: false, messages: timeline,
        menuConfig: { resolveMediaAction: (ctx: { pictureIndex?: number }) => (ctx.pictureIndex === 1 ? "locate" : "save") },
        availableIntents: ["mediaAction"],
        onIntent: ({ messageId, mediaAction, pictureIndex }: { messageId: string; mediaAction: string; pictureIndex?: number }) => calls.push([messageId, mediaAction, pictureIndex]),
      }) },
    });
    await flushPromises();
    await host.findAll("button.fm-album__open")[0].trigger("click");
    await flushPromises();
    pageKey("Download image")!.click();
    expect(calls).toEqual([["server-3", "download", 0]]);

    pageKey("Next image")!.click();
    await flushPromises();
    expect(pageKey("Download image")).toBeFalsy();
    pageKey("Show in folder")!.click();
    expect(calls.at(-1)).toEqual(["server-3", "openFolder", 1]);
    host.unmount();
  });
});
