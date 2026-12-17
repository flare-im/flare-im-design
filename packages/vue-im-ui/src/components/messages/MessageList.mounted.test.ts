// @vitest-environment happy-dom
import type { FlareMessageIntent } from "../../shared/contracts/message-intent";
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref, type Component } from "vue";
import { afterEach, describe, expect, it } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { FlareMediaResolveRequest } from "../../shared/contracts/media";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageBubble from "./MessageBubble.vue";
import MessageList from "./MessageList.vue";

/**
 * The rows MessageList mounts out of a long window, in a scroller that lays rows out like a browser: a picture row
 * IMAGE_ROW_PX high (its frame is reserved from the picture's size before the picture loads), a text row TEXT_ROW_PX,
 * a date pill or the unread divider SEPARATOR_PX, in a VIEWPORT_PX viewport. The offset is clamped to the content and
 * every change of it fires one `scroll` event a frame later.
 */
const VIEWPORT_PX = 600;
const IMAGE_ROW_PX = 240;
const TEXT_ROW_PX = 60;
const SEPARATOR_PX = 30;
const FRAME_MS = 16;
/** The bound the list keeps on its mounted rows, whatever the window's length. */
const MAX_MOUNTED_ROWS = 60;
const WINDOW_ROWS = 2000;
const PLACEHOLDER = "data:image/bmp;base64,Qk0=";
const DAY_MS = 86_400_000;

