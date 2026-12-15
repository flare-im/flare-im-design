// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, reactive } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareProgressBar from "../general/FlareProgressBar.vue";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import VideoPlayerModal from "../message-preview/VideoPlayerModal.vue";
import FlareVoicePlayer from "./FlareVoicePlayer.vue";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

afterEach(() => { vi.unstubAllGlobals(); vi.restoreAllMocks(); });

it("pauses a loop offscreen or in background, disconnects at real progress, and does not smooth bytes", async () => {
  let observe!: (entries: { isIntersecting: boolean }[]) => void;
  const disconnect = vi.fn();
  vi.stubGlobal("IntersectionObserver", class {
    constructor(cb: typeof observe) { observe = cb; }
    observe() {}
    disconnect = disconnect;
  });
  const bar = mount(FlareProgressBar, { attachTo: document.body });
  const state = () => bar.element.style.getPropertyValue("--flare-loop-state");
  try {
    expect(state()).toBe("paused");
    observe([{ isIntersecting: true }]);
    expect(state()).toBe("running");
    const hidden = vi.spyOn(document, "hidden", "get").mockReturnValue(true);
    document.dispatchEvent(new Event("visibilitychange"));
    expect(state()).toBe("paused");
    hidden.mockReturnValue(false);
    document.dispatchEvent(new Event("visibilitychange"));
    expect(state()).toBe("running");
    observe([{ isIntersecting: false }]);
    expect(state()).toBe("paused");
    await bar.setProps({ value: 0.61 });
    expect(disconnect).toHaveBeenCalledOnce();
    expect(bar.attributes("aria-valuenow")).toBe("61");
    expect(state()).toBe("");
  } finally { bar.unmount(); }
});

it.each(["image", "video"])("does not invent a percentage for a %s transfer", async kind => {
  const props = reactive({ show: true, downloading: true, progressPct: undefined as number | undefined });
  const view = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => kind === "image" ? h(ImagePreviewModal, { imageSrc: "blob:one", ...props })
      : h(VideoPlayerModal, { videoSrc: "blob:clip", onDownload: () => {}, ...props });
  } }), { attachTo: document.body });
  try {
    await flushPromises();
    const progress = () => document.querySelector('[role="progressbar"]')!;
    expect(progress().hasAttribute("aria-valuenow")).toBe(false);
    expect(progress().getAttribute("aria-valuetext")).toBeTruthy();
    props.progressPct = 42;
    await flushPromises();
    expect(progress().getAttribute("aria-valuenow")).toBe("42");
    props.progressPct = NaN;
    await flushPromises();
    expect(progress().hasAttribute("aria-valuenow")).toBe(false);
    expect(document.body.textContent).not.toContain("NaN%");
  } finally { view.unmount(); }
});

it("changes play intent immediately, expands only supplied text and forgets it on withdrawal", async () => {
  const props = reactive({ durationLabel: "0:50", progress: 0, playing: false, transcriptOpen: false, transcript: "Supplied" });
  const view = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlareVoicePlayer, props);
  } }), { attachTo: document.body });
  const original = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "animate");
  const read = CSSStyleDeclaration.prototype.getPropertyValue;
  vi.spyOn(CSSStyleDeclaration.prototype, "getPropertyValue").mockImplementation(function(this: CSSStyleDeclaration, key) {
    if (key === "--flare-transition-fast") return "150ms ease";
    if (key === "--flare-transition-normal") return "200ms ease";
    return read.call(this, key);
  });
  const paint = vi.fn(() => Object.assign(new EventTarget(), { cancel: vi.fn() }));
  Object.defineProperty(HTMLElement.prototype, "animate", { value: paint, configurable: true });
  try {
    const key = view.get(".flare-voice-player__play");
    const before = key.attributes("aria-label");
    props.playing = true;
    await flushPromises();
    expect(key.attributes("aria-label")).not.toBe(before);
    expect(paint).toHaveBeenCalledOnce();
    props.progress = 0.45;
    await flushPromises();
    expect(paint).toHaveBeenCalledOnce();
    props.transcriptOpen = true;
    await flushPromises();
    expect(view.get(".flare-voice-player__tr-toggle").attributes("aria-expanded")).toBe("true");
    expect(paint).toHaveBeenLastCalledWith(expect.anything(), expect.objectContaining({ duration: 200 }));
    props.transcript = "";
    await flushPromises();
    expect(view.text()).not.toContain("Supplied");
  } finally {
    view.unmount();
    if (original) Object.defineProperty(HTMLElement.prototype, "animate", original);
    else Reflect.deleteProperty(HTMLElement.prototype, "animate");
  }
});

it.each(["../general/FlareProgressBar.vue", "standalone/FlareFileMessage.vue", "../../design-system/styles/chat/message-bubble.css"])(
  "uses refreshLoop only for indeterminate movement in %s", file => {
    const source = readFileSync(resolve(__dirname, file), "utf8");
    expect(source).not.toMatch(/transition:\s*width/);
    expect(source).toContain("var(--flare-transition-refresh-loop)");
    expect(source).toContain("var(--flare-loop-state");
  },
);
