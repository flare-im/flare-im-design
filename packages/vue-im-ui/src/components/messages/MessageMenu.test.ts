// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, ref } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageActionSheet from "./MessageActionSheet.vue";
import MessageMenu from "./MessageMenu.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import MessageBubble from "./MessageBubble.vue";

const message: MessageLike = {
  serverId: "server-1", clientMsgId: "client-1", senderId: "ivy", senderDisplayName: "Ivy",
  conversationSeq: 1, createdAt: 1_736_922_600_000, clientCreatedAt: 1_736_922_600_000, messageType: 1,
  content: { contentType: "text", text: "Ship it" }, status: "read", isRecalled: false, isRead: true,
  timelineKey: "server:server-1", timelineSortTs: 1, attributes: {},
};

function mountMenu(listeners: Record<string, (...args: unknown[]) => void>) {
  const host = mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: {
      default: () => h(MessageMenu, {
        message, currentUserId: "me", presentation: "dropdown",
        actions: [{ id: "translate", label: "Translate", icon: "language" }],
        ...listeners,
      }, { default: () => h("div", "bubble") }),
    },
  });
  return host;
}

/** The dropdown mounts on first open. */
async function openDropdown(host: ReturnType<typeof mountMenu>) {
  expect(host.findComponent(FlareActionMenu).exists()).toBe(false);
  (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
  await flushPromises();
  return host.findComponent(FlareActionMenu);
}

afterEach(() => vi.unstubAllGlobals());

describe("MessageMenu dropdown", () => {
  it("dispatches the picked built-in and host actions", async () => {
    const calls: unknown[][] = [];
    const host = mountMenu({
      onForward: (...args) => calls.push(["forward", ...args]),
      onAction: (...args) => calls.push(["action", ...args]),
    });
    const dropdown = await openDropdown(host);
    dropdown.vm.$emit("select", "forward");
    dropdown.vm.$emit("select", "action:translate");
    expect(calls).toEqual([["forward", "server-1"], ["action", "translate", "server-1"]]);
    host.unmount();
  });

  it("dispatches picks from the phone action sheet too", async () => {
    const calls: unknown[][] = [];
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
      slots: {
        default: () => h(MessageMenu, {
          message, currentUserId: "me", presentation: "bottomSheet",
          onRecall: (...args: unknown[]) => calls.push(["recall", ...args]),
        }, { default: () => h("div", "bubble") }),
      },
      attachTo: document.body,
    });
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    host.findComponent(MessageActionSheet).vm.$emit("action", "recall");
    expect(calls).toEqual([["recall", "server-1"]]);
    host.unmount();
  });

  it("opens only the body for partial selection and clears it on copy revocation", async () => {
    const allowed = ref(true);
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: { default: () => h(MessageMenu, {
        message: { ...message, content: { contentType: "text", text: "Keep [smile]" } },
        currentUserId: "me", presentation: "dropdown", menuConfig: { availability: () => ({ canCopy: allowed.value }) },
      }, { default: () => h("div", "bubble") }) },
    });
    const dropdown = await openDropdown(host);
    dropdown.vm.$emit("select", "selectText");
    await flushPromises();
    expect(document.querySelector(".fm-text__plain")?.textContent).toBe("Keep [smile]");
    allowed.value = false;
    await flushPromises();
    expect(document.querySelector(".fm-text__plain")).toBeNull();
    host.unmount();
  });

  it("copies the text and reports whether the clipboard took it", async () => {
    const writeText = vi.fn().mockResolvedValueOnce(undefined).mockRejectedValueOnce(new Error("denied"));
    vi.stubGlobal("navigator", { clipboard: { writeText } });
    const copies: unknown[][] = [];
    const host = mountMenu({ onCopy: (...args) => copies.push(args) });
    const dropdown = await openDropdown(host);
    dropdown.vm.$emit("select", "copy");
    await flushPromises();
    dropdown.vm.$emit("select", "copy");
    await flushPromises();
    expect(writeText).toHaveBeenCalledWith("Ship it");
    expect(copies).toEqual([["server-1", true], ["server-1", false]]);
    host.unmount();
  });
});

