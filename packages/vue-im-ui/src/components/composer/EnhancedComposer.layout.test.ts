// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, type Component } from "vue";
import { compileStyle } from "vue/compiler-sfc";
import { flushPromises, mount } from "@vue/test-utils";
import Composer from "./EnhancedComposer.vue";
import EmojiPicker from "./EmojiStickerPicker/index.vue";
import { composerNeedsTwoRows } from "./enhanced/useComposerRows";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";

const wrappers: ReturnType<typeof mount>[] = [];
function setup(props: Record<string, unknown> = {}, withPicker = false) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(Composer as Component, props, withPicker
        ? { "media-panel": () => h(EmojiPicker, { activeTab: "emoji" }) }
        : {});
    },
  }), { attachTo: document.body });
  wrappers.push(host);
  return host.findComponent(Composer);
}

type Box = Partial<Pick<DOMRect, "width" | "top" | "left" | "right" | "bottom">>;
/** Lays the composer out by class: happy-dom has no layout of its own. */
function stubLayout(box: (element: HTMLElement) => Box) {
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
    const { width = 0, top = 0, left = 0, right = left + width, bottom = top } = box(this);
    return { width, height: bottom - top, top, left, right, bottom, x: left, y: top, toJSON: () => ({}) } as DOMRect;
  });
}

beforeEach(() => {
  vi.stubGlobal("requestAnimationFrame", (callback: FrameRequestCallback) => { callback(0); return 1; });
});
afterEach(() => { wrappers.splice(0).forEach((w) => w.unmount()); vi.unstubAllGlobals(); vi.restoreAllMocks(); });

function mountComposerStyle(scopeId: string) {
  // Vitest omits SFC styles. Compile the actual scoped rules, including :deep().
  const filename = resolve(__dirname, "composer-studio.css");
  const style = document.createElement("style");
  style.textContent = readFileSync(resolve(__dirname, "../../../../../tokens/dist/tokens.css"), "utf8")
    + compileStyle({ filename, id: scopeId, scoped: true, source: readFileSync(filename, "utf8") }).code;
  document.head.append(style);
  return style;
}

it.each([
  ["mobile", 320, "24px"],
  ["desktop", 320, "20px"],
  ["mobile", 1024, "20px"],
  ["desktop", 1024, "20px"],
] as const)("sizes the %s composer glyphs at %ipx", async (formFactor, width, glyph) => {
  stubLayout(() => ({ width }));
  const composer = setup({ formFactor, capabilities: { mentions: false }, sendVoiceHandler: vi.fn() });
  await nextTick();
  const style = mountComposerStyle(composer.vm.$options.__scopeId);
  try {
    const buttons = composer.findAll(".composer-toolbar button");
    expect(buttons).toHaveLength(6);
    for (const button of buttons) {
      const svg = getComputedStyle(button.get("svg").element);
      expect([svg.width, svg.height]).toEqual([glyph, glyph]);
    }
  } finally {
    style.remove();
  }
});

it("uses the same Lucide resize glyph in the field and toolbar", async () => {
  const composer = setup({ toolbarPresentation: "expanded" });
  const field = composer.get(".composer-field-expand");
  const toolbar = composer.get(".composer-expand");
  for (const glyph of ["Expand", "Shrink"]) {
    for (const button of [field, toolbar]) {
      expect(button.get("svg").attributes()).toMatchObject({
        "data-flare-glyph": glyph, "stroke-width": "1.75", "stroke-linecap": "round",
        "stroke-linejoin": "round", fill: "none", stroke: "currentColor",
      });
    }
    await field.trigger("click");
  }
});