function message(n: number, kind: "image" | "text" = "image", senderId = n % 3 ? "ivy" : "me"): MessageLike {
  // Twenty messages a day, minutes apart: a date pill opens every twentieth row.
  const createdAt = Date.UTC(2025, 0, 1) + Math.floor(n / 20) * DAY_MS + (n % 20) * 60_000;
  const content = kind === "image"
    ? { contentType: "image", image: { source: { url: `https://cdn.example/${n}.jpg`, width: 1200, height: 900, placeholderDataUrl: PLACEHOLDER } } }
    : { contentType: "text", text: `message ${n}` };
  return {
    serverId: `srv-${n}`, clientMsgId: `m${n}`, senderId, senderDisplayName: senderId,
    conversationSeq: n, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: content as MessageLike["content"], status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:srv-${n}`, timelineSortTs: createdAt, attributes: {},
  };
}
const history = (from: number, to: number, kind: "image" | "text" = "image") =>
  Array.from({ length: to - from + 1 }, (_, index) => message(from + index, kind));

const restorers: Array<() => void> = [];
afterEach(() => {
  while (restorers.length) restorers.pop()!();
  document.body.innerHTML = "";
});

function patch<T extends object, K extends keyof T>(target: T, key: K, value: T[K]): void {
  const original = Object.getOwnPropertyDescriptor(target, key);
  Object.defineProperty(target, key, { configurable: true, writable: true, value });
  restorers.push(() => (original ? Object.defineProperty(target, key, original) : delete target[key]));
}

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms));
/** Long enough for the list's own placing (two frames, then re-scrolls up to 760 ms) to finish. */
const settle = () => wait(900);

function browserScroller(root: HTMLElement) {
  const scroller = root.querySelector<HTMLElement>(".message-list")!;
  const content = scroller.querySelector<HTMLElement>(".message-list-content")!;
  let offset = 0;
  let queued = false;
  const heightOf = (element: Element) => {
    if (element.matches(".message-row")) return element.querySelector(".fm-img") ? IMAGE_ROW_PX : TEXT_ROW_PX;
    return element.matches(".flare-date-pill, .flare-unread-divider") ? SEPARATOR_PX : 0;
  };
  const layout = () => {
    const boxes = new Map<Element, { top: number; height: number }>();
    let total = 0;
    for (const element of Array.from(content.children)) {
      const height = heightOf(element);
      boxes.set(element, { top: total, height });
      total += height;
    }
    return { boxes, total };
  };
  const boxOf = (element: Element) => {
    let node: Element | null = element;
    while (node && node.parentElement !== content) node = node.parentElement;
    return node ? layout().boxes.get(node) : undefined;
  };
  const max = () => Math.max(0, layout().total - VIEWPORT_PX);
  const write = (value: number) => {
    const next = Math.min(max(), Math.max(0, value));
    if (next !== offset) {
      offset = next;
      queued = true;
    }
  };
  const read = () => (offset = Math.min(offset, max()));
  Object.defineProperty(scroller, "scrollTop", { configurable: true, get: read, set: (value: number) => write(value) });
  Object.defineProperty(scroller, "scrollHeight", { configurable: true, get: () => layout().total });
  Object.defineProperty(scroller, "clientHeight", { configurable: true, get: () => VIEWPORT_PX });
  const rectOf = (top: number, size: number) => ({ top, bottom: top + size, height: size, left: 0, right: 320, width: 320, x: 0, y: top, toJSON: () => ({}) }) as DOMRect;
  const originalRect = HTMLElement.prototype.getBoundingClientRect;
  patch(HTMLElement.prototype, "getBoundingClientRect", function (this: HTMLElement) {
    if (this === scroller) return rectOf(0, VIEWPORT_PX);
    const box = scroller.contains(this) ? boxOf(this) : undefined;
    return box ? rectOf(box.top - read(), box.height) : originalRect.call(this);
  });
  patch(HTMLElement.prototype, "scrollIntoView", function (this: HTMLElement, options?: ScrollIntoViewOptions | boolean) {
    const box = boxOf(this);
    if (!box) return;
    const block = typeof options === "object" ? options.block : "start";
    if (block === "center") write(box.top - (VIEWPORT_PX - box.height) / 2);
    else if (block !== "nearest") write(box.top);
    else if (box.top < read()) write(box.top);
    else if (box.top + box.height > read() + VIEWPORT_PX) write(box.top + box.height - VIEWPORT_PX);
  });
  const frames = setInterval(() => {
    if (!queued) return;
    queued = false;
    scroller.dispatchEvent(new Event("scroll"));
  }, FRAME_MS);
  restorers.push(() => clearInterval(frames));
  const rowOf = (n: number) => scroller.querySelector<HTMLElement>(`[data-message-id="srv-${n}"]`);
  return {
    get offset() { return read(); },
    get bottomOffset() { return max(); },
    /** The seq of every mounted message, in DOM order. */
    mounted: () => Array.from(scroller.querySelectorAll<HTMLElement>("[data-message-id]")).map((row) => Number(row.dataset.messageId!.slice(4))),
    rowOf,
    /** Where row `n` is on screen (its top against the viewport's top); undefined while it is not mounted. */
    screenTop: (n: number) => { const row = rowOf(n); return row ? row.getBoundingClientRect().top : undefined; },
    inView: (n: number) => { const box = rowOf(n)?.getBoundingClientRect(); return Boolean(box && box.top >= 0 && box.bottom <= VIEWPORT_PX); },
    /** The first row on screen. */
    firstOnScreen: () => Array.from(scroller.querySelectorAll<HTMLElement>("[data-message-id]")).find((row) => row.getBoundingClientRect().bottom > 0)!,
    /** The reader's own wheel move by `delta` px, and the frames that lay it out. */
    async readerScrollsBy(delta: number) {
      scroller.dispatchEvent(new Event("wheel"));
      write(read() + delta);
      await wait(2 * FRAME_MS);
    },
  };
}

function mountList(initial: MessageLike[], options: { multiSelectMode?: boolean; selectedIds?: string[]; unreadFromId?: string } = {}) {
  const messages = ref(initial);
  const loadingOlder = ref(false);
  const olderAsked: number[] = [];
  const resolved: string[] = [];
  const shown: string[] = [];
  const located: string[] = [];
  const toggled: string[] = [];
  patch(globalThis as { ResizeObserver: unknown }, "ResizeObserver", class {
    observe() {}
    unobserve() {}
    disconnect() {}
  });
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: {
      themeMode: "light", locale: "en-US", layoutMode: "pc",
      mediaResolver: (request: FlareMediaResolveRequest) => {
        if (request.messageId) resolved.push(request.messageId);
        return request.url ?? "";
      },
    },
    slots: {
      default: () => h(MessageList as Component, {
        conversationId: "c1", currentUserId: "me", messages: messages.value,
        hasOlder: true, loadingOlder: loadingOlder.value,
        onLoadOlder: () => { olderAsked.push(messages.value.length); loadingOlder.value = true; },
        onGalleryShow: (id: string, index: number) => shown.push(`${id}#${index}`),
        availableIntents: ["locate", "toggleSelect"],
        onIntent: (intent: FlareMessageIntent) => {
          if (intent.action === "locate") located.push(intent.targetMessageId);
          if (intent.action === "toggleSelect") toggled.push(intent.messageId);
        },
        ...options,
      }),
    },
  });
  restorers.push(() => host.unmount());
  const scroller = browserScroller(host.element as HTMLElement);
  const list = host.findComponent(MessageList as Component).vm as unknown as {
    scrollToMessage(id: string, smooth?: boolean): Promise<boolean>;
  };
  return { host, messages, loadingOlder, olderAsked, resolved, shown, located, toggled, scroller, list };
}

