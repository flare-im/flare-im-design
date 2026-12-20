// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount, enableAutoUnmount } from "@vue/test-utils";
import { defineComponent, h, nextTick, type Component } from "vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareConversationActionSheet from "./FlareConversationActionSheet.vue";
import { actionMenuEntries, type FlareActionItem } from "../../shared/contracts/action-menu";
import { useFlareAdaptiveProvider } from "../../composables/useAdaptiveMode";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlareMediaProvider } from "../../composables/useMediaResolver";
import { afterEach, describe, expect, it, vi } from "vitest";
import fixture from "../../../../../spec/conversation-state-vectors.json";
import { conversationPreviewKind, conversationUnreadLabel } from "../../shared/contracts/conversation-presentation";
import FlareConversationRow from "./FlareConversationRow.vue";
import FlareConversationList from "./FlareConversationList.vue";

const vectors = fixture.cases;
enableAutoUnmount(afterEach);
function mountKit(component: Component, props: Record<string, unknown>) {
  const host = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(component, props);
  } }), { attachTo: document.body });
  return host.findComponent(component);
}
describe("canonical conversation state combinations", () => {
  for (const vector of vectors) it(vector.id, () => {
    expect(conversationPreviewKind(vector)).toBe(vector.expectedKind);
    expect(conversationUnreadLabel(vector.unreadCount)).toBe(vector.expectedUnread);
  });
  it("says a mention as a preview prefix and draws one mark, do-not-disturb over pinned", () => {
    const quiet = mountKit(FlareConversationRow, { item: { id: "quiet", muted: true, pinned: true, unreadCount: 3 } });
    expect(quiet.find(".im-conv-item__prefix").exists()).toBe(false);
    expect(quiet.findAll(".im-conv-item__marks .n-icon")).toHaveLength(1);
    const mention = mountKit(FlareConversationRow, { item: { id: "mention", muted: true, mentioned: true, unreadCount: 3 } });
    expect(mention.get(".im-conv-item__prefix").text()).toBe("[@you]");
    expect(mention.get(".im-conv-item__unread-pill").text()).toBe("3");
    const draft = mountKit(FlareConversationRow, { item: { id: "draft", mentioned: true, draft: "WIP" } });
    expect(draft.get(".im-conv-item__prefix").classes()).toContain("is-draft");
  });

  it("draws the avatar from its URL; a browser never reads the core's local path", () => {
    const row = mountKit(FlareConversationRow, {
      item: { id: "ann", displayName: "Ann", avatarUrl: "https://cdn.test/ann.png", avatarLocalPath: "/cache/ann.png" },
    });
    expect(row.get(".im-avatar__image").attributes("src")).toBe("https://cdn.test/ann.png");
  });

  it("draws the avatar from avatarLocalPath when a host media provider translates local paths", async () => {
    const host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("en-US");
        useFlareMediaProvider((req) => (req.localPath ? `asset://localhost${req.localPath}` : ""));
        return () => h(FlareConversationRow, {
          item: { id: "ann", displayName: "Ann", avatarUrl: "https://cdn.test/ann.png", avatarLocalPath: "/cache/ann.png" },
        });
      },
    }), { attachTo: document.body });
    await nextTick();
    expect(host.get(".im-avatar__image").attributes("src")).toBe("asset://localhost/cache/ann.png");
    await host.get(".im-avatar__image").trigger("error");
    expect(host.get(".im-avatar__image").attributes("src")).toBe("https://cdn.test/ann.png");
  });

  it("omits the duplicate desktop hover more button and keeps time and unread intact", () => {
    const bare = mountKit(FlareConversationRow, { item: { id: "bare" } });
    expect(bare.find(".im-conv-item__more").exists()).toBe(false);
    const row = mountKit(FlareConversationRow, {
      item: { id: "ivy", displayName: "Ivy", timestampLabel: "10:30", unreadCount: 5 },
      active: true,
      capabilities: { pin: true, mute: true, markRead: true, markUnread: true, clearHistory: true, delete: true },
    });
    expect(row.find(".im-conv-item__more").exists()).toBe(false);
    expect(row.get(".im-conv-item__time").text()).toBe("10:30");
    expect(row.get(".im-conv-item__unread-pill").text()).toBe("5");
    const source = readFileSync(resolve(__dirname, "./FlareConversationRow.vue"), "utf8");
    expect(source).not.toContain("im-conv-item__more");
    expect(source).not.toContain(".im-conv-item:hover .im-conv-item__time");
  });

  it("opens the same complete row menu from Shift+F10 and ContextMenu on a focused row and restores focus on Escape", async () => {
    const capabilities = { pin: true, mute: true, markRead: true, markUnread: true, clearHistory: true, delete: true };
    const row = mountKit(FlareConversationRow, {
      item: { id: "ivy", displayName: "Ivy", unreadCount: 2 },
      capabilities,
    });
    const selectButton = row.get(".im-conv-item__select");
    (selectButton.element as HTMLButtonElement).focus();
    expect(document.activeElement).toBe(selectButton.element);

    await selectButton.trigger("keydown", { key: "F10", shiftKey: true });
    await nextTick(); await nextTick();
    const shiftMenu = row.findComponent(FlareActionMenu);
    expect(shiftMenu.exists()).toBe(true);
    const drawn = actionMenuEntries(shiftMenu.props("items") as FlareActionItem<unknown>[]).map((entry) => (entry.kind === "item" ? entry.item.id : "|"));
    expect(drawn).toEqual(["pin", "mute", "markRead", "|", "clearHistory", "delete"]);

    const menuEl = document.querySelector<HTMLElement>('[role="menu"]');
    expect(menuEl).not.toBeNull();
    menuEl!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }));
    await nextTick(); await nextTick();
    expect(row.findComponent(FlareActionMenu).exists()).toBe(false);
    expect(document.activeElement).toBe(selectButton.element);

    await selectButton.trigger("keydown", { key: "ContextMenu" });
    await nextTick(); await nextTick();
    const keyMenu = row.findComponent(FlareActionMenu);
    expect(keyMenu.exists()).toBe(true);
    keyMenu.vm.$emit("select", "pin");
    expect(row.emitted("action")).toEqual([["pin", "ivy"]]);
  });

  it("opens right-click menu for both selected and unselected rows targeting the clicked row without altering selection", async () => {
    const list = mountKit(FlareConversationList, {
      items: [
        { id: "active-row", displayName: "Active", unreadCount: 0 },
        { id: "other-row", displayName: "Other", unreadCount: 3 },
      ],
      activeId: "active-row",
      capabilities: { pin: true, mute: true, markRead: true, markUnread: true, delete: true },
    });
    const rows = list.findAllComponents(FlareConversationRow);
    expect(rows).toHaveLength(2);
    expect(list.findAll(".im-conv-item__more")).toHaveLength(0);

    // Right-click on the unselected row targets "other-row" and does not emit select.
    await rows[1].get(".im-conv-item").trigger("contextmenu", { clientX: 40, clientY: 60 });
    await nextTick(); await nextTick();
    const unselectedMenu = rows[1].findComponent(FlareActionMenu);
    expect(unselectedMenu.exists()).toBe(true);
    expect(rows[0].findComponent(FlareActionMenu).exists()).toBe(false);
    expect(list.emitted("select")).toBeUndefined();
    unselectedMenu.vm.$emit("select", "markRead");
    expect(list.emitted("action")).toEqual([["markRead", "other-row"]]);

    // Right-click on the already-selected row targets "active-row".
    await rows[0].get(".im-conv-item").trigger("contextmenu", { clientX: 25, clientY: 35 });
    await nextTick(); await nextTick();
    const selectedMenu = rows[0].findComponent(FlareActionMenu);
    expect(selectedMenu.exists()).toBe(true);
    selectedMenu.vm.$emit("select", "pin");
    expect(list.emitted("action")).toEqual([["markRead", "other-row"], ["pin", "active-row"]]);
  });

  it("preserves long-press touch action sheet on narrow/H5 layouts and long-press menu on wide touch layouts", async () => {
    vi.useFakeTimers();
    try {
      const host = mount(defineComponent({
        setup() {
          useFlareI18nProvider("en-US");
          useFlareAdaptiveProvider("h5");
          return () => h(FlareConversationRow, {
            item: { id: "touch-row", displayName: "Touch", unreadCount: 1 },
            capabilities: { pin: true, delete: true },
          });
        },
      }), { attachTo: document.body });
      await nextTick();
      const row = host.findComponent(FlareConversationRow);
      expect(row.find(".im-conv-item__more").exists()).toBe(false);
      const target = row.get(".im-conv-item__select").element;
      const touchEvent = new Event("touchstart", { bubbles: true }) as TouchEvent;
      Object.defineProperty(touchEvent, "touches", { value: [{ identifier: 1, clientX: 80, clientY: 120 }] });
      target.dispatchEvent(touchEvent);
      vi.advanceTimersByTime(500);
      await nextTick(); await nextTick();
      expect(row.findComponent(FlareActionMenu).exists()).toBe(false);
      expect(row.findComponent(FlareBottomSheet).props("open")).toBe(true);
      row.findComponent(FlareConversationActionSheet).vm.$emit("action", { id: "touch-row", action: "pin" });
      expect(row.emitted("action")).toEqual([["pin", "touch-row"]]);

      const wideTouch = mountKit(FlareConversationRow, {
        item: { id: "tablet-row", displayName: "Tablet", unreadCount: 0 },
        capabilities: { pin: true, mute: true },
      });
      await nextTick();
      const wideTarget = wideTouch.get(".im-conv-item__select").element;
      const wideEvent = new Event("touchstart", { bubbles: true }) as TouchEvent;
      Object.defineProperty(wideEvent, "touches", { value: [{ identifier: 2, clientX: 90, clientY: 140 }] });
      wideTarget.dispatchEvent(wideEvent);
      vi.advanceTimersByTime(500);
      await nextTick(); await nextTick();
      const wideMenu = wideTouch.findComponent(FlareActionMenu);
      expect(wideMenu.exists()).toBe(true);
      wideMenu.vm.$emit("select", "mute");
      expect(wideTouch.emitted("action")).toEqual([["mute", "tablet-row"]]);
    } finally {
      vi.useRealTimers();
    }
  });
  it("normalizes invalid counts and respects formatted time", () => {
    expect(conversationUnreadLabel(NaN)).toBe("0");
    expect(conversationUnreadLabel(Infinity)).toBe("0");
    const row = mountKit(FlareConversationRow, { item: { id: "one", timestampLabel: "Yesterday", draft: "WIP", muted: true, pinned: true, unreadCount: 1200 } });
    expect(row.get(".im-conv-item__time").text()).toBe("Yesterday");
    expect(row.get(".im-conv-item__unread-pill").text()).toBe("999+");
    expect(row.get(".im-conv-item").attributes("data-preview-kind")).toBe("draft");
    expect(row.findAll(".im-conv-item__tag")).toHaveLength(0);
    expect(row.get("button").attributes("aria-label")).toContain("1200");
  });
  it("fits a cross-year date in the time slot and keeps the full year for speech and hover", () => {
    const row = mountKit(FlareConversationRow, { item: { id: "dated", updatedAt: new Date(2020, 11, 31).getTime() } });
    const time = row.get(".im-conv-item__time");
    expect(time.text()).toBe("12/31/20");
    expect(time.attributes("title")).toBe("12/31/2020");
    expect(row.get("button").attributes("aria-label")).toContain("12/31/2020");
  });
  it("provides canonical rows by default in host order", async () => {
    const list = mountKit(FlareConversationList, {
      items: [{ id: "b", pinned: true }, { id: "c", pinned: true }, { id: "a" }],
    });
    const buttons = list.findAll(".im-conv-item__select");
    expect(list.findAll("[data-conversation-id]").map(row => row.attributes("data-conversation-id"))).toEqual(["b", "c", "a"]);
    await buttons[0].trigger("click");
    expect(list.emitted("select")).toEqual([["b"]]);
    (buttons[0].element as HTMLElement).focus();
    await buttons[0].trigger("keydown", { key: "End" });
    expect(document.activeElement).toBe(buttons[2].element);
    await buttons[2].trigger("keydown", { key: "Home" });
    expect(document.activeElement).toBe(buttons[0].element);
    await buttons[0].trigger("keydown", { key: "ArrowDown" });
    expect(document.activeElement).toBe(buttons[1].element);
  });
  it("renders loading and empty through the kit empty state", () => {
    const loading = mountKit(FlareConversationList, { items: [], loading: true });
    expect(loading.find(".flare-empty__spinner").exists()).toBe(true);
    expect(loading.text()).toContain("Loading");
    const empty = mountKit(FlareConversationList, { items: [] });
    expect(empty.find(".flare-empty__spinner").exists()).toBe(false);
    expect(empty.get(".flare-empty__title").text()).toBe("No conversations");
  });
  it("offers a menu only for the actions the host implements", async () => {
    const bare = mountKit(FlareConversationRow, { item: { id: "bare", displayName: "Ivy" } });
    const nativeMenu = new MouseEvent("contextmenu", { bubbles: true, cancelable: true });
    bare.get(".im-conv-item").element.dispatchEvent(nativeMenu);
    await nextTick(); await nextTick();
    expect(nativeMenu.defaultPrevented).toBe(false);
    expect(bare.findComponent(FlareActionMenu).exists()).toBe(false);
    expect(bare.findComponent(FlareBottomSheet).exists()).toBe(false);

    const row = mountKit(FlareConversationRow, {
      item: { id: "ivy", displayName: "Ivy", pinned: true, unreadCount: 0 },
      capabilities: { pin: true, markRead: true, markUnread: true, delete: true },
    });
    await row.get(".im-conv-item").trigger("contextmenu", { clientX: 20, clientY: 30 });
    await nextTick(); await nextTick();
    const menu = row.findComponent(FlareActionMenu);
    expect(menu.exists()).toBe(true);
    const drawn = actionMenuEntries(menu.props("items") as FlareActionItem<unknown>[]).map((entry) => (entry.kind === "item" ? entry.item.id : "|"));
    expect(drawn).toEqual(["unpin", "markUnread", "|", "delete"]);
    menu.vm.$emit("select", "markUnread");
    expect(row.emitted("action")).toEqual([["markUnread", "ivy"]]);
  });
  it("turns a selectable row into a named checkbox without a menu", async () => {
    const row = mountKit(FlareConversationRow, {
      item: { id: "ivy", displayName: "Ivy" },
      capabilities: { pin: true, delete: true },
      selectable: true,
      selected: true,
    });
    const button = row.get(".im-conv-item__select");
    expect(button.attributes("role")).toBe("checkbox");
    expect(button.attributes("aria-checked")).toBe("true");
    expect(button.attributes("aria-label")).toContain("Ivy");
    await button.trigger("click");
    expect(row.emitted("toggleSelect")).toEqual([["ivy"]]);
    expect(row.emitted("select")).toBeUndefined();
    await row.get(".im-conv-item").trigger("contextmenu");
    await nextTick(); await nextTick();
    expect(row.findComponent(FlareActionMenu).exists()).toBe(false);
    const list = mountKit(FlareConversationList, { items: [{ id: "a" }, { id: "b" }], selectable: true, selectedIds: ["b"] });
    expect(list.findAll(".im-conv-item__select").map((node) => node.attributes("aria-checked"))).toEqual(["false", "true"]);
    await list.findAll(".im-conv-item__select")[0].trigger("click");
    expect(list.emitted("toggleSelect")).toEqual([["a"]]);
  });
  it("renders translated failure and typing states", () => {
    const typing = mountKit(FlareConversationRow, { item: { id: "typing", typing: true } });
    expect(typing.text()).toContain("Typing");
    const failed = mountKit(FlareConversationRow, { item: { id: "failed", failed: true } });
    expect(failed.text()).toContain("Send failed");
    expect(typing.text() + failed.text()).not.toContain("conversation.");
  });
});
