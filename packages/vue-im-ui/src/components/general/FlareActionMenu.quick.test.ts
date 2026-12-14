// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { flareIcons } from "../../shared/icons";
import FlareActionMenu from "./FlareActionMenu.vue";
import FlareIconButton from "./FlareIconButton.vue";

const actions = [
  { id: "start", label: "Start chat", group: "new", icon: "comment" },
  { id: "friend", label: "Add friend", group: "new", icon: "person-add" },
  { id: "group", label: "Create group", group: "new", icon: "people" },
  { id: "scan", label: "Scan", group: "scan", icon: "scan" },
];
const menu = () => document.querySelector<HTMLElement>('[role="menu"]');
const item = (id: string) => document.querySelector<HTMLElement>(`[data-action-id="${id}"]`)!;
const key = (name: string) => document.activeElement!.dispatchEvent(
  new KeyboardEvent("keydown", { key: name, bubbles: true, cancelable: true }),
);

function setup(side = false) {
  vi.useFakeTimers({ toFake: ["Date"] });
  const items = ref(actions);
  const selected = vi.fn();
  let back: (() => boolean) | undefined;
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: {
      layoutMode: side ? "pc" : "h5", locale: "en-US", themeMode: "light",
      platform: { adapter: { onNativeBack(handler) { back = handler; return () => { back = undefined; }; } } },
    },
    slots: {
      default: () => h(FlareActionMenu, {
        quick: true, presentation: "anchored", items: items.value, label: "Quick actions", onSelect: selected,
        placement: side ? "right-start" : "bottom-end",
      }, {
        default: () => h(FlareIconButton, { icon: flareIcons.add, ariaLabel: "Quick actions", variant: "disc" }),
      }),
    },
  });
  const trigger = host.get<HTMLElement>("[data-quick-trigger]").element;
  // Vue timestamps the captured click and skips the bubble listener if both were attached in that millisecond.
  // Model a tap after mount without delaying real timers or changing the menu's event handlers.
  vi.setSystemTime(Date.now() + 1);
  // happy-dom has no layout. Stub only the browser hit test, including nested hit targets.
  vi.spyOn(document, "elementFromPoint").mockImplementation((x, y) => {
    if (x < 0) return null;
    return (x > 100 ? item("start") : y > 120 ? item("scan") : y > 70 ? item("friend") : item("start"))
      ?.querySelector(".flare-action-menu__label") ?? null;
  });
  async function pointer(type: string, x: number, y: number, pointerId = 1) {
    trigger.dispatchEvent(new PointerEvent(type, {
      pointerId, clientX: x, clientY: y, pointerType: "touch", isPrimary: true, bubbles: true,
    }));
    await flushPromises();
  }
  return { host, trigger, selected, pointer, items, back: () => back?.() };
}

afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
  document.body.replaceChildren();
});