describe("composer rows (P6-1)", () => {
  it("stays on one row while the text fits beside the buttons and breaks for a newline", () => {
    expect(composerNeedsTwoRows({ textWidth: 400, containerWidth: 600, buttonAreaWidth: 200, hasLineBreak: false })).toBe(false);
    expect(composerNeedsTwoRows({ textWidth: 401, containerWidth: 600, buttonAreaWidth: 200, hasLineBreak: false })).toBe(true);
    expect(composerNeedsTwoRows({ textWidth: 10, containerWidth: 600, buttonAreaWidth: 200, hasLineBreak: true })).toBe(true);
  });

  it("measures the draft and keeps the same focused editor across the switch, whatever its length", async () => {
    // One character draws 5px; the one-row chrome adds 20px; each toolbar key takes 34px.
    stubLayout((element) => {
      if (element.classList.contains("composer")) return { width: 900 };
      if (element.classList.contains("composer-editor-area")) return { width: 600 };
      if (element.classList.contains("composer-row-measure")) return { width: (element.textContent ?? "").length * 5 + 20 };
      if (element.parentElement?.classList.contains("composer-toolbar")) return { width: 34 };
      return {};
    });
    const wrapper = setup();
    const keys = wrapper.get(".composer-toolbar").element.children.length;
    const fits = Math.floor((600 - keys * 34 - 20) / 5);
    const input = wrapper.get<HTMLTextAreaElement>("textarea");
    input.element.focus();
    // Far past the old 56-character rule, and still one row while it fits.
    await input.setValue("字".repeat(fits));
    expect(fits).toBeGreaterThan(56);
    expect(wrapper.classes()).not.toContain("composer--multiline");
    await input.setValue("字".repeat(fits + 1));
    expect(wrapper.classes()).toContain("composer--multiline");
    expect(wrapper.get("textarea").element).toBe(input.element);
    expect(document.activeElement).toBe(input.element);
    await input.setValue("字".repeat(fits));
    expect(wrapper.classes()).not.toContain("composer--multiline");
    await input.setValue("短\n行");
    expect(wrapper.classes()).toContain("composer--multiline");
    expect(document.activeElement).toBe(input.element);
  });

  it("no longer forces two rows for a reply, rich mode or an enlarged input", async () => {
    stubLayout((element) => (element.classList.contains("composer-editor-area") ? { width: 600 } : element.classList.contains("composer") ? { width: 900 } : {}));
    const wrapper = setup({ replySender: "周屿", replyPreview: "看一下", richMode: true });
    await nextTick();
    expect(wrapper.classes()).not.toContain("composer--multiline");
    await wrapper.get(".composer-expand, .composer-field-expand").trigger("click");
    expect(wrapper.classes()).toContain("composer--input-expanded");
    expect(wrapper.classes()).not.toContain("composer--multiline");
  });
});

describe("composer focus line (P6-2)", () => {
  it("strengthens the line for pointer focus and draws the brand line for keyboard focus", async () => {
    const wrapper = setup();
    const input = wrapper.get<HTMLTextAreaElement>("textarea");
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Tab", bubbles: true }));
    input.element.focus();
    await nextTick();
    expect(wrapper.classes()).toContain("composer--focus-keyboard");
    // Typing does not turn it into a different focus; a click inside the editor does.
    input.element.dispatchEvent(new KeyboardEvent("keydown", { key: "a", bubbles: true }));
    await nextTick();
    expect(wrapper.classes()).toContain("composer--focus-keyboard");
    input.element.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    await nextTick();
    expect(wrapper.classes()).toContain("composer--focus-pointer");
    input.element.blur();
    await nextTick();
    expect(wrapper.classes()).not.toContain("composer--focus-pointer");
    expect(wrapper.classes()).not.toContain("composer--focus-keyboard");
    document.body.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    input.element.focus();
    await nextTick();
    expect(wrapper.classes()).toContain("composer--focus-pointer");
  });
});

