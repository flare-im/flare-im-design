// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount } from "@vue/test-utils";
import { h, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageList from "./MessageList.vue";

/**
 * The mark a located row wears. Vue is the reference implementation, so the numbers in its stylesheet
 * are the numbers in `spec/locate-highlight-vectors.json` that the three native kits draw from — this
 * file is what keeps the two in step, because a CSS animation cannot be asserted from a unit test.
 */
const tableFile = resolve(__dirname, "../../../../../spec/locate-highlight-vectors.json");
const css = readFileSync(
  resolve(__dirname, "../../design-system/styles/chat/message-bubble.css"),
  "utf8",
);
const table = JSON.parse(readFileSync(tableFile, "utf8")) as {
  durationMs: number;
  reducedMotionStop: { alpha: number; spread: number };
  stops: { atMs: number; alpha: number; spread: number }[];
};

function message(id: string, senderId: string, minute: number): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId, senderDisplayName: senderId,
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: { contentType: "text", text: `message ${id}` }, status: "read",
    isRecalled: false, isRead: true, timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {},
  };
}

function mountList(messages = [message("1", "ivy", 0), message("2", "me", 1), message("3", "ivy", 2)]) {
  const host = mount(FlareUiProvider, {
    // Attached, because moving the reading cursor is only observable on a document: a detached element
    // takes no focus, and `document.activeElement` would stay on the body whatever the list did.
    attachTo: document.body,
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageList as Component, { currentUserId: "me", hasOlder: false, messages }) },
  });
  const list = host.findComponent(MessageList as Component);
  return { host, api: list.vm as unknown as { readingPosition(): { messageId: string; offset: number } | undefined; scrollToMessage(id: string, smooth?: boolean, offset?: number): Promise<boolean> } };
}

const marked = (host: ReturnType<typeof mountList>["host"]) =>
  host.findAll(".message-row--locating").map((row) => row.attributes("data-message-id"));

