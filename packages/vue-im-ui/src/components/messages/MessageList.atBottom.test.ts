// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref, type Component } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageList from "./MessageList.vue";

/**
 * Whether the reader is at the bottom (`spec/message-list-paging-vectors.json` `atBottom`), as the component tells the
 * host through `atBottomChange`, in a scroller that behaves like a browser's: rows 100 px high in a 400 px viewport, the
 * offset clamped to the content, and every change of it firing one `scroll` event a frame later.
 */
const table = JSON.parse(
  readFileSync(resolve(__dirname, "../../../../../spec/message-list-paging-vectors.json"), "utf8"),
) as { atBottom: { within: number } };
const ROW_PX = 100;
const VIEWPORT_PX = 400;
const FRAME_MS = 16;

function message(n: number, senderId = "ivy"): MessageLike {
  const createdAt = Date.UTC(2025, 0, 15) + n * 1000;
  return {
    serverId: `srv-${n}`, clientMsgId: `m${n}`, senderId, senderDisplayName: senderId,
    conversationSeq: n, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: { contentType: "text", text: `message ${n}` }, status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:srv-${n}`, timelineSortTs: createdAt, attributes: {},
  };
}
const rows = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, index) => message(from + index));

const restorers: Array<() => void> = [];
afterEach(() => {
  while (restorers.length) restorers.pop()!();
  vi.useRealTimers();
});

function patch<T extends object, K extends keyof T>(target: T, key: K, value: T[K]): void {
  const original = Object.getOwnPropertyDescriptor(target, key);
  Object.defineProperty(target, key, { configurable: true, writable: true, value });
  restorers.push(() => (original ? Object.defineProperty(target, key, original) : delete target[key]));
}

function browserScroller(root: HTMLElement, notifyResize: () => void) {
  const scroller = root.querySelector<HTMLElement>(".message-list")!;
  let viewportPx = VIEWPORT_PX;
  let offset = 0;
  let scrollQueued = false;
  const drawn = () => Array.from(scroller.querySelectorAll<HTMLElement>("[data-message-id]"));
  const height = (row: HTMLElement) => ROW_PX + (row.querySelector(".message-reactions") ? 36 : 0);
  const total = (items: HTMLElement[]) => items.reduce((sum, item) => sum + height(item), 0);
  const max = () => Math.max(0, total(drawn()) - viewportPx);
  const write = (value: number) => {
    const next = Math.min(max(), Math.max(0, value));
    if (next !== offset) {
      offset = next;
      scrollQueued = true;
    }
  };
  const read = () => (offset = Math.min(offset, max()));
  Object.defineProperty(scroller, "scrollTop", { configurable: true, get: read, set: (value: number) => write(value) });
  Object.defineProperty(scroller, "scrollHeight", { configurable: true, get: () => total(drawn()) });
  Object.defineProperty(scroller, "clientHeight", { configurable: true, get: () => viewportPx });
  const rectOf = (top: number, size: number) => ({ top, bottom: top + size, height: size, left: 0, right: 320, width: 320, x: 0, y: top, toJSON: () => ({}) }) as DOMRect;
  const originalRect = HTMLElement.prototype.getBoundingClientRect;
  patch(HTMLElement.prototype, "getBoundingClientRect", function (this: HTMLElement) {
    if (this === scroller) return rectOf(0, viewportPx);
    if (!this.dataset.messageId) return originalRect.call(this);
    const items = drawn();
    return rectOf(total(items.slice(0, items.indexOf(this))) - read(), height(this));
  });
  patch(HTMLElement.prototype, "scrollIntoView", function (this: HTMLElement) {
    const index = drawn().indexOf(this);
    if (index >= 0) write(index * ROW_PX - (viewportPx - ROW_PX) / 2);
  });
  const frames = setInterval(() => {
    if (!scrollQueued) return;
    scrollQueued = false;
    scroller.dispatchEvent(new Event("scroll"));
  }, FRAME_MS);
  restorers.push(() => clearInterval(frames));
  return {
    get offset() { return read(); },
    get bottomOffset() { return max(); },
    resizeViewport(height: number) {
      viewportPx = height;
      notifyResize();
    },
    /** What the forced layout in the middle of a swap can do: the empty timeline clamps the offset to 0. */
    clampToTop: () => write(0),
    /** The reader's own move: an input first, then the offset it scrolls to, `fromBottom` above the end. */
    readerScrollsTo(fromBottom: number) {
      scroller.dispatchEvent(new Event("wheel"));
      write(max() - fromBottom);
    },
  };
}

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms));
/** Long enough for the list's own placing (two frames, then re-scrolls up to 760 ms) to finish. */
const settle = () => wait(900);

function mountList(initial: MessageLike[], options: {
  onLoadOlder?: () => void;
  hasNewer?: boolean;
  windowId?: string;
  followInitialSync?: boolean;
  unreadFromId?: string;
} = {}) {
  const told: boolean[] = [];
  const messages = ref(initial);
  const hasNewer = ref(Boolean(options.hasNewer));
  const windowId = ref(options.windowId);
  const conversationId = ref("c1");
  const onLoadNewer = vi.fn();
  let notifyListResize: (() => void) | undefined;
  patch(globalThis as { ResizeObserver: unknown }, "ResizeObserver", class {
    constructor(private readonly notify: ResizeObserverCallback) {}
    observe(target: Element) {
      if (target.classList.contains("message-list")) {
        notifyListResize = () => this.notify([], this as unknown as ResizeObserver);
      }
    }
    unobserve() {}
    disconnect() {}
  });
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: {
      default: () => h(MessageList as Component, {
        conversationId: conversationId.value, currentUserId: "me", messages: messages.value,
        hasOlder: Boolean(options.onLoadOlder), onLoadOlder: options.onLoadOlder,
        hasNewer: hasNewer.value, windowId: windowId.value,
        followInitialSync: options.followInitialSync, unreadFromId: options.unreadFromId,
        onLoadNewer, onJumpToLatest: () => {},
        onAtBottomChange: (atBottom: boolean) => told.push(atBottom),
      }),
    },
  });
  restorers.push(() => host.unmount());
  const scroller = browserScroller(host.element as HTMLElement, () => {
    if (!notifyListResize) throw new Error("The message list did not register a resize observer");
    notifyListResize();
  });
  const list = host.findComponent(MessageList as Component).vm as unknown as {
    scrollToMessage(id: string, smooth?: boolean): Promise<boolean>;
  };
  return { host, told, messages, hasNewer, windowId, conversationId, scroller, list, onLoadNewer };
}

describe("whether the reader is at the bottom (atBottomChange)", () => {
  it("counts the bottom within the distance the table names", () => {
    expect(table.atBottom.within).toBe(80);
  });

  it("tells the host once after the first layout, at the newest row", async () => {
    const { told } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    expect(told).toEqual([true]);
  });

  it("tells it once for an empty list too", async () => {
    const { told } = mountList([]);
    await flushPromises();
    await settle();
    expect(told).toEqual([true]);
  });

  it("follows a local page through sync at both ends until the reader scrolls up", async () => {
    vi.useFakeTimers();
    const { told, messages, scroller } = mountList([]);
    messages.value = rows(11, 20);
    await vi.advanceTimersByTimeAsync(3 * FRAME_MS);
    expect(scroller.offset).toBe(scroller.bottomOffset);

    messages.value = rows(6, 25);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    expect(told).toEqual([true]);

    scroller.readerScrollsTo(600);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    const readingOffset = scroller.offset;
    messages.value = rows(1, 30);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(readingOffset + 5 * ROW_PX);
    expect(told).toEqual([true, false]);
  });

  it.each([0, 12])("follows initial sync through a gap from %i cached rows to the latest window", async (cached) => {
    vi.useFakeTimers();
    const { messages, hasNewer, scroller, told } = mountList(rows(1, cached), {
      followInitialSync: true, hasNewer: cached > 0,
    });
    await vi.advanceTimersByTimeAsync(900);
    hasNewer.value = true;
    messages.value = rows(1, 24);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    hasNewer.value = false;
    messages.value = rows(1, 36);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    expect(told).toEqual([true]);
  });

  it.each(["manual", "scroll", "locate", "unread", "replacement"])("gives %s priority over initial sync", async (intent) => {
    vi.useFakeTimers();
    const { host, messages, hasNewer, scroller, list, windowId, onLoadNewer } = mountList(rows(1, 24), {
      followInitialSync: true, hasNewer: true, windowId: "view-1", unreadFromId: intent === "unread" ? "m10" : undefined,
    });
    await vi.advanceTimersByTimeAsync(900);
    if (intent === "manual") {
      expect(onLoadNewer).not.toHaveBeenCalled();
      await host.get(".message-list-pagination--newer button").trigger("click");
      expect(onLoadNewer).toHaveBeenCalledOnce();
    }
    if (intent === "scroll") scroller.readerScrollsTo(600);
    if (intent === "locate") expect(await list.scrollToMessage("m8", false)).toBe(true);
    if (intent === "replacement") windowId.value = "view-2";
    await vi.advanceTimersByTimeAsync(900);
    const before = scroller.offset;
    hasNewer.value = false;
    messages.value = rows(1, 36);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(before);
    expect(scroller.offset).toBeLessThan(scroller.bottomOffset);
  });

  it("tells false when the reader scrolls up and true when they come back, and nothing within the distance", async () => {
    const { told, scroller } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    scroller.readerScrollsTo(table.atBottom.within);
    await wait(4 * FRAME_MS);
    expect(told).toEqual([true]);
    scroller.readerScrollsTo(table.atBottom.within + 20);
    await wait(4 * FRAME_MS);
    expect(told).toEqual([true, false]);
    scroller.readerScrollsTo(1200);
    await wait(4 * FRAME_MS);
    expect(told).toEqual([true, false]);
    scroller.readerScrollsTo(0);
    await wait(4 * FRAME_MS);
    expect(told).toEqual([true, false, true]);
  });

  it("keeps a survivor at the same offset through first and last reactions above it", async () => {
    vi.useFakeTimers();
    const { host, messages, scroller, told } = mountList(rows(1, 14));
    await vi.advanceTimersByTimeAsync(900);
    scroller.readerScrollsTo(575);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    const reading = host.get('[data-message-id="srv-5"]').element;
    expect(reading.getBoundingClientRect().top).toBe(-25);
    const react = (id: number) => ({ ...message(id), reactions: [{ emoji: "👍", count: 1 }] });
    messages.value = [react(1), react(2), ...rows(3, 14)];
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    expect(reading.getBoundingClientRect().top).toBe(-25);
    messages.value = rows(1, 14);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    expect(reading.getBoundingClientRect().top).toBe(-25);
    expect(told).toEqual([true, false]);
  });

  it("keeps a survivor when the first visible row disappears without paging until manual input", async () => {
    vi.useFakeTimers();
    const onLoadOlder = vi.fn();
    const { host, messages, scroller, told } = mountList(rows(1, 14), { onLoadOlder });
    await vi.advanceTimersByTimeAsync(900);
    scroller.readerScrollsTo(775);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    const survivor = host.get('[data-message-id="srv-4"]').element;
    expect(survivor.getBoundingClientRect().top).toBe(75);
    messages.value = [...rows(1, 2), ...rows(4, 14)];
    await vi.advanceTimersByTimeAsync(2 * FRAME_MS);
    expect(survivor.getBoundingClientRect().top).toBe(75);
    expect(told).toEqual([true, false]);
    expect(onLoadOlder).not.toHaveBeenCalled();
    scroller.readerScrollsTo(790);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    expect(onLoadOlder).toHaveBeenCalledOnce();
  });

  it("keeps a survivor when deletion also exposes an existing own message at the tail", async () => {
    vi.useFakeTimers();
    const own = message(13, "me");
    const { host, messages, scroller, told } = mountList([...rows(1, 12), own, message(14)]);
    await vi.advanceTimersByTimeAsync(900);
    scroller.readerScrollsTo(575);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    const survivor = host.get('[data-message-id="srv-6"]').element;
    messages.value = [...rows(1, 4), ...rows(6, 12), own];
    await vi.advanceTimersByTimeAsync(900);
    expect(survivor.getBoundingClientRect().top).toBe(75);
    expect(told).toEqual([true, false]);
  });

  it("leaves a native correction or newer input alone when the row vanishes", async () => {
    vi.useFakeTimers();
    const onLoadOlder = vi.fn();
    const { host, messages, scroller } = mountList(rows(1, 14), { onLoadOlder });
    await vi.advanceTimersByTimeAsync(900);
    scroller.readerScrollsTo(775);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    const list = host.get<HTMLElement>(".message-list").element;
    messages.value = [...rows(1, 2), ...rows(4, 14)];
    await nextTick();
    list.scrollTop = 125;
    const adjust = vi.spyOn(list, "scrollTop", "set");
    await vi.advanceTimersByTimeAsync(2 * FRAME_MS);
    expect(onLoadOlder).not.toHaveBeenCalled();
    expect(adjust).not.toHaveBeenCalled();
    messages.value = [...rows(1, 2), ...rows(5, 14)];
    await nextTick();
    scroller.readerScrollsTo(500);
    await vi.advanceTimersByTimeAsync(2 * FRAME_MS);
    expect(scroller.offset).toBe(300);
    expect(adjust).not.toHaveBeenCalled();
    adjust.mockRestore();
  });

  it("keeps the reader's history position when the composer reduces the viewport", async () => {
    vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout", "setInterval", "clearInterval", "requestAnimationFrame", "cancelAnimationFrame"] });
    const { told, scroller } = mountList(rows(1, 40));
    await vi.advanceTimersByTimeAsync(900);
    scroller.readerScrollsTo(360);
    await vi.advanceTimersByTimeAsync(FRAME_MS);
    expect(told).toEqual([true, false]);
    const readingOffset = scroller.offset;

    scroller.resizeViewport(VIEWPORT_PX - 45);
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(readingOffset);
    expect(told).toEqual([true, false]);
  });

  it("keeps following the bottom across the same viewport resize", async () => {
    vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout", "setInterval", "clearInterval", "requestAnimationFrame", "cancelAnimationFrame"] });
    const { host, told, scroller } = mountList(rows(1, 40));
    await vi.advanceTimersByTimeAsync(900);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    const newest = () => host.find<HTMLElement>('[data-message-id="srv-40"]').element.getBoundingClientRect();
    expect(newest().bottom).toBe(VIEWPORT_PX);

    scroller.resizeViewport(VIEWPORT_PX - 45);
    await vi.advanceTimersByTimeAsync(900);
    // The newest row stays on the viewport's bottom edge (rows far above it may be dropped meanwhile).
    expect(newest().bottom).toBe(VIEWPORT_PX - 45);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    expect(told).toEqual([true]);
  });

  it("stays at the bottom while messages arrive under a reader there, and stays away from it for one who scrolled up", async () => {
    const { told, messages, scroller } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    messages.value = [...messages.value, message(41)];
    await settle();
    messages.value = [...messages.value, message(42), message(43)];
    await settle();
    expect(told).toEqual([true]);
    scroller.readerScrollsTo(900);
    await wait(4 * FRAME_MS);
    messages.value = [...messages.value, message(44)];
    await settle();
    expect(told).toEqual([true, false]);
  });

  it("goes back to the bottom with the new-messages key", async () => {
    const { host, told, messages, scroller } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    scroller.readerScrollsTo(900);
    await wait(4 * FRAME_MS);
    messages.value = [...messages.value, message(41)];
    await settle();
    await host.find(".message-list-scroll-latest button").trigger("click");
    await settle();
    expect(told).toEqual([true, false, true]);
  });

  it("is at the bottom again when a message of the reader's own arrives during a locate", async () => {
    const { told, messages, list } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    expect(await list.scrollToMessage("m20", false)).toBe(true);
    await settle();
    messages.value = [...messages.value, message(41, "me")];
    await settle();
    expect(told).toEqual([true, false, true]);
  });

  for (const swapLeaves of ["top", "end"] as const) {
    it(`is not at the bottom of a window replaced without the reader asking until they move it (the swap leaves the offset at the ${swapLeaves})`, async () => {
      const { told, messages, windowId, scroller } = mountList(rows(961, 1000), { windowId: "timeline:1" });
      await flushPromises();
      await settle();
      messages.value = rows(921, 960);
      windowId.value = "timeline:2";
      await nextTick();
      if (swapLeaves === "top") scroller.clampToTop();
      await settle();
      // The list opened the new window at its newest row; that is not the reader arriving there.
      expect(told).toEqual([true, false]);
      scroller.readerScrollsTo(30);
      await wait(4 * FRAME_MS);
      expect(told).toEqual([true, false, true]);
    }, 10_000);

    it(`is at the bottom of the latest window the reader asked for (the swap leaves the offset at the ${swapLeaves})`, async () => {
      const { host, told, messages, hasNewer, windowId, scroller } = mountList(rows(921, 960), { hasNewer: true, windowId: "timeline:1" });
      await flushPromises();
      await settle();
      scroller.readerScrollsTo(900);
      await wait(4 * FRAME_MS);
      await host.find(".message-list-scroll-latest button").trigger("click");
      messages.value = rows(961, 1000);
      hasNewer.value = false;
      windowId.value = "timeline:2";
      await nextTick();
      if (swapLeaves === "top") scroller.clampToTop();
      await settle();
      expect(told).toEqual([true, false, true]);
    }, 10_000);
  }

  it("is not at the bottom while a locate holds the reading position, even when the located row is the last", async () => {
    const { told, list, scroller } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    expect(await list.scrollToMessage("m40", false)).toBe(true);
    await settle();
    expect(told).toEqual([true, false]);
    scroller.readerScrollsTo(0);
    await wait(4 * FRAME_MS);
    expect(told).toEqual([true, false, true]);
  });

  it("tells another conversation's first layout once more", async () => {
    const { told, messages, conversationId } = mountList(rows(1, 40));
    await flushPromises();
    await settle();
    conversationId.value = "c2";
    messages.value = rows(101, 140);
    await nextTick();
    // Wait for the new conversation's two-frame placement, rather than a wall-clock
    // sleep that can expire before its animation frames under a full-suite load.
    await expect.poll(() => told, { timeout: 3000 }).toEqual([true, true]);
  });
});