describe("composer popovers (P6-4, P6-5)", () => {
  const layout = (element: HTMLElement): Box => {
    if (element.classList.contains("composer")) return { width: 800, top: 860, bottom: 920, left: 0 };
    if (element.classList.contains("composer-toolbar__emoji")) return { width: 34, top: 870, left: 600 };
    if (element.classList.contains("composer-toolbar__more")) return { width: 34, top: 870, left: 700 };
    return {};
  };

  it("opens the emoji panel upward from its key, takes focus, and gives it back on Escape", async () => {
    stubLayout(layout);
    const wrapper = setup({ formFactor: "desktop" }, true);
    const trigger = wrapper.get(".composer-toolbar__emoji");
    await trigger.trigger("click");
    await flushPromises();
    const surface = wrapper.get(".composer-media-surface");
    expect(surface.classes()).toContain("composer-popover");
    const style = surface.attributes("style") ?? "";
    expect(style).not.toContain("--composer-panel-bottom");
    expect(style).toContain("--composer-panel-end: 166px");
    expect(style).toContain("--composer-panel-room: 870px");
    expect(document.activeElement).toBe(wrapper.get(".mode-tab").element);

    await wrapper.get(".mode-tab").trigger("keydown", { key: "Escape" });
    await flushPromises();
    expect(wrapper.emitted("toggle-panel")?.at(-1)).toEqual([null]);
    expect(wrapper.find(".composer-media-surface").exists()).toBe(false);
    expect(document.activeElement).toBe(trigger.element);
  });

  it("closes on a click outside, the editor included, and returns focus only when nothing else took it", async () => {
    stubLayout(layout);
    const wrapper = setup({ formFactor: "desktop" }, true);
    const trigger = wrapper.get(".composer-toolbar__emoji");
    await trigger.trigger("click");
    await flushPromises();
    (document.activeElement as HTMLElement).blur();
    document.body.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    await flushPromises();
    expect(wrapper.find(".composer-media-surface").exists()).toBe(false);
    expect(document.activeElement).toBe(trigger.element);

    await trigger.trigger("click");
    await flushPromises();
    const input = wrapper.get<HTMLTextAreaElement>("textarea");
    input.element.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    input.element.focus();
    await flushPromises();
    expect(wrapper.find(".composer-media-surface").exists()).toBe(false);
    expect(document.activeElement).toBe(input.element);
  });

  it("keeps the narrow composer's inline panels", async () => {
    const wrapper = setup({ formFactor: "mobile" }, true);
    await wrapper.get(".composer-toolbar__emoji").trigger("click");
    expect(wrapper.get(".composer-media-surface").classes()).not.toContain("composer-popover");
  });

  it.each([
    ["mobile", 390, true],
    ["mobile", 900, false],
    ["desktop", 390, false],
  ] as const)("keeps the + heading accessible and skips its row only on phones (%s, %ipx)", async (formFactor, width, spokenOnly) => {
    stubLayout(() => ({ width }));
    const wrapper = setup({ formFactor, actions: [{ id: "file" }] });
    await nextTick();
    await wrapper.get(".composer-toolbar__more").trigger("click");
    const heading = wrapper.get(".composer-more-surface h3");
    expect(heading.text()).toBe("聊天工具");
    expect(heading.classes()).toContain("composer-more-heading");
    const style = mountComposerStyle(wrapper.vm.$options.__scopeId);
    try {
      expect(getComputedStyle(heading.element).position === "absolute").toBe(spokenOnly);
    } finally {
      style.remove();
    }
  });

  it("walks the + grid with the arrow keys, passing over a disabled tile, and Escape returns to +", async () => {
    stubLayout(layout);
    const actions = ["a", "b", "c", "d", "e", "f"].map((id) => ({ id, label: id.toUpperCase(), enabled: id !== "b" }));
    const wrapper = setup({ formFactor: "desktop", actions }, false);
    const trigger = wrapper.get(".composer-toolbar__more");
    await trigger.trigger("click");
    await flushPromises();
    expect(wrapper.get(".composer-more-surface").classes()).toContain("composer-popover");
    const focused = () => (document.activeElement as HTMLElement).dataset.actionId;
    expect(focused()).toBe("a");
    await wrapper.get('[data-action-id="a"]').trigger("keydown", { key: "ArrowRight" });
    expect(focused()).toBe("c");
    await wrapper.get('[data-action-id="c"]').trigger("keydown", { key: "ArrowLeft" });
    expect(focused()).toBe("a");
    await wrapper.get('[data-action-id="a"]').trigger("keydown", { key: "ArrowDown" });
    expect(focused()).toBe("e");
    await wrapper.get('[data-action-id="e"]').trigger("keydown", { key: "ArrowDown" });
    expect(focused()).toBe("e");
    await wrapper.get('[data-action-id="e"]').trigger("keydown", { key: "Escape" });
    await flushPromises();
    expect(wrapper.find(".composer-more-surface").exists()).toBe(false);
    expect(document.activeElement).toBe(trigger.element);
  });
});