describe("quick anchored menu", () => {
  it("keeps the trigger, names the menu and removes the separator when the scan option goes away", async () => {
    const { host, trigger, selected, items } = setup();
    try {
      trigger.click();
      await flushPromises();
      expect(menu()?.getAttribute("aria-label")).toBe("Quick actions");
      expect(menu()?.classList.contains("is-below")).toBe(true);
      expect(document.querySelector('.flare-sheet, .flare-action-menu__chevron')).toBeNull();
      expect([...menu()!.children].map(node => node.getAttribute("data-action-id") ?? node.role))
        .toEqual(["start", "friend", "group", "separator", "scan"]);
      key("End");
      expect(document.activeElement).toBe(item("scan"));
      items.value = actions.slice(0, 3);
      await flushPromises();
      expect(document.activeElement).toBe(item("start"));
      expect(menu()!.querySelector('[role="separator"]')).toBeNull();
      expect(menu()!.querySelectorAll('[role="menuitem"]')).toHaveLength(3);
      item("friend").click();
      await flushPromises();
      expect(selected.mock.calls).toEqual([["friend"]]);
      expect(menu()).toBeNull();
      expect(document.activeElement).toBe(trigger);
    } finally { host.unmount(); }
  });

  it("tracks at 10px, clears the highlight outside and ignores the synthetic click after release", async () => {
    const { host, trigger, selected, pointer } = setup();
    try {
      await pointer("pointerdown", 40, 20);
      await pointer("pointermove", 40, 29);
      expect(menu()).toBeNull();
      await pointer("pointermove", 40, 30);
      expect(menu()?.classList.contains("is-sliding")).toBe(true);
      await pointer("pointermove", 40, 90);
      expect(item("friend").classList.contains("is-highlighted")).toBe(true);
      await pointer("pointermove", -1, 90);
      expect(menu()?.querySelector(".is-highlighted")).toBeNull();
      expect(document.activeElement).toBe(menu());
      await pointer("pointermove", 40, 90);
      await pointer("pointerup", 40, 90);
      trigger.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1 }));
      await flushPromises();
      expect(selected.mock.calls).toEqual([["friend"]]);
      expect(menu()).toBeNull();
    } finally { host.unmount(); }
  });

  it.each(["outside", "pointercancel", "lostpointercapture", "blur"])("cancels on %s and accepts a fresh tap", async (reason) => {
    const { host, trigger, selected, pointer } = setup();
    try {
      await pointer("pointerdown", 40, 20);
      await pointer("pointermove", 40, 90);
      expect(item("friend").classList.contains("is-highlighted")).toBe(true);
      await pointer("pointerup", 40, 90, 2);
      expect(menu()).not.toBeNull();
      if (reason === "blur") window.dispatchEvent(new Event("blur"));
      else if (reason === "outside") await pointer("pointerup", -1, 90);
      else await pointer(reason, 40, 90);
      await flushPromises();
      expect(menu()).toBeNull();
      expect(selected).not.toHaveBeenCalled();
      await pointer("pointerdown", 40, 20);
      await pointer("pointerup", 40, 20);
      trigger.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1 }));
      await flushPromises();
      expect(menu()).not.toBeNull();
    } finally { host.unmount(); }
  });

  it("supports a sideways slide into the rail menu and never dispatches a removed action", async () => {
    const { host, selected, pointer, items } = setup(true);
    try {
      await pointer("pointerdown", 30, 80);
      await pointer("pointermove", 130, 80);
      expect(item("start").classList.contains("is-highlighted")).toBe(true);
      await pointer("pointerup", 130, 80);
      expect(selected.mock.calls).toEqual([["start"]]);
      await pointer("pointerdown", 30, 80);
      await pointer("pointermove", 90, 160);
      expect(item("scan").classList.contains("is-highlighted")).toBe(true);
      items.value = actions.slice(0, 3);
      await nextTick();
      await pointer("pointerup", 90, 160);
      expect(selected).toHaveBeenCalledTimes(1);
      expect(menu()).toBeNull();
    } finally { host.unmount(); }
  });

  it("opens from the keyboard, wraps focus, runs Enter, and returns Escape to the trigger", async () => {
    const { host, trigger, selected } = setup();
    try {
      trigger.focus();
      key("ArrowUp");
      await flushPromises();
      expect(document.activeElement).toBe(item("scan"));
      key("ArrowDown");
      expect(document.activeElement).toBe(item("start"));
      key("End");
      key("ArrowUp");
      expect(document.activeElement).toBe(item("group"));
      key("Home");
      key("ArrowDown");
      key("Enter");
      await flushPromises();
      expect(selected.mock.calls).toEqual([["friend"]]);
      expect(menu()).toBeNull();
      key("ArrowDown");
      await flushPromises();
      key("Escape");
      await flushPromises();
      expect(menu()).toBeNull();
      expect(document.activeElement).toBe(trigger);
    } finally { host.unmount(); }
  });

  it("releases native back when the source disappears and never reopens with the source", async () => {
    const { host, trigger, selected, back } = setup();
    try {
      trigger.click();
      await flushPromises();
      trigger.style.display = "none";
      window.dispatchEvent(new Event("resize"));
      await flushPromises();
      expect(menu()).toBeNull();
      trigger.style.display = "";
      window.dispatchEvent(new Event("resize"));
      await flushPromises();
      expect(trigger.getAttribute("aria-expanded")).toBe("false");
      expect(back()).toBeUndefined();
      expect(selected).not.toHaveBeenCalled();
    } finally { host.unmount(); }
  });

  it("closes on the second tap, the accessible shield or native back without dispatching", async () => {
    const { host, trigger, selected, back } = setup();
    try {
      trigger.click();
      await flushPromises();
      expect(menu()).not.toBeNull();
      trigger.click();
      await flushPromises();
      expect(menu()).toBeNull();
      trigger.click();
      await flushPromises();
      const shield = document.querySelector<HTMLButtonElement>('[aria-label="Close Quick actions"]');
      expect(shield).not.toBeNull();
      shield!.click();
      await flushPromises();
      expect(menu()).toBeNull();
      trigger.click();
      await flushPromises();
      expect(menu()).not.toBeNull();
      expect(back()).toBe(true);
      await flushPromises();
      expect(menu()).toBeNull();
      expect(back()).toBeUndefined();
      expect(selected).not.toHaveBeenCalled();
    } finally { host.unmount(); }
  });
});