describe("MessageMenu pointer menu and long-press sheet (P5-2, P5-3)", () => {
  it("is messageContextMenuWidth wide and its 表情回应 › row opens the picker in place; Esc goes back to the menu", async () => {
    const reactions: unknown[][] = [];
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: {
        default: () => h(MessageMenu, {
          message, currentUserId: "me", presentation: "dropdown",
          menuConfig: { actions: { react: true } },
          onForward: () => {},
          onReact: (...args: unknown[]) => reactions.push(args),
        }, { default: () => h("div", "bubble") }),
      },
      attachTo: document.body,
    });
    const dropdown = await openDropdown(host);
    expect(dropdown.props("width")).toBe("var(--flare-size-component-message-context-menu-width)");
    const items = dropdown.props("items") as Array<{ id: string; submenu?: boolean; group?: string }>;
    const row = items.find((item) => item.id === "reactions");
    expect(row).toMatchObject({ submenu: true, group: "quick" });
    expect(items.indexOf(row!)).toBe(items.filter((item) => item.group === "quick").length - 1);
    dropdown.vm.$emit("select", "reactions");
    await flushPromises();
    expect(dropdown.props("open")).toBe(false);
    const picker = document.querySelector<HTMLElement>("[data-message-reaction-picker]");
    expect(picker).not.toBeNull();
    picker!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    await flushPromises();
    expect(host.findComponent(FlareActionMenu).props("open")).toBe(true);
    host.unmount();
  });

  it("draws the long-press sheet in the message variant of the bottom sheet, capped at the 72% token", async () => {
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
      slots: {
        default: () => h(MessageMenu, { message, currentUserId: "me", presentation: "bottomSheet", onForward: () => {} },
          { default: () => h("div", "bubble") }),
      },
      attachTo: document.body,
    });
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    const sheet = host.findComponent({ name: "FlareBottomSheet" });
    expect(sheet.props("variant")).toBe("message");
    expect(sheet.props("maxHeight")).toContain("--flare-size-component-message-sheet-max-height-ratio");
    expect(host.findComponent(MessageActionSheet).props("showGrabber")).toBe(false);
    expect(document.querySelector(".flare-sheet--message .flare-sheet__scroll .msg-ctx-sheet")).not.toBeNull();
    host.unmount();
  });
});

describe("MessageActionSheet sections (P5-2)", () => {
  const item = (key: string, extra: Record<string, unknown> = {}) => ({ key, label: key, ...extra });
  function mountSheet(model: Record<string, unknown>, extra: Record<string, unknown> = {}) {
    return mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "zh-CN", layoutMode: "h5" },
      slots: { default: () => h(MessageActionSheet, { model: model as never, showGrabber: false, ...extra }) },
    });
  }

  it("draws six reactions, the quick row, the neutral list and the red danger section in order", () => {
    const host = mountSheet({
      showReactions: true,
      quick: [item("reply"), item("resend", { disabled: true, disabledReason: "离线，暂不可发送" })],
      list: [item("copy")],
      danger: [item("deleteSelf", { danger: true })],
    }, { selectedReaction: "👍" });
    expect(host.findAll(".msg-ctx-sheet__reaction-btn")).toHaveLength(6);
    expect(host.findAll(".msg-ctx-sheet__reaction-btn.is-selected")).toHaveLength(1);
    const quick = host.get(".msg-ctx-sheet__quick");
    expect(quick.attributes("style")).toContain("--msg-ctx-quick-columns: 2");
    expect(quick.findAll("button")[1].attributes("disabled")).toBeDefined();
    expect(quick.text()).toContain("离线，暂不可发送");
    const sections = host.findAll(".msg-ctx-sheet__list");
    expect(sections.map((section) => section.findAll("button").map((b) => b.text()))).toEqual([["copy"], ["deleteSelf"]]);
    expect(sections[1].get("button").classes()).toContain("msg-ctx-sheet__list-row--danger");
    host.unmount();
  });

  it("centres a single quick action and leaves out empty sections", () => {
    const host = mountSheet({ showReactions: false, quick: [item("reply")], list: [], danger: [] });
    expect(host.get(".msg-ctx-sheet__quick").attributes("style")).toContain("--msg-ctx-quick-columns: 1");
    expect(host.find(".msg-ctx-sheet__reactions").exists()).toBe(false);
    expect(host.findAll(".msg-ctx-sheet__list").every((section) => section.attributes("style")?.includes("display: none"))).toBe(true);
    host.unmount();
  });
});

describe("the pointer's hover toolbar below the desktop width (P5-3)", () => {
  afterEach(() => Object.defineProperty(window, "innerWidth", { configurable: true, writable: true, value: 1024 }));

  function mountBubble(width: number, pointer: "fine" | "coarse") {
    Object.defineProperty(window, "innerWidth", { configurable: true, writable: true, value: width });
    return mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "auto", platform: { capabilities: { pointer } } },
      slots: {
        default: () => h(MessageBubble, {
          message, currentUserId: "me", self: false,
          menuConfig: { actions: { react: true } },
          onReply: () => {}, onForward: () => {}, onReact: () => {},
        }),
      },
    });
  }

  it("keeps only 「…」 on a tablet with a pointer, whose menu then carries reply too", () => {
    const host = mountBubble(700, "fine");
    const bar = host.get(".im-floating-bar");
    expect(bar.findAll("button").map((button) => button.attributes("aria-label"))).toEqual(["More"]);
    host.unmount();
  });

  it("shows ☺ ↩ … on the desktop and no toolbar on a touch tablet", () => {
    const desktop = mountBubble(1200, "fine");
    expect(desktop.get(".im-floating-bar").findAll("button")).toHaveLength(3);
    desktop.unmount();
    const touch = mountBubble(700, "coarse");
    expect(touch.find(".im-floating-bar").exists()).toBe(false);
    touch.unmount();
  });
});