it.each(["mobile", "desktop"])("paints the %s panel once and keeps the editor mounted through a fast swap", async formFactor => {
  stubLayout(el => el.matches(".composer-surface") ? { bottom: 270 } : { width: formFactor === "mobile" ? 390 : 900 });
  const frames: { from: Keyframe; ms: number; cancel: ReturnType<typeof vi.fn> }[] = [];
  const original = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "animate");
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  const read = CSSStyleDeclaration.prototype.getPropertyValue;
  vi.spyOn(CSSStyleDeclaration.prototype, "getPropertyValue").mockImplementation(function(this: CSSStyleDeclaration, key) {
    if (key === "--flare-transition-fast") return "150ms ease";
    if (key === "--flare-transition-normal") return "200ms ease";
    return read.call(this, key);
  });
  Object.defineProperty(HTMLElement.prototype, "animate", { configurable: true, value(this: HTMLElement, [from]: Keyframe[], { duration }: { duration: number }) {
    const animation = Object.assign(new EventTarget(), { cancel: vi.fn() });
    if (this.matches(".composer-surface")) frames.push({ from, ms: duration, cancel: animation.cancel });
    return animation;
  } });
  try {
    const view = setup({ formFactor, actions: [{ id: "file" }] }, true);
    const field = view.get("textarea").element;
    await view.get(".composer-toolbar__emoji").trigger("click");
    await flushPromises();
    if (formFactor === "mobile") {
      expect(frames[0]?.ms).toBe(200);
      expect(frames[0]?.from.opacity).toBe("var(--flare-opacity-tray)");
      expect(frames[0]?.from.translate).toContain("tray-max-offset");
    } else {
      expect(frames[0]?.ms).toBe(150);
      expect(frames[0]?.from.scale).toBe("var(--flare-size-component-tool-panel-scale)");
    }
    await view.get(".composer-toolbar__more").trigger("click");
    await flushPromises();
    expect(frames[1]?.ms).toBe(150);
    if (formFactor === "mobile") expect(frames[1]?.from.translate).toBeUndefined();
    media.matches = true;
    media.dispatchEvent(new Event("change"));
    expect(frames[1]?.cancel).toHaveBeenCalledOnce();
    await view.get(".composer-toolbar__emoji").trigger("click");
    expect(frames).toHaveLength(2);
    expect(view.get("textarea").element).toBe(field);
  } finally {
    if (original) Object.defineProperty(HTMLElement.prototype, "animate", original);
    else Reflect.deleteProperty(HTMLElement.prototype, "animate");
  }
});

it("keeps the whole expanded phone field in flow when motion is disabled", async () => {
  stubLayout(() => ({ width: 390 }));
  const composer = setup({ formFactor: "mobile" });
  const style = mountComposerStyle(composer.vm.$options.__scopeId);
  try {
    await composer.get(".composer-field-expand").trigger("click");
    expect(composer.classes()).toContain("composer--input-expanded");
    expect(getComputedStyle(composer.get(".composer-field").element).flexShrink).toBe("0");
  } finally { style.remove(); }
});

