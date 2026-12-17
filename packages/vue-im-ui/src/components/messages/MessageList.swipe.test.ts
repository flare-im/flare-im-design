// @vitest-environment happy-dom
import type { FlareMessageIntent } from "../../shared/contracts/message-intent";
import { flushPromises, mount } from "@vue/test-utils";
import { h, ref, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import EnhancedComposer from "../composer/EnhancedComposer.vue";
import MessageBubble from "./MessageBubble.vue";
import MessageList from "./MessageList.vue";

// Swipe to reply (spec/swipe-reply-vectors.json), as Flutter's onSwipeReply: a touch drag of a row towards the
// trailing edge follows the finger, and letting go past 56 raises `swipeReply` with the row's id. Only while the host
// listens, never for a notice, and never while selecting.
function message(id: string, minute: number, extra: Partial<MessageLike> = {}): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: { contentType: "text", text: `Message ${id}` }, status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {}, ...extra,
  };
}

const rows = [message("1", 0), message("2", 1, { isRecalled: true })];
const mounted: Array<{ unmount(): void }> = [];
afterEach(() => {
  mounted.splice(0).forEach((wrapper) => wrapper.unmount());
  document.body.innerHTML = "";
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

function mountList(props: Record<string, unknown>, richMode?: boolean) {
  const host = mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
    slots: { default: () => [
      h(MessageList as Component, { currentUserId: "me", hasOlder: false, messages: rows, ...props }),
      richMode == null ? null : h(EnhancedComposer, { richMode }),
    ] },
    attachTo: document.body,
  });
  mounted.push(host);
  return host;
}

function touch(target: Element, type: string, x: number, y: number): boolean {
  const point = { identifier: 1, target, clientX: x, clientY: y, pageX: x, pageY: y, screenX: x, screenY: y };
  const event = new Event(type, { bubbles: true, cancelable: true }) as Event & Record<string, unknown>;
  const list = type === "touchend" || type === "touchcancel" ? [] : [point];
  Object.defineProperty(event, "touches", { value: list });
  Object.defineProperty(event, "changedTouches", { value: [point] });
  return target.dispatchEvent(event);
}

function swipe(target: Element, dx: number, dy = 0, end = "touchend"): void {
  target.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true, pointerType: "touch" }));
  touch(target, "touchstart", 100, 300);
  touch(target, "touchmove", 100 + dx / 2, 300 + dy / 2);
  touch(target, "touchmove", 100 + dx, 300 + dy);
  touch(target, end, 100 + dx, 300 + dy);
}

const row = (host: ReturnType<typeof mountList>, id: string) => host.get(`.message-row[data-message-id="${id}"]`);

describe("MessageList touch keyboard", () => {
  it.each([false, true])("dismisses the phone editor only on a vertical drag (richMode %s)", async richMode => {
    vi.stubGlobal("innerWidth", 390);
    const onSwipeReply = vi.fn();
    const host = mountList(richMode ? { availableIntents: ["swipeReply"], onIntent: onSwipeReply } : {}, richMode);
    await flushPromises();
    const editor = host.get<HTMLElement>(richMode ? "[contenteditable='true']" : "textarea").element;
    const list = row(host, "server-1").get(".message-bubble").element;
    editor.focus();
    swipe(list, 0, 10);
    expect(document.activeElement).toBe(editor);
    swipe(list, 82, 15);
    expect(onSwipeReply).toHaveBeenCalledTimes(richMode ? 1 : 0);
    expect(document.activeElement).toBe(editor);
    swipe(list, 0, 50);
    expect(document.activeElement).not.toBe(editor);

    editor.focus();
    list.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true, pointerType: "touch" }));
    touch(list, "touchstart", 100, 300);
    touch(list, "touchend", 100, 300);
    list.dispatchEvent(new PointerEvent("click", { bubbles: true, pointerType: "touch" }));
    expect(document.activeElement).not.toBe(editor);

    const search = document.body.appendChild(document.createElement("input"));
    search.focus();
    swipe(list, 0, 50);
    expect(document.activeElement).toBe(search);

    vi.stubGlobal("innerWidth", 1024);
    window.dispatchEvent(new Event("resize"));
    editor.focus();
    swipe(list, 0, 50);
    expect(document.activeElement).toBe(editor);
  });
});