/** Mounted rows are one unbroken run of the window, in timeline order. */
function expectOneRun(mounted: number[]) {
  expect(mounted.length).toBeGreaterThan(0);
  expect(mounted).toEqual(Array.from({ length: mounted.length }, (_, index) => mounted[0] + index));
}

describe("MessageList mounts the rows around the reader", () => {
  it(`opens a ${WINDOW_ROWS}-picture window at its newest row with a bounded run, and keeps it bounded through history`, async () => {
    const { scroller, resolved } = mountList(history(1, WINDOW_ROWS));
    await flushPromises();
    await settle();
    expect(scroller.offset).toBe(scroller.bottomOffset);
    const opened = scroller.mounted();
    expect(opened.at(-1)).toBe(WINDOW_ROWS);
    expect(opened.length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
    expectOneRun(opened);
    // The host's resolver is asked for the pictures of mounted rows only, not for all 2000.
    expect(new Set(resolved).size).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);

    let most = opened.length;
    for (let step = 0; step < 60; step += 1) {
      await scroller.readerScrollsBy(-800);
      most = Math.max(most, scroller.mounted().length);
    }
    const reading = scroller.mounted();
    // The reader went up ~200 rows: the run moved with them, and never grew past the bound.
    expect(reading[0]).toBeLessThan(WINDOW_ROWS - 150);
    expect(reading).not.toContain(WINDOW_ROWS);
    expect(most).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
    expectOneRun(reading);
    console.info(`[mounted rows] ${WINDOW_ROWS} pictures: ${opened.length} at open, at most ${most} while scrolling up 48000 px, ` +
      `${new Set(resolved).size} pictures resolved`);
  }, 30_000);

  it("keeps the row on screen where it is when the host prepends an older page, and stays bounded", async () => {
    const { scroller, list, messages, loadingOlder, olderAsked } = mountList(history(1001, 1000 + WINDOW_ROWS));
    await flushPromises();
    await settle();
    expect(await list.scrollToMessage("m1012", false)).toBe(true);
    await settle();
    // The reader scrolls up until the list asks for older history at the top of the window.
    for (let step = 0; step < 40 && !olderAsked.length; step += 1) await scroller.readerScrollsBy(-300);
    expect(olderAsked).toEqual([WINDOW_ROWS]);
    const row = Number(scroller.firstOnScreen().dataset.messageId!.slice(4));
    const top = scroller.screenTop(row);

    messages.value = [...history(951, 1000), ...messages.value];
    loadingOlder.value = false;
    await settle();
    expect(scroller.screenTop(row)).toBe(top);
    expect(scroller.mounted().length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
    expectOneRun(scroller.mounted());
    // The page is mounted as the reader goes on into it.
    for (let step = 0; step < 10; step += 1) await scroller.readerScrollsBy(-300);
    expect(scroller.mounted()[0]).toBeLessThan(1001);
    expect(scroller.mounted().length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
  }, 30_000);

  it("follows messages that arrive while the reader is at the newest row of a long window", async () => {
    const { scroller, messages } = mountList(history(1, WINDOW_ROWS));
    await flushPromises();
    await settle();
    messages.value = [...messages.value, message(WINDOW_ROWS + 1, "text")];
    await settle();
    expect(scroller.mounted().at(-1)).toBe(WINDOW_ROWS + 1);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    messages.value = [...messages.value, ...history(WINDOW_ROWS + 2, WINDOW_ROWS + 6)];
    await settle();
    expect(scroller.mounted().at(-1)).toBe(WINDOW_ROWS + 6);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    expect(scroller.mounted().length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
  }, 30_000);

  it("reserves every picture frame from the core's size up front, so a picture that loads does not move the rows", async () => {
    const { host, scroller } = mountList(history(1, WINDOW_ROWS));
    await flushPromises();
    await settle();
    const frames = host.findAll<HTMLElement>(".fm-img");
    expect(frames.length).toBe(scroller.mounted().length);
    for (const frame of frames) expect(frame.attributes("style")).toContain(`aspect-ratio: ${1200 / 900}`);
    const row = Number(scroller.firstOnScreen().dataset.messageId!.slice(4));
    const top = scroller.screenTop(row);
    const before = frames.map((frame) => frame.attributes("style"));
    for (const frame of frames) frame.find("img").element.dispatchEvent(new Event("load"));
    await flushPromises();
    await wait(4 * FRAME_MS);
    expect(host.findAll<HTMLElement>(".fm-img").map((frame) => frame.attributes("style"))).toEqual(before);
    expect(scroller.screenTop(row)).toBe(top);
  }, 30_000);

  it("jumps to a search hit, a quoted message and the unread divider outside the mounted rows", async () => {
    const { host, scroller, list, located } = mountList(history(1, WINDOW_ROWS), { unreadFromId: "srv-1200" });
    await flushPromises();
    await settle();
    expect(scroller.rowOf(500)).toBeNull();

    // A search hit.
    expect(await list.scrollToMessage("m500")).toBe(true);
    expect(scroller.rowOf(500)!.classList).toContain("message-row--locating");
    await settle();
    expect(scroller.inView(500)).toBe(true);
    expect(scroller.mounted().length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
    expectOneRun(scroller.mounted());

    // A quote naming a loaded message the list does not have mounted: the list shows it, the host is not asked.
    expect(scroller.rowOf(100)).toBeNull();
    host.findAllComponents(MessageBubble)[0].vm.$emit("locate-message", "m100");
    await flushPromises();
    await settle();
    expect(located).toEqual([]);
    expect(scroller.inView(100)).toBe(true);

    // The unread anchor: its divider is drawn right above the first unread message once that is mounted.
    expect(host.find(".flare-unread-divider").exists()).toBe(false);
    expect(await list.scrollToMessage("srv-1200")).toBe(true);
    await settle();
    expect(scroller.rowOf(1200)!.previousElementSibling?.matches(".flare-unread-divider")).toBe(true);
    expect(scroller.inView(1200)).toBe(true);
  }, 30_000);

  it("draws the date pill above each mounted message that opens a day, the first mounted one included", async () => {
    const { scroller, list } = mountList(history(1, WINDOW_ROWS));
    await flushPromises();
    await settle();
    expect(await list.scrollToMessage("m500", false)).toBe(true);
    await settle();
    const mounted = scroller.mounted();
    expect(mounted.some((n) => n % 20 === 0)).toBe(true);
    for (const n of mounted) {
      const pill = Boolean(scroller.rowOf(n)!.previousElementSibling?.matches(".flare-date-pill"));
      expect([n, pill]).toEqual([n, n % 20 === 0 || n === 1]);
    }
  }, 30_000);

  it("keeps the selection of rows that are mounted again in multi-select mode", async () => {
    const { scroller, list, toggled } = mountList(history(1, WINDOW_ROWS), { multiSelectMode: true, selectedIds: ["srv-1990"] });
    await flushPromises();
    await settle();
    expect(scroller.rowOf(1990)!.classList).toContain("message-row--selected");
    expect(await list.scrollToMessage("m500", false)).toBe(true);
    await settle();
    expect(scroller.rowOf(1990)).toBeNull();
    scroller.rowOf(500)!.click();
    expect(toggled).toEqual(["srv-500"]);
    expect(await list.scrollToMessage("m1990", false)).toBe(true);
    await settle();
    expect(scroller.rowOf(1990)!.classList).toContain("message-row--selected");
    expect(scroller.rowOf(1991)!.classList).not.toContain("message-row--selected");
    expect(scroller.mounted().length).toBeLessThanOrEqual(MAX_MOUNTED_ROWS);
  }, 30_000);

  it("counts messages that arrive under a reader far up, and the key takes them to the newest", async () => {
    const { host, scroller, messages } = mountList(history(1, WINDOW_ROWS));
    await flushPromises();
    await settle();
    for (let step = 0; step < 20; step += 1) await scroller.readerScrollsBy(-400);
    expect(scroller.rowOf(WINDOW_ROWS)).toBeNull();
    // From someone else: a message of the reader's own would take them to the newest by itself.
    messages.value = [...messages.value, ...[1, 2, 3].map((n) => message(WINDOW_ROWS + n, "text", "ivy"))];
    await settle();
    const key = host.find(".flare-scroll-latest");
    expect(key.find(".flare-scroll-latest__count").text()).toBe("3");
    expect(scroller.rowOf(WINDOW_ROWS + 3)).toBeNull();
    await key.trigger("click");
    await settle();
    expect(scroller.mounted().at(-1)).toBe(WINDOW_ROWS + 3);
    expect(scroller.offset).toBe(scroller.bottomOffset);
    expect(host.find(".flare-scroll-latest").exists()).toBe(false);
  }, 30_000);

  describe("keyboard and screen readers", () => {
    const focusedRow = () => Number((document.activeElement?.closest<HTMLElement>("[data-message-id]")?.dataset.messageId ?? "srv-0").slice(4));
    const press = async (key: string) => {
      document.activeElement!.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true }));
      await flushPromises();
      await nextTick();
    };

    it("reaches the window's ends with Home and End, and mounts the next message at an arrow past the run", async () => {
      const { scroller, list } = mountList(history(1, WINDOW_ROWS, "text"));
      await flushPromises();
      await settle();
      expect(await list.scrollToMessage("m1000", false)).toBe(true);
      await settle();
      scroller.rowOf(1000)!.querySelector<HTMLElement>(".message-bubble--focusable")!.focus();
      await press("End");
      expect(focusedRow()).toBe(WINDOW_ROWS);
      await press("Home");
      expect(focusedRow()).toBe(1);
      await settle();

      expect(await list.scrollToMessage("m1000", false)).toBe(true);
      await settle();
      const first = scroller.mounted()[0];
      scroller.rowOf(first)!.querySelector<HTMLElement>(".message-bubble--focusable")!.focus();
      await press("ArrowUp");
      expect(focusedRow()).toBe(first - 1);
      expectOneRun(scroller.mounted());
    }, 30_000);

    it("moves focus to a row on screen before the focused row is dropped, and keeps one message in the Tab sequence", async () => {
      const { scroller } = mountList(history(1, WINDOW_ROWS));
      await flushPromises();
      await settle();
      scroller.rowOf(WINDOW_ROWS)!.querySelector<HTMLElement>(".message-bubble--focusable")!.focus();
      expect(focusedRow()).toBe(WINDOW_ROWS);
      for (let step = 0; step < 20; step += 1) await scroller.readerScrollsBy(-400);
      expect(scroller.rowOf(WINDOW_ROWS)).toBeNull();
      // Still on a message of the timeline, never on the page's body.
      expect(document.activeElement?.matches(".message-bubble--focusable")).toBe(true);
      expect(scroller.mounted()).toContain(focusedRow());
      const tabStops = Array.from(document.querySelectorAll(".message-list [tabindex='0'].message-bubble--focusable"));
      expect(tabStops).toEqual([document.activeElement]);
    }, 30_000);
  });

  it("announces only messages that arrive from others, never the rows it mounts as the reader scrolls or jumps", async () => {
    const { host, scroller, list, messages } = mountList(history(1001, 1000 + WINDOW_ROWS));
    await flushPromises();
    await settle();
    // The log does not announce what is added to it; the arrival region says what is news.
    expect(host.get('[role="log"]').attributes("aria-live")).toBe("off");
    const arrival = host.get("[data-arrival-announcement]");
    expect(arrival.attributes()).toMatchObject({ role: "status", "aria-live": "polite" });

    // Rows mounted above the reader as they scroll up, a run mounted around a jump, and an older page read in.
    const opened = scroller.mounted()[0];
    for (let step = 0; step < 20; step += 1) await scroller.readerScrollsBy(-800);
    expect(scroller.mounted()[0]).toBeLessThan(opened);
    expect(await list.scrollToMessage("m1100", false)).toBe(true);
    await settle();
    expect(scroller.rowOf(1100)!.closest('[role="log"]')!.getAttribute("aria-live")).toBe("off");
    messages.value = [...history(951, 1000), ...messages.value];
    await settle();
    expect(arrival.text()).toBe("");

    // The reader's own message is not news; one from someone else is, and several are counted.
    messages.value = [...messages.value, message(3001, "text", "me")];
    await settle();
    expect(arrival.text()).toBe("");
    messages.value = [...messages.value, message(3002, "text", "ivy")];
    await settle();
    expect(arrival.text()).toBe("ivy: message 3002");
    messages.value = [...messages.value, ...[3003, 3004, 3005].map((n) => message(n, "text", "ivy"))];
    await settle();
    expect(arrival.text()).toBe("3 new");
  }, 30_000);

  it("pages the gallery to pictures whose rows are not mounted and tells the host each one", async () => {
    const { host, scroller, shown, resolved } = mountList(history(1, 200));
    await flushPromises();
    await settle();
    await host.find('[data-message-id="srv-200"] .fm-img').trigger("click");
    await flushPromises();
    const previous = () => document.body.querySelector<HTMLButtonElement>("button[aria-label='Previous image']")!;
    for (let step = 0; step < 60; step += 1) {
      previous().click();
      await flushPromises();
    }
    expect(shown[0]).toBe("srv-200#0");
    expect(shown.at(-1)).toBe("srv-140#0");
    expect(shown).toHaveLength(61);
    expect(scroller.rowOf(140)).toBeNull();
    // The preview resolves the picture on screen itself when its body is not drawn.
    expect(resolved).toContain("srv-140");
  }, 30_000);
});