describe("desktop bottom-right toolbar alignment (B-11: C-01~C-06)", () => {
  const desktopLayout = (element: HTMLElement): Box => {
    if (element.classList.contains("composer")) return { width: 900, top: 820, bottom: 900, left: 0 };
    if (element.classList.contains("composer-editor-area")) return { width: 860 };
    if (element.classList.contains("composer-toolbar__emoji")) return { width: 34, top: 850, left: 660 };
    if (element.parentElement?.classList.contains("composer-toolbar")) return { width: 34 };
    return {};
  };

  it("C-01: keeps empty desktop toolbar right-aligned with no split margin on send", async () => {
    stubLayout(desktopLayout);
    const composer = setup({ formFactor: "desktop", toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    await nextTick();
    const style = mountComposerStyle(composer.vm.$options.__scopeId);
    try {
      const toolbar = composer.get(".composer-toolbar").element as HTMLElement;
      const send = composer.get(".composer-toolbar__send").element as HTMLElement;
      expect(composer.classes()).toContain("composer--wide");
      expect(composer.classes()).not.toContain("composer--multiline");
      expect(getComputedStyle(toolbar).justifyContent).toBe("flex-end");
      expect(getComputedStyle(toolbar).flexWrap).toBe("nowrap");
      expect(getComputedStyle(toolbar).columnGap).toBe("2px");
      expect(getComputedStyle(send).marginInlineStart).not.toBe("auto");
    } finally { style.remove(); }
  });

  it("C-02: ignores 1px subpixel max-content rounding so short CJK drafts stay on one row", async () => {
    stubLayout((element) => {
      if (element.classList.contains("composer")) return { width: 780 };
      if (element.classList.contains("composer-editor-area")) return { width: 748 };
      if (element.classList.contains("composer-row-measure")) return { width: 96.2 };
      if (element.parentElement?.classList.contains("composer-toolbar")) return { width: 34 };
      return {};
    });
    const composer = setup({ formFactor: "desktop", toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    await nextTick();
    const mirror = composer.get(".composer-row-measure").element as HTMLElement;
    let clientW = 96;
    let scrollW = 97;
    Object.defineProperty(mirror, "clientWidth", { configurable: true, get: () => clientW });
    Object.defineProperty(mirror, "scrollWidth", { configurable: true, get: () => scrollW });

    const input = composer.get<HTMLTextAreaElement>("textarea");
    await input.setValue("奥迪发1");
    await nextTick();
    expect(composer.classes()).not.toContain("composer--multiline");

    // Genuine overflow (> 1px) still switches to two rows cleanly.
    clientW = 500;
    scrollW = 520;
    await input.setValue("奥迪发1超长内容");
    await nextTick();
    expect(composer.classes()).toContain("composer--multiline");
  });

  it("C-03: keeps multiline desktop toolbar buttons grouped bottom-right without splitting send", async () => {
    stubLayout(desktopLayout);
    const composer = setup({ formFactor: "desktop", toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    await composer.get<HTMLTextAreaElement>("textarea").setValue("第一行\n第二行");
    await nextTick();
    const style = mountComposerStyle(composer.vm.$options.__scopeId);
    try {
      const toolbar = composer.get(".composer-toolbar").element as HTMLElement;
      const send = composer.get(".composer-toolbar__send").element as HTMLElement;
      expect(composer.classes()).toContain("composer--multiline");
      expect(getComputedStyle(toolbar).gridColumn).toBe("1");
      expect(getComputedStyle(toolbar).justifyContent).toBe("flex-end");
      expect(getComputedStyle(toolbar).width).toBe("100%");
      expect(getComputedStyle(send).marginInlineStart).not.toBe("auto");
    } finally { style.remove(); }
  });

  it("C-04 & C-05: fixes expanded desktop editor to full-width above bottom-right toolbar with rich strip and popover", async () => {
    stubLayout(desktopLayout);
    const composer = setup({ formFactor: "desktop", toolbarPresentation: "expanded", richMode: true, sendVoiceHandler: vi.fn() }, true);
    await composer.get(".composer-expand").trigger("click");
    await nextTick();
    const style = mountComposerStyle(composer.vm.$options.__scopeId);
    try {
      const toolbar = composer.get(".composer-toolbar").element as HTMLElement;
      const send = composer.get(".composer-toolbar__send").element as HTMLElement;
      const area = composer.get(".composer-editor-area").element as HTMLElement;
      expect(composer.classes()).toContain("composer--input-expanded");
      expect(getComputedStyle(area).gridTemplateColumns).toBe("minmax(0, 1fr)");
      expect(getComputedStyle(toolbar).gridColumn).toBe("1");
      expect(getComputedStyle(toolbar).justifyContent).toBe("flex-end");
      expect(getComputedStyle(toolbar).alignSelf).toBe("end");
      expect(getComputedStyle(send).marginInlineStart).not.toBe("auto");

      await composer.get(".composer-toolbar__emoji").trigger("click");
      await flushPromises();
      expect(composer.get(".composer-media-surface").classes()).toContain("composer-popover");
    } finally { style.remove(); }
  });

  it("C-06: keeps narrow desktop bottom-right while preserving phone touch space-between layout", async () => {
    stubLayout(() => ({ width: 450 }));
    const narrowDesktop = setup({ formFactor: "desktop", sendVoiceHandler: vi.fn() });
    await nextTick();
    let style = mountComposerStyle(narrowDesktop.vm.$options.__scopeId);
    try {
      const toolbar = narrowDesktop.get(".composer-toolbar").element as HTMLElement;
      const send = narrowDesktop.get(".composer-toolbar__send").element as HTMLElement;
      expect(narrowDesktop.classes()).not.toContain("composer--phone");
      expect(getComputedStyle(toolbar).justifyContent).toBe("flex-end");
      expect(getComputedStyle(send).marginInlineStart).not.toBe("auto");
    } finally {
      style.remove();
    }

    stubLayout(() => ({ width: 390 }));
    const phone = setup({ formFactor: "mobile", sendVoiceHandler: vi.fn() });
    await nextTick();
    style = mountComposerStyle(phone.vm.$options.__scopeId);
    try {
      const toolbar = phone.get(".composer-toolbar").element as HTMLElement;
      expect(phone.classes()).toContain("composer--phone");
      expect(getComputedStyle(toolbar).justifyContent).toBe("space-between");
      expect(getComputedStyle(toolbar).flexWrap).toBe("wrap");
    } finally {
      style.remove();
    }
  });
});
