// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import ConversationHeader from "./ConversationHeader.vue";
import { useFlareAdaptiveProvider } from "../../composables/useAdaptiveMode";

let host: ReturnType<typeof mount>;
afterEach(() => {
  host?.unmount();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

function mountHeader(props: Record<string, unknown>, mode?: "pc" | "h5") {
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      if (mode) useFlareAdaptiveProvider(mode);
      return () => h(ConversationHeader as Component, props);
    },
  }), { attachTo: document.body });
  return host.findComponent(ConversationHeader);
}

describe("FlareConversationHeader", () => {
  it.each([
    ["h5", "24px", "48px", "48px"],
    ["pc", "20px", "38px", "36px"],
  ] as const)("sizes the %s back and action keys", (mode, glyph, width, height) => {
    const style = document.createElement("style");
    style.textContent = readFileSync(resolve(__dirname, "../../../../../tokens/dist/tokens.css"), "utf8")
      + readFileSync(resolve(__dirname, "conversation-header.css"), "utf8");
    document.head.append(style);
    try {
      const header = mountHeader({ identity: { id: "ivy", title: "Ivy", kind: "direct" }, showBack: true }, mode);
      const keys = header.findAll(".flare-conversation-header__icon-button");
      expect(keys[0].attributes("aria-label")).toBe("Back");
      expect(keys.length).toBeGreaterThan(1);
      for (const key of keys) {
        const style = getComputedStyle(key.element);
        expect([style.width, style.height]).toEqual([width, height]);
        expect(getComputedStyle(key.get("i.flare-icon").element).fontSize).toBe(glyph);
      }
    } finally {
      style.remove();
    }
  });

  it.each([true, false])("measures the stable outer width (borderBoxSize: %s)", async (hasBorderBoxSize) => {
    let notify: ResizeObserverCallback;
    const observe = vi.fn();
    const disconnect = vi.fn();
    vi.stubGlobal("ResizeObserver", class {
      constructor(callback: ResizeObserverCallback) { notify = callback; }
      observe = observe;
      disconnect = disconnect;
    });
    const header = mountHeader({ identity: { id: "ivy", title: "Ivy Chen", kind: "direct" } });
    expect(observe).toHaveBeenCalledWith(header.element, { box: "border-box" });
    let outerWidth = 586;
    vi.spyOn(header.element, "getBoundingClientRect").mockImplementation(() => new DOMRect(0, 0, outerWidth, 65));
    const resize = async (contentWidth: number) => {
      notify!([{
        target: header.element,
        contentRect: new DOMRect(0, 0, contentWidth, 65),
        borderBoxSize: hasBorderBoxSize ? [{ inlineSize: outerWidth, blockSize: 65 }] : [],
        contentBoxSize: [{ inlineSize: contentWidth, blockSize: 65 }],
        devicePixelContentBoxSize: [],
      }], {} as ResizeObserver);
      await nextTick();
    };
    for (const contentWidth of [554, 570, 554, 570]) {
      await resize(contentWidth);
      expect(header.classes()).not.toContain("flare-conversation-header--compact");
    }
    outerWidth = 559;
    await resize(543);
    expect(header.classes()).toContain("flare-conversation-header--compact");
  });

  it("names the conversation without an avatar, a group's member count inline after the title", () => {
    const direct = mountHeader({ identity: { id: "ivy", title: "Ivy Chen", kind: "direct" } });
    expect(direct.get("h2").text()).toBe("Ivy Chen");
    expect(direct.find(".flare-conversation-header__subtitle").exists()).toBe(false);
    expect(direct.find(".flare-avatar").exists()).toBe(false);
    host.unmount();
    const group = mountHeader({ identity: { id: "room", title: "Product room", kind: "group", memberCount: 5 } });
    // The heading is the name alone; the count sits beside it (screen readers read "Product room", then "5 …").
    expect(group.get("h2").text()).toBe("Product room");
    expect(group.get(".flare-conversation-header__copy .flare-conversation-header__subtitle").text()).toContain("5");
  });

  it("shows default primary, Plus, and More actions", () => {
    const header = mountHeader({ identity: { id: "room", title: "Product room", kind: "group" } });
    expect(header.find('[data-header-action="search"]').exists()).toBe(true);
    expect(header.find('[data-header-menu="add"]').exists()).toBe(true);
    // Details is the only overflow action by default, so the More button opens it directly.
    expect(header.find('[data-header-menu="more"]').exists()).toBe(false);
    expect(header.get('[data-header-action="details"]').attributes("aria-label")).toBe("Chat details");
  });

  it("keeps a More menu when more than one action overflows", async () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      actions: [{ id: "report", label: "Report", icon: "report", placement: "overflow" }],
    });
    expect(header.find('[data-header-action="details"]').exists()).toBe(false);
    const more = header.get('[data-header-menu="more"]');
    await more.trigger("click");
    await nextTick();
    expect(document.body.textContent).toContain("Report");
    expect(document.body.textContent).toContain("Chat details");
  });

  it("draws an action's red dot and says it in the action's name", () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      configuration: { replaceDefaults: true },
      actions: [{ id: "more", label: "More", icon: "more", dot: true }],
    });
    const action = header.get('[data-header-action="more"]');

    expect(action.find(".flare-conversation-header__dot").exists()).toBe(true);
    expect(action.attributes("aria-label")).toBe("More, New");
  });

  it("draws no dot without one, and the count wins over it", () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      configuration: { replaceDefaults: true },
      actions: [
        { id: "plain", label: "Plain", icon: "more" },
        { id: "counted", label: "Counted", icon: "more", badge: "3", dot: true },
      ],
    });

    expect(header.get('[data-header-action="plain"]').find(".flare-conversation-header__dot").exists()).toBe(false);
    expect(header.get('[data-header-action="plain"]').attributes("aria-label")).toBe("Plain");
    expect(header.get('[data-header-action="counted"]').find(".flare-conversation-header__dot").exists()).toBe(false);
    expect(header.get('[data-header-action="counted"]').find(".flare-conversation-header__badge").text()).toBe("3");
  });

  it("carries a dot from the sole overflow action to the More button", () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      configuration: { replaceDefaults: true },
      actions: [{ id: "more", label: "More", icon: "more", placement: "overflow", dot: true }],
    });

    expect(header.get('[data-header-action="more"]').find(".flare-conversation-header__dot").exists()).toBe(true);
  });

  it("shows a dot inside the More menu on the More button, and on the action in the menu", async () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      configuration: { replaceDefaults: true },
      actions: [
        { id: "sdkBuild", label: "SDK build", icon: "file", placement: "overflow" },
        { id: "more", label: "More", icon: "more", placement: "overflow", dot: true },
      ],
    });
    const more = header.get('[data-header-menu="more"]');

    expect(more.find(".flare-conversation-header__dot").exists()).toBe(true);
    expect(more.attributes("aria-label")).toBe("More conversation actions, New");

    await more.trigger("click");
    await nextTick();
    const item = document.body.querySelector('[data-action-id="more"]');
    expect(item?.querySelector(".flare-action-menu__dot")).not.toBeNull();
    expect(item?.getAttribute("aria-label")).toBe("More, New");
    expect(document.body.querySelector('[data-action-id="sdkBuild"] .flare-action-menu__dot')).toBeNull();
  });

  it("emits the sole overflow action from the More button", async () => {
    const header = mountHeader({ identity: { id: "room", title: "Product room", kind: "group" } });
    await header.get('[data-header-action="details"]').trigger("click");
    expect(header.emitted("action")?.[0]?.[0]).toMatchObject({ id: "details" });
  });

  it("makes the whole identity block the target of a capability-filtered identity action", async () => {
    const header = mountHeader({
      identity: {
        id: "ivy",
        title: "Ivy Chen",
        subtitle: "Typing",
        action: { id: "profile", label: "Open profile", icon: "person" },
      },
      capabilities: { availableActionIds: ["profile"] },
    });
    const identity = header.get('[data-header-action="identity"]');
    expect(identity.element.tagName).toBe("BUTTON");
    expect(identity.attributes("aria-label")).toBe("Ivy Chen, Open profile");
    expect(identity.text()).toContain("Ivy Chen");
    expect(identity.text()).toContain("Typing");
    await identity.trigger("click");
    expect(header.emitted("action")?.[0]?.[0]).toMatchObject({ id: "profile" });
    const filtered = mountHeader({
      identity: { id: "ivy", title: "Ivy Chen", action: { id: "profile", label: "Open profile" } },
      capabilities: { availableActionIds: ["search"] },
    });
    expect(filtered.find('[data-header-action="identity"]').exists()).toBe(false);
    expect(filtered.get("h2").text()).toBe("Ivy Chen");
  });

  it("renders toggle actions with their pressed state", () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      capabilities: { availableActionIds: ["search", "details"] },
      actions: [
        { id: "search", label: "Search messages", icon: "search", placement: "primary", pressed: true },
        { id: "details", label: "Conversation details", icon: "info", placement: "primary", pressed: false },
      ],
    });
    const search = header.get('[data-header-action="search"]');
    expect(search.attributes("aria-pressed")).toBe("true");
    expect(search.classes()).toContain("is-pressed");
    expect(header.get('[data-header-action="details"]').attributes("aria-pressed")).toBe("false");
  });

  it("honours capability filtering, hidden actions, and disabled custom actions", () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      capabilities: { availableActionIds: ["search", "share", "details", "task"] },
      actions: [
        { id: "search", label: "Find", visible: false },
        { id: "task", label: "Create task", icon: "check", enabled: false, disabledReason: "Read only", order: 1 },
      ],
    });
    expect(header.find('[data-header-action="search"]').exists()).toBe(false);
    const task = header.get('[data-header-action="task"]');
    expect(task.attributes("disabled")).toBeDefined();
    expect(task.attributes("aria-label")).toContain("Read only");
    expect(header.find('[data-header-action="audioCall"]').exists()).toBe(false);
  });

  it("emits the resolved action and restores menu trigger focus when closed", async () => {
    const header = mountHeader({
      identity: { id: "room", title: "Product room", kind: "group" },
      capabilities: { availableActionIds: ["search", "addMember", "details"] },
    });
    await header.get('[data-header-action="search"]').trigger("click");
    expect(header.emitted("action")?.[0]?.[0]).toMatchObject({ id: "search" });

    const add = header.get<HTMLButtonElement>('[data-header-menu="add"]');
    await add.trigger("click");
    await nextTick();
    expect(document.body.textContent).toContain("Add member");
    await add.trigger("click");
    await nextTick();
    expect(document.activeElement).toBe(add.element);
  });

  it("hides the back button by default and emits back when shown", async () => {
    const plain = mountHeader({ identity: { id: "ivy", title: "Ivy Chen", kind: "direct" } });
    expect(plain.find("[aria-label='Back']").exists()).toBe(false);
    host.unmount();
    const withBack = mountHeader({ identity: { id: "ivy", title: "Ivy Chen", kind: "direct" }, showBack: true });
    await withBack.get("[aria-label='Back']").trigger("click");
    expect(withBack.emitted("back")).toHaveLength(1);
  });
});