describe("MessageList long press", () => {
  beforeEach(() => {
    vi.stubGlobal("innerWidth", 390);
    vi.useFakeTimers();
  });

  it("does not transfer a hold to another identity in the same bubble", async () => {
    const user = ref("me");
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
      slots: { default: () => h(MessageBubble, { message: rows[0]!, currentUserId: user.value, self: false, onPin: vi.fn() }) },
      attachTo: document.body,
    });
    mounted.push(host);
    await flushPromises();
    const bubble = host.get(".message-bubble").element;
    touch(bubble, "touchstart", 171, 600);
    user.value = "other";
    await vi.advanceTimersByTimeAsync(550);
    expect(document.querySelector(".flare-sheet-scrim--message")).toBeNull();
  });

  it.each(["scroll", "blur", "multitouch", "touchcancel", "touchmove"])("clears press feedback and aborts on %s", async cause => {
    const host = mountList({ availableIntents: ["pin"], onIntent: vi.fn() });
    await flushPromises();
    const bubble = row(host, "server-1").get(".message-bubble").element;
    touch(bubble, "touchstart", 171, 600);
    expect.soft(bubble.hasAttribute("data-pressed")).toBe(true);
    if (cause === "scroll") bubble.parentElement!.dispatchEvent(new Event("scroll"));
    else if (cause === "blur") window.dispatchEvent(new Event("blur"));
    else if (cause === "multitouch") {
      const start = new Event("touchstart", { bubbles: true });
      Object.defineProperty(start, "touches", { value: [{ identifier: 1 }, { identifier: 2 }] });
      bubble.dispatchEvent(start);
    } else touch(bubble, cause, 171, 620);
    expect(bubble.hasAttribute("data-pressed")).toBe(false);
    await vi.advanceTimersByTimeAsync(550);
    expect(document.querySelector(".flare-sheet-scrim--message")).toBeNull();
  });

  it.each(["pin", "backdrop"])("keeps the sheet open on release over %s until the next tap", async (over) => {
    const onPin = vi.fn();
    const host = mountList({ availableIntents: ["pin"], onIntent: onPin });
    await flushPromises();
    const bubble = row(host, "server-1").get(".message-bubble").element;
    const y = over === "pin" ? 700 : 121;
    const pointer = { bubbles: true, pointerType: "touch", clientX: 171, clientY: y };
    bubble.dispatchEvent(new PointerEvent("pointerdown", pointer));
    touch(bubble, "touchstart", 171, y);
    await vi.advanceTimersByTimeAsync(550);

    const pin = document.querySelector<HTMLButtonElement>(".msg-ctx-sheet__list-row")!;
    const target = over === "pin" ? pin : document.querySelector<HTMLElement>(".flare-sheet-scrim--message")!;
    target.dispatchEvent(new PointerEvent("pointerup", pointer));
    // Touchend keeps its original target. A browser hit-tests again for the click unless touchend was cancelled.
    if (touch(bubble, "touchend", 171, y)) target.click();
    await host.vm.$nextTick();
    expect(onPin).not.toHaveBeenCalled();
    expect(pin.isConnected).toBe(true);

    touch(pin, "touchstart", 171, 700);
    if (touch(pin, "touchend", 171, 700)) pin.click();
    expect(onPin).toHaveBeenCalledOnce();
  });

  it("only cancels a completed hold, even if the finger moves slightly after it fires", async () => {
    const host = mountList({ availableIntents: ["pin"], onIntent: vi.fn() });
    await flushPromises();
    const bubble = row(host, "server-1").get(".message-bubble").element;
    touch(bubble, "touchstart", 171, 700);
    expect(touch(bubble, "touchend", 171, 700)).toBe(true);
    touch(bubble, "touchstart", 171, 700);
    await vi.advanceTimersByTimeAsync(550);
    touch(bubble, "touchmove", 172, 700);
    expect(touch(bubble, "touchend", 172, 700)).toBe(false);
  });
});

