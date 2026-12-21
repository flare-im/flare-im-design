// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { h, ref } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { defaultMessageLifecycle } from "../../shared/contracts/message-lifecycle";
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
    attachTo: document.body,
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
  it("fades only the bar, and tints live controls without delaying press feedback", () => {
    const css = (file: string) => readFileSync(resolve(__dirname, "../../design-system/styles/chat/" + file), "utf8");
    const menu = css("message-menu.css");
    expect.soft(menu).toContain("transition: opacity var(--flare-component-motion-fast)");
    expect.soft(menu).not.toContain("transform var(--flare-component-motion-fast)");
    expect.soft(menu).toContain(".message-bubble[data-pressed]");
    const sheet = css("message-context-sheet.css");
    expect.soft(sheet).toContain(".msg-ctx-sheet button:active:not(:disabled)");
    expect.soft(sheet).toContain("background-color var(--flare-component-motion-fast)");
  });

  it.each(["account", "conversation", "server", "recalled", "suppressed", "blur"])("retires the menu on %s and cannot reopen stale actions", async change => {
    const current = ref(message);
    const user = ref("me");
    const suppressed = ref(false);
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: { default: () => h(MessageMenu, {
        message: current.value, currentUserId: user.value, presentation: "dropdown", suppressMenu: suppressed.value,
      }, { default: () => h("div", "bubble") }) },
    });
    await openDropdown(host);
    if (change === "account") user.value = "other";
    if (change === "conversation") current.value = { ...message, conversationId: "other" };
    if (change === "server") current.value = { ...message, serverId: "other" };
    if (change === "recalled") current.value = { ...message, isRecalled: true };
    if (change === "suppressed") suppressed.value = true;
    if (change === "blur") window.dispatchEvent(new Event("blur"));
    await flushPromises();
    suppressed.value = false;
    await flushPromises();
    const menu = host.findComponent(FlareActionMenu);
    const stale = menu.exists() && menu.props("open");
    host.unmount();
    expect(stale).toBe(false);
  });

  it("cannot dispatch a revoked action or issue two commands during sheet dismissal", async () => {
    const allowed = ref(true);
    const onForward = vi.fn();
    const onDelete = vi.fn();
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
      slots: { default: () => h(MessageMenu, {
        message, currentUserId: "me", presentation: "bottomSheet", onForward, onDelete,
        menuConfig: { availability: () => ({ canForward: allowed.value }) },
      }, { default: () => h("div", "bubble") }) },
    });
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    const sheet = host.findComponent(MessageActionSheet);
    allowed.value = false;
    sheet.vm.$emit("action", "forward");
    sheet.vm.$emit("action", "deleteSelf");
    sheet.vm.$emit("action", "deleteSelf");
    host.unmount();
    expect(onForward).not.toHaveBeenCalled();
    expect(onDelete).toHaveBeenCalledOnce();
  });

  it("dispatches the picked built-in and host actions", async () => {
    const calls: unknown[][] = [];
    const host = mountMenu({
      onForward: (...args) => calls.push(["forward", ...args]),
      onAction: (...args) => calls.push(["action", ...args]),
    });
    const dropdown = await openDropdown(host);
    dropdown.vm.$emit("select", "forward");
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    dropdown.vm.$emit("select", "action:translate");
    expect(calls).toEqual([["forward", "server-1"], ["action", "translate", "server-1"]]);
    host.unmount();
  });

  it("consumes a pointer menu selection just once, even before the DOM updates", async () => {
    const onForward = vi.fn();
    const host = mountMenu({ onForward });
    await openDropdown(host);
    const button = document.querySelector<HTMLButtonElement>("[data-action-id=forward]")!;
    button.click();
    button.click();
    host.unmount();
    expect(onForward).toHaveBeenCalledTimes(1);
  });

  it("retires the pointer menu when its source scrolls, not when the menu scrolls", async () => {
    const host = mountMenu({});
    await openDropdown(host);
    document.querySelector<HTMLElement>("[role=menu]")!.dispatchEvent(new Event("scroll"));
    await flushPromises();
    expect(host.findComponent(FlareActionMenu).props("open")).toBe(true);
    host.get(".message-menu-anchor").element.parentElement!.dispatchEvent(new Event("scroll"));
    await flushPromises();
    const menu = host.findComponent(FlareActionMenu);
    const stale = menu.exists() && menu.props("open");
    host.unmount();
    expect(stale).toBe(false);
  });

  it("dispatches picks from the phone action sheet too", async () => {
    const calls: unknown[][] = [];
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "h5" },
      slots: {
        default: () => h(MessageMenu, {
          message: { ...message, senderId: "me" }, currentUserId: "me", presentation: "bottomSheet",
          onRecall: (...args: unknown[]) => calls.push(["recall", ...args]),
        }, { default: () => h("div", "bubble") }),
      },
      attachTo: document.body,
    });
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    const sheet = host.findComponent(MessageActionSheet);
    const buttons = sheet.findAll("button:not([disabled])");
    (buttons[0]!.element as HTMLElement).focus();
    await buttons[0]!.trigger("keydown", { key: "ArrowRight" });
    expect(document.activeElement).toBe(buttons[1]!.element);
    sheet.vm.$emit("action", "recall");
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
    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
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
    expect(host.findComponent(FlareActionMenu).exists()).toBe(false);
    const picker = document.querySelector<HTMLElement>("[data-message-reaction-picker]");
    expect(picker).not.toBeNull();
    const choices = picker!.querySelectorAll<HTMLElement>("[role=option]");
    expect(document.activeElement).toBe(choices[0]);
    choices[0]!.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }));
    expect(document.activeElement).toBe(choices[1]);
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
      attachTo: document.body,
      slots: {
        default: () => h(MessageBubble, {
          message, currentUserId: "me", self: false,
          menuConfig: { actions: { react: true } },
          onReply: () => {}, onForward: () => {}, onReact: () => {},
        }),
      },
    });
  }

  it("dismisses the picker if reactions become unavailable", async () => {
    const allowed = ref(true);
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: { default: () => h(MessageMenu, {
        message, currentUserId: "me", presentation: "dropdown",
        menuConfig: { actions: { react: allowed.value } },
      }, { default: () => h("div", "bubble") }) },
      attachTo: document.body,
    });
    const dropdown = await openDropdown(host);
    dropdown.vm.$emit("select", "reactions");
    await flushPromises();
    expect(document.querySelector("[data-message-reaction-picker]")).not.toBeNull();
    allowed.value = false;
    await flushPromises();
    const stale = host.find("[data-message-reaction-picker]").exists() || !!document.querySelector("[data-message-reaction-picker]");
    host.unmount();
    expect(stale).toBe(false);
  });

  it("returns focus from the picker through More to the same opener", async () => {
    const host = mountBubble(1200, "fine");
    const more = host.get(".im-floating-bar .message-menu-anchor button");
    (more.element as HTMLElement).focus();
    await more.trigger("click");
    await flushPromises();
    document.querySelector<HTMLElement>("[data-action-id=reactions]")!.click();
    await flushPromises();
    const escape = () => document.activeElement!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    expect(document.activeElement?.getAttribute("role")).toBe("option");
    escape();
    await flushPromises();
    expect(document.activeElement?.hasAttribute("data-action-menu-item")).toBe(true);
    escape();
    await flushPromises();
    expect(document.activeElement).toBe(more.element);
    host.unmount();
  });

  it("returns focus through both quick and extended reactions on Escape", async () => {
    const host = mountBubble(1200, "fine");
    const button = host.get(".im-floating-bar button");
    (button.element as HTMLElement).focus();
    await button.trigger("click");
    await flushPromises();
    const more = document.querySelector<HTMLButtonElement>(".im-react-quick__more")!;
    expect.soft(document.activeElement?.classList.contains("im-react-quick__cell")).toBe(true);
    more.click();
    await flushPromises();
    const option = document.querySelector<HTMLElement>(".im-react-popover [role=option]")!;
    expect.soft(document.activeElement).toBe(option);
    const escape = () => new KeyboardEvent("keydown", { key: "Escape", bubbles: true });
    option.dispatchEvent(escape());
    await flushPromises();
    expect.soft(document.activeElement?.classList.contains("im-react-quick__more")).toBe(true);
    document.activeElement!.dispatchEvent(escape());
    await flushPromises();
    expect.soft(document.querySelector(".im-react-quick")).toBeNull();
    expect.soft(document.activeElement).toBe(button.element);
    host.unmount();
  });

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

