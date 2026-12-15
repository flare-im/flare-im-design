// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, ref, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import FlareActionMenu from "./FlareActionMenu.vue";
import FlareBottomSheet from "./FlareBottomSheet.vue";
import FlareDrawer from "./FlareDrawer.vue";
import FlareModal from "./FlareModal.vue";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";

// Drive the motion preference and Web Animations clock without sleeping for a paint.
const media = window.matchMedia("(prefers-reduced-motion: reduce)");
const matchMedia = window.matchMedia.bind(window);
function reduce(matches: boolean) {
  Object.defineProperty(media, "matches", { value: matches, configurable: true });
  media.dispatchEvent(Object.assign(new Event("change"), { matches }));
}
const animations: Array<{
  node: Element; frames: Keyframe[]; timing: KeyframeAnimationOptions;
  cancel: ReturnType<typeof vi.fn>; finish: () => void;
}> = [];
let host: ReturnType<typeof mount>;
const original = Object.getOwnPropertyDescriptor(Element.prototype, "animate");
const tokens = document.createElement("style");
beforeEach(() => {
  vi.spyOn(window, "matchMedia").mockImplementation(query => query.includes("prefers-reduced-motion") ? media : matchMedia(query));
  reduce(false);
  // happy-dom does not inherit CSS variables from the document root.
  document.head.appendChild(tokens);
  tokens.textContent = Object.entries({ launcher: 138, fast: 148, normal: 198, slow: 258 })
    .map(([name, ms]) => "* { --flare-transition-" + name + ": " + ms + "ms cubic-bezier(.22, 1, .36, 1); }").join("\n");
  Object.defineProperty(Element.prototype, "animate", {
    configurable: true,
    value(this: Element, frames: Keyframe[], timing: KeyframeAnimationOptions) {
      let complete!: () => void;
      const finished = new Promise<void>(resolve => { complete = resolve; });
      const cancel = vi.fn();
      const result = { cancel, finished, effect: { getComputedTiming: () => ({ progress: 0.5 }) } };
      animations.push({ node: this, frames, timing, cancel, finish: complete });
      return result;
    },
  });
});
afterEach(() => {
  host?.unmount();
  document.body.replaceChildren();
  tokens.remove();
  if (original) Object.defineProperty(Element.prototype, "animate", original);
  else Reflect.deleteProperty(Element.prototype, "animate");
  animations.length = 0;
  vi.restoreAllMocks();
});

const get = (selector: string) => document.querySelector<HTMLElement>(selector)!;
const sheet = { presentation: "sheet", variant: "message" };
function show(component: Component, props: Record<string, unknown>) {
  const open = ref(true);
  const close = vi.fn(() => { open.value = false; });
  const selected = vi.fn();
  const opener = document.body.appendChild(document.createElement("button"));
  opener.focus();
  host = mount(FlareUiProvider, {
    attachTo: document.body,
    global: { stubs: { transition: false } },
    props: { layoutMode: "pc", locale: "en-US", themeMode: "light" },
    slots: {
      default: () => h(component, {
        open: open.value, title: "Actions", onClose: close, ...props,
        ...(component === FlareActionMenu ? {
          label: "New", items: [{ id: "a", label: "First", badge: "1" }, { id: "b", label: "Second" }],
          "onUpdate:open": (value: boolean) => { open.value = value; }, onSelect: selected,
        } : {}),
      }, () => h("button", "Action")),
    },
  });
  return { opener, open, close, selected };
}