describe("the mark a located row wears", () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it("only scrolls, marks and announces the last concurrent locate", async () => {
    const { host, api } = mountList();
    const old = host.get('[data-message-id="server-1"]').element;
    const move = vi.spyOn(old, "scrollIntoView");
    const first = api.scrollToMessage("server-1");
    const second = api.scrollToMessage("server-2");
    expect(await Promise.all([first, second])).toEqual([false, true]);
    expect(move).not.toHaveBeenCalled();
    expect(marked(host)).toEqual(["server-2"]);
    expect(host.get(".message-list__locate-announcement").text()).toContain("message 2");
    host.unmount();
  });

  it("lets reader movement take over an unfinished restore", async () => {
    const { host, api } = mountList();
    const pending = api.scrollToMessage("server-2", false, -45);
    const root = host.get(".message-list").element;
    root.dispatchEvent(new Event("wheel"));
    expect(await pending).toBe(false);
    expect(root.scrollTop).toBe(0);
    expect(marked(host)).toHaveLength(0);
    host.unmount();
  });

  it("keeps a repeated locate marked for its own complete lifetime", async () => {
    const { host, api } = mountList();
    await api.scrollToMessage("server-2");
    await vi.advanceTimersByTimeAsync(700);
    await api.scrollToMessage("server-2");
    await vi.advanceTimersByTimeAsync(table.durationMs - 1);
    expect(marked(host)).toEqual(["server-2"]);
    await vi.advanceTimersByTimeAsync(1);
    expect(marked(host)).toEqual([]);
    host.unmount();
  });

  it("does not launch browser smooth scrolling under reduced motion", async () => {
    const media = window.matchMedia("(prefers-reduced-motion: reduce)");
    vi.spyOn(media, "matches", "get").mockReturnValue(true);
    const preference = vi.spyOn(window, "matchMedia").mockReturnValue(media);
    const { host, api } = mountList();
    const row = host.get('[data-message-id="server-2"]').element;
    const scroll = vi.spyOn(row, "scrollIntoView");
    try {
      expect(await api.scrollToMessage("server-2")).toBe(true);
      expect(scroll).toHaveBeenCalledWith({ block: "center", behavior: "instant" });
      expect(marked(host)).toEqual(["server-2"]);
    } finally {
      host.unmount();
      preference.mockRestore();
    }
  });

  it("commits the target once and lets the reader interrupt the last visual segment", async () => {
    const { host, api } = mountList();
    const root = host.get(".message-list").element;
    const content = host.get(".message-list-content").element as HTMLElement;
    const row = host.get('[data-message-id="server-3"]').element;
    Object.defineProperty(root, "clientHeight", { value: 400 });
    content.style.setProperty("--flare-transition-slow", "260ms ease-out");
    const scroll = vi.spyOn(row, "scrollIntoView").mockImplementation(() => { root.scrollTop = 82; });
    const cancel = vi.fn();
    const animate = vi.fn(() => ({ addEventListener: vi.fn(), cancel }));
    Object.assign(content, { animate });
    expect(await api.scrollToMessage("server-3")).toBe(true);
    expect(root.scrollTop).toBe(82);
    expect(animate).toHaveBeenCalledWith([{ translate: "0 82px" }, {}], { duration: 260, easing: "ease-out" });
    root.dispatchEvent(new Event("wheel"));
    expect(cancel).toHaveBeenCalledOnce();
    await vi.advanceTimersByTimeAsync(900);
    expect(scroll).toHaveBeenCalledOnce();
    expect(root.scrollTop).toBe(82);
    host.unmount();
  });

  it("P187 restores the first visible row to its prior offset", async () => {
    const { host, api } = mountList();
    const root = host.get(".message-list").element;
    const row = host.get(".message-row[data-message-id]").element;
    vi.spyOn(root, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 40, 400, 400));
    const bounds = vi.spyOn(row, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 25, 400, 70));
    const position = api.readingPosition()!;
    expect(position).toMatchObject({ offset: -15 });
    bounds.mockReturnValue(new DOMRect(0, 145, 400, 70));
    expect(await api.scrollToMessage(position.messageId, false, position.offset)).toBe(true);
    expect(root.scrollTop).toBe(120);
    host.unmount();
  });

  it("shows one confirmed row after a foreign client collision between pending and ACK", () => {
    const pending = {...message("pending", "me", 0), serverId: "shared", clientMsgId: "shared", conversationId: "c", timelineKey: "client:shared", localState: {isLocal: true, sending: true}};
    const foreign = {...message("foreign", "ivy", 1), clientMsgId: "shared", conversationId: "c"};
    const ack = {...message("ack", "me", 2), clientMsgId: "shared", conversationId: "c"};
    const {host} = mountList([pending, foreign, ack]);
    const ids = host.findAll(".message-row[data-message-id]").map(row => row.attributes("data-message-id"));
    expect(ids.sort()).toEqual(["server-ack", "server-foreign"]);
    host.unmount();
  });

  it("prefers canonical targets over client aliases and refuses ambiguous aliases", async () => {
    const rows = [
      {...message("alias", "ivy", 1), clientMsgId: "server-target"},
      {...message("target", "me", 2), clientMsgId: "shared"},
      {...message("third", "ivy", 3), clientMsgId: "shared"},
    ];
    const {host, api} = mountList(rows);
    expect(await api.scrollToMessage("server-target", false)).toBe(true);
    expect(marked(host)).toEqual(["server-target"]);
    expect(await api.scrollToMessage("shared", false)).toBe(false);
    expect(await api.scrollToMessage("server:server-third", false)).toBe(true);
    expect(marked(host)).toEqual(["server-third"]);
    host.unmount();
  });

  it("marks the row the list jumped to, and drops the mark when the window is over", async () => {
    const { host, api } = mountList();
    expect(marked(host)).toEqual([]);

    expect(await api.scrollToMessage("server-2", false)).toBe(true);
    expect(marked(host)).toHaveLength(1);

    vi.advanceTimersByTime(table.durationMs - 1);
    expect(marked(host)).toHaveLength(1);
    vi.advanceTimersByTime(1);
    expect(marked(host)).toEqual([]);
    host.unmount();
  });

  it("marks one row at a time: a second jump inside the window clears the first", async () => {
    const { host, api } = mountList();
    await api.scrollToMessage("server-2", false);
    const first = marked(host);
    vi.advanceTimersByTime(400);

    await api.scrollToMessage("server-3", false);
    const second = marked(host);
    // Two marked rows would say the jump landed twice.
    expect(second).toHaveLength(1);
    expect(second).not.toEqual(first);

    // The first row's own timer must not take the second row's mark with it.
    vi.advanceTimersByTime(table.durationMs - 400);
    expect(marked(host)).toEqual(second);
    vi.advanceTimersByTime(400);
    expect(marked(host)).toEqual([]);
    host.unmount();
  });

  it("tells a screen reader which row the jump landed on", async () => {
    const { host, api } = mountList();
    const live = host.get(".message-list__locate-announcement");
    expect(live.attributes("aria-live")).toBe("polite");
    expect(live.text()).toBe("");

    await api.scrollToMessage("server-2", false);
    // The announcement is written on the next tick, so a repeat of the same sentence is not swallowed.
    await vi.advanceTimersByTimeAsync(0);
    await host.vm.$nextTick();
    // The same one line a reply strip would show, named by its sender: the ring says this to everyone
    // who can see it.
    expect(live.text()).toBe("Jumped to me's message: message 2");
    host.unmount();
  });

  it("takes the reading cursor to the row it landed on", async () => {
    const { host, api } = mountList();
    expect(document.activeElement?.className ?? "").not.toContain("message-bubble--focusable");

    await api.scrollToMessage("server-2", false);
    await vi.advanceTimersByTimeAsync(0);
    await host.vm.$nextTick();

    // The row itself now reads under the cursor — the ring says the same thing to everyone who can see it.
    const focused = document.activeElement as HTMLElement | null;
    expect(focused?.classList.contains("message-bubble--focusable")).toBe(true);
    expect(focused?.closest("[data-message-id]")?.getAttribute("data-message-id")).toBe("server-2");
    host.unmount();
  });

  it("draws the window and the three stops the shared table declares", () => {
    const rule = /\.message-row--locating \.message-bubble \{\s*animation: im-message-locate-pulse (\d+)ms (\w+);/.exec(css);
    expect(rule, "the locating rule is gone from the stylesheet").not.toBeNull();
    expect(Number(rule![1])).toBe(table.durationMs);
    // Linear, because an easing curve is not reproducible in three other animation systems.
    expect(rule![2]).toBe("linear");

    const frames = /@keyframes im-message-locate-pulse \{([\s\S]*?)\n\}/.exec(css);
    expect(frames, "the keyframes are gone from the stylesheet").not.toBeNull();
    const stops = [...frames![1].matchAll(
      /([\d.]+)% \{\s*box-shadow:\s*0 0 0 (\d+)px color-mix\(in srgb, var\(--flare-color-primary\) (\d+)%/g,
    )].map(([, at, spread, alpha]) => ({
      atMs: Math.round((Number(at) / 100) * table.durationMs),
      alpha: Number(alpha) / 100,
      spread: Number(spread),
    }));
    expect(stops).toEqual(table.stops);
  });

  it("holds the mark still for a reader who asked for less motion, rather than dropping it", () => {
    // The global rule in accessibility.css collapses every animation to 0.01ms, so an animated-only
    // mark is no mark at all under Reduce Motion.
    const reduced = /@media \(prefers-reduced-motion: reduce\) \{\s*\.message-row--locating \.message-bubble \{([\s\S]*?)\n  \}/.exec(css);
    expect(reduced, "Reduce Motion drops the mark entirely").not.toBeNull();
    expect(reduced![1]).toContain("animation: none");
    const held = /0 0 0 (\d+)px color-mix\(in srgb, var\(--flare-color-primary\) (\d+)%/.exec(reduced![1]);
    expect(held).not.toBeNull();
    expect({ spread: Number(held![1]), alpha: Number(held![2]) / 100 }).toEqual(table.reducedMotionStop);
  });
});