describe("MessageList swipe to reply", () => {
  it("replies to a row dragged past the arming distance", async () => {
    const replies: string[] = [];
    const host = mountList({ availableIntents: ["swipeReply"], onIntent: ({ messageId }: FlareMessageIntent) => replies.push(messageId) });
    await flushPromises();
    const bubble = row(host, "server-1").get(".message-bubble").element;
    touch(bubble, "touchstart", 100, 300);
    touch(bubble, "touchmove", 196, 300);
    await flushPromises();
    // The row follows the finger with resistance past 56 (96 → 70), and the glyph is drawn in full.
    expect((row(host, "server-1").element as HTMLElement).style.transform).toBe("translateX(70px)");
    expect(host.get("[data-swipe-reply-affordance]").attributes("style")).toContain("opacity: 1");
    touch(bubble, "touchend", 196, 300);
    await flushPromises();
    expect(replies).toEqual(["server-1"]);
    expect((row(host, "server-1").element as HTMLElement).style.transform).toBe("");
    expect(host.find("[data-swipe-reply-affordance]").exists()).toBe(false);
  });

  it("does nothing for a short drag, a trailing drag, a mostly vertical drag or a cancelled touch", async () => {
    const replies: string[] = [];
    const host = mountList({ availableIntents: ["swipeReply"], onIntent: ({ messageId }: FlareMessageIntent) => replies.push(messageId) });
    await flushPromises();
    const bubble = row(host, "server-1").get(".message-bubble").element;
    swipe(bubble, 40);
    swipe(bubble, -90);
    swipe(bubble, 60, 50);
    swipe(bubble, 90, 0, "touchcancel");
    await flushPromises();
    expect(replies).toEqual([]);
  });

  it("leaves notices, selection and hosts without the listener alone", async () => {
    const replies: string[] = [];
    const host = mountList({ availableIntents: ["swipeReply"], onIntent: ({ messageId }: FlareMessageIntent) => replies.push(messageId) });
    await flushPromises();
    swipe(row(host, "server-2").element, 90);
    const selecting = mountList({ multiSelectMode: true, availableIntents: ["swipeReply"], onIntent: ({ messageId }: FlareMessageIntent) => replies.push(`selecting ${messageId}`) });
    await flushPromises();
    swipe(row(selecting, "server-1").element, 90);
    await flushPromises();
    expect(replies).toEqual([]);

    const plain = mountList({});
    await flushPromises();
    swipe(row(plain, "server-1").get(".message-bubble").element, 90);
    expect((row(plain, "server-1").element as HTMLElement).style.transform).toBe("");
    expect(plain.find(".message-list--swipe-reply").exists()).toBe(false);
    expect(host.find(".message-list--swipe-reply").exists()).toBe(true);
  });

  it("offers Reply in the menu through the swipe intent when only the swipe is taken", async () => {
    const replies: string[] = [];
    const host = mountList({ availableIntents: ["swipeReply"], onIntent: ({ messageId }: FlareMessageIntent) => replies.push(messageId) });
    await flushPromises();
    const bubble = host.findComponent(MessageBubble);
    expect(bubble.props("menuConfig")?.actions).toMatchObject({ reply: true });
    bubble.vm.$emit("reply", "server-1");
    expect(replies).toEqual(["server-1"]);

    const both: string[] = [];
    const withReply = mountList({ availableIntents: ["swipeReply", "reply"], onIntent: (intent: FlareMessageIntent) => both.push(intent.action === "reply" ? "reply" : "swipe") });
    await flushPromises();
    withReply.findComponent(MessageBubble).vm.$emit("reply", "server-1");
    expect(both).toEqual(["reply"]);
  });
});