describe("overlay motion", () => {
  it("animates the opaque sheet and its dimmer independently, cancels both live and does not replay", async () => {
    const { open, opener } = show(FlareBottomSheet, sheet);
    await nextTick();
    const panel = get(".flare-sheet");
    const slide = animations.find(a => a.node === panel)!;
    expect(slide?.timing.duration).toBe(258);
    expect(slide.frames[0].transform).toContain("100%");
    expect(slide.frames[0].opacity).toBeUndefined();
    const dimmer = animations.find(a => a.node !== panel)!;
    expect(dimmer.timing.duration).toBe(148);
    expect(animations.some(a => a.node.contains(panel) && a.frames[0].opacity !== undefined)).toBe(false);
    reduce(true);
    expect(slide.cancel).toHaveBeenCalledOnce();
    expect(dimmer.cancel).toHaveBeenCalledOnce();
    reduce(false);
    await nextTick();
    expect(animations).toHaveLength(2);
    open.value = false;
    await nextTick();
    expect(document.activeElement).toBe(opener);
    expect(panel.closest("[inert][aria-hidden=true]")).not.toBeNull();
    expect([...animations].reverse().find(a => a.node === panel)?.timing.duration).toBe(148);
    reduce(true);
    expect(panel.isConnected).toBe(false);
  });

  it.each([
    [FlareModal as Component, {}, 198, "scale(0.982)"],
    [FlareModal as Component, { placement: "start" }, 148, "search-offset"],
    [FlareDrawer as Component, { placement: "start" }, 198, "inspector-offset"],
  ] as const)("starts a modal surface on its own token and retires it immediately on reversal ($2)", async (component, props, duration, transform) => {
    const { open } = show(component, props);
    await nextTick();
    const panel = get("[role=dialog]");
    const enter = animations.find(a => a.node === panel)!;
    expect(enter?.timing.duration).toBe(duration);
    expect(enter.frames[0].transform ?? enter.frames[0].translate).toContain(transform);
    open.value = false;
    await nextTick();
    expect(enter.cancel).toHaveBeenCalledOnce();
    expect(panel.closest("[inert]")).not.toBeNull();
    open.value = true;
    await nextTick();
    expect(panel.isConnected).toBe(false);
    expect(document.querySelectorAll("[role=dialog]")).toHaveLength(1);
    host.unmount();
    expect(animations.every(a => a.cancel.mock.calls.length)).toBe(true);
  });

  it("opens and closes at once in reduced motion and keeps a direct touch drag", async () => {
    reduce(true);
    const { close } = show(FlareBottomSheet, sheet);
    await nextTick();
    const panel = get(".flare-sheet");
    const grip = get(".flare-sheet__grab-area");
    const pointer = (name: string, y: number, id = 1) => grip.dispatchEvent(new PointerEvent(name, {
      clientY: y, pointerId: id, pointerType: "touch", bubbles: true,
    }));
    expect(animations).toHaveLength(0);
    pointer("pointerdown", 10);
    pointer("pointermove", 44);
    expect(panel.style.transform).toContain("34px");
    pointer("pointerup", 90, 2);
    pointer("lostpointercapture", 90);
    expect(panel.style.transform).toBe("");
    expect(close).not.toHaveBeenCalled();
    pointer("pointerdown", 10);
    pointer("pointerup", 90);
    await nextTick();
    expect(close).toHaveBeenCalledOnce();
    expect(panel.isConnected).toBe(false);
    expect(animations).toHaveLength(0);
  });

  it.each([["bottom-end", 138, "launcher"], ["right-start", 148, "menu"]] as const)(
    "uses the trigger-corner profile for %s, lands live and closes on Escape",
    async (placement, duration, profile) => {
      const { open } = show(FlareActionMenu, { quick: true, placement });
      await flushPromises();
      const panel = get(".flare-action-anchor__panel");
      const enter = animations.find(a => a.node === panel)!;
      expect(enter?.timing.duration).toBe(duration);
      expect(enter.frames[0].transform).toContain(profile + "-scale");
      reduce(true);
      expect(enter.cancel).toHaveBeenCalledOnce();
      reduce(false);
      await nextTick();
      expect(animations).toHaveLength(1);
      get("[role=menu]").dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
      await nextTick();
      expect(open.value).toBe(false);
      expect(panel.isConnected).toBe(false);
    },
  );

  it("leaves every menu label and badge fading on a solid inactive board without delaying selection", async () => {
    const { selected } = show(FlareActionMenu, { x: 30, y: 80 });
    await flushPromises();
    const menu = get("[role=menu]");
    const enter = animations.find(a => a.node === menu)!;
    expect(enter?.timing.duration).toBe(148);
    expect(enter.frames[0].transform).toContain("menu-scale");
    enter.finish();
    await flushPromises();
    get("[data-action-id=a]").click();
    await nextTick();
    expect(selected).toHaveBeenCalledExactlyOnceWith("a");
    expect(menu.closest("[inert][aria-hidden=true]")).not.toBeNull();
    const exit = animations.filter(a => a !== enter);
    expect(exit).toHaveLength(3);
    expect(exit.every(a => a.node.matches(".flare-action-menu__text, .flare-action-menu__badge"))).toBe(true);
    for (const item of exit) item.finish();
    await flushPromises();
    expect(menu.isConnected).toBe(false);
  });
});

it("restores a saved search with no entrance or catch-up animation", async () => {
  show(FlareModal, { placement: "start", restoring: true });
  await nextTick();
  expect(document.querySelector('[role="dialog"]')).toBeTruthy();
  expect(animations).toHaveLength(0);
});