const literal = '  {"text":"literal","args":{"t":"nested"}}  ';
it.each([
  { data: { text: literal } },
  { text: literal },
  { body: literal },
  { text: { plainText: literal } },
  { data: { t: literal } },
  { args: { text: literal } },
  { text: { a: { t: literal } } },
])("copies the exact plain message from the pointer menu (%j)", async fields => {
  const writeText = vi.fn().mockResolvedValue(undefined);
  vi.stubGlobal("navigator", { userAgent: navigator.userAgent, clipboard: { writeText } });
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageMenu, {
      message: { ...message, content: { contentType: "text", ...fields } },
      currentUserId: "me", presentation: "dropdown", enableContextMenu: true,
    }, { default: () => h("div", literal) }) },
  });
  try {
    await host.get(".message-menu-anchor").trigger("contextmenu");
    await flushPromises();
    document.querySelector<HTMLButtonElement>('[data-action-id="copy"]')!.click();
    await flushPromises();
    expect(writeText).toHaveBeenCalledExactlyOnceWith(literal);
  } finally {
    host.unmount();
  }
});

it.each(["blank", "empty", "protected", "denied"])("never offers Copy for %s text", async mode => {
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageMenu, {
      message: { ...message, content: { contentType: "text",
        data: { text: mode === "empty" ? "" : mode === "blank" ? "   " : "private", body: "hidden" } },
        ...(mode === "protected" ? { lifecycle: { ...defaultMessageLifecycle, ephemeral: "readOnce" as const } } : {}) },
      currentUserId: "me", presentation: "dropdown", enableContextMenu: true,
      menuConfig: { availability: () => ({ canCopy: mode !== "denied" }) },
    }, { default: () => h("div", "bubble") }) },
  });
  try {
    await host.get(".message-menu-anchor").trigger("contextmenu");
    await flushPromises();
    expect(document.querySelector('[data-action-id="copy"]')).toBeNull();
  } finally {
    host.unmount();
  }
});
