// @vitest-environment happy-dom
import { mount, flushPromises } from "@vue/test-utils";
import { defineComponent, h, nextTick, provide, reactive, ref, type Component } from "vue";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { flareKeyboardInset } from "../../shared/keyboard-inset";
import Composer from "./EnhancedComposer.vue";
import Preview from "./FlareComposerMediaPreview.vue";

const inset = ref(0);
const tokens = document.createElement("style");
tokens.textContent = ".composer-strip-slot,.composer-editor-area,.composer-input-row,.flare-send>span,.media-composer-preview img { --flare-transition-fast:117ms ease-out; --flare-transition-normal:213ms ease-out; }";
const media = Object.assign(new EventTarget(), { matches: false });
const animations: { element: HTMLElement; frames: Keyframe[]; duration: number; cancel: ReturnType<typeof vi.fn> }[] = [];
let view: ReturnType<typeof mount>;
function setup(props: Record<string, unknown>, component: Component = Composer) {
  view = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      provide(flareKeyboardInset, inset);
      return () => h(component, { ...props });
    },
  }), { attachTo: document.body });
  return view;
}
function reduce(value: boolean) {
  media.matches = value;
  media.dispatchEvent(new Event("change"));
}
beforeEach(() => {
  inset.value = 0;
  animations.length = 0;
  media.matches = false;
  vi.stubGlobal("matchMedia", () => media);
  document.head.append(tokens);
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
    const expanded = this.closest(".composer--input-expanded");
    const height = this.matches(".composer-strip-slot") ? (this.firstElementChild ? 56 : 0)
      : this.matches(".composer-editor-area, .composer-input-row") ? (expanded ? 210 : 44) : 0;
    return { height, width: 390, top: 0, bottom: height, left: 0, right: 390 } as DOMRect;
  });
  Object.defineProperty(HTMLElement.prototype, "animate", {
    configurable: true,
    value(this: HTMLElement, frames: Keyframe[], options: KeyframeAnimationOptions) {
      const cancel = vi.fn();
      animations.push({ element: this, frames, duration: Number(options.duration), cancel });
      return Object.assign(new EventTarget(), { cancel });
    },
  });
});
afterEach(() => {
  view?.unmount();
  tokens.remove();
  Reflect.deleteProperty(HTMLElement.prototype, "animate");
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

it("changes only the explicit minimum, preserving the field through typing, reversal and IME", async () => {
  const wrapper = setup({ modelValue: "draft" });
  const field = wrapper.get<HTMLTextAreaElement>("textarea");
  await field.setValue("draft\n新行");
  expect(animations).toHaveLength(0);
  const expand = wrapper.get(".composer-field-expand");
  await expand.trigger("click");
  await nextTick();
  expect(animations.map(a => a.duration)).toEqual([213, 213]);
  expect(animations[0].frames).toEqual([{ minHeight: "44px" }, { minHeight: "210px" }]);
  await expand.trigger("click");
  await nextTick();
  expect(animations.slice(2).map(a => a.duration)).toEqual([117, 117]);
  expect(animations[0].cancel).toHaveBeenCalledOnce();
  inset.value = 90;
  await nextTick();
  expect(animations[2].cancel).toHaveBeenCalledOnce();
  await expand.trigger("click");
  await nextTick();
  expect(animations).toHaveLength(4);
  expect(wrapper.get("textarea").element).toBe(field.element);
});

it("opens and collapses the empty strip slot, swaps target only, and drops the old cancel action immediately", async () => {
  const props = reactive({ replySender: "", replyId: "", editing: false, modelValue: "first" });
  const wrapper = setup(props);
  props.replySender = "Ada";
  props.replyId = "one";
  await flushPromises();
  expect(animations[0]?.frames).toEqual([{ height: "0px" }, { height: "56px" }]);
  expect(animations[0].duration).toBe(213);
  props.replyId = "two";
  await flushPromises();
  expect(animations[1]?.frames[0]).toEqual({ opacity: "var(--flare-opacity-peer)" });
  props.editing = true;
  await flushPromises();
  expect(animations[2].duration).toBe(117);
  props.modelValue = "typing";
  await flushPromises();
  expect(animations).toHaveLength(3);
  props.editing = false;
  props.replySender = "";
  await nextTick();
  expect(wrapper.find(".composer-reply-strip").exists()).toBe(false);
  await flushPromises();
  expect(animations[3]?.frames).toEqual([{ height: "56px" }, { height: "0px" }]);
  expect(animations[3].duration).toBe(117);
  reduce(true);
  expect(animations[3].cancel).toHaveBeenCalledOnce();
  reduce(false);
  inset.value = 270;
  props.editing = true;
  await flushPromises();
  expect(animations).toHaveLength(4);
});

it("settles immediately on thread changes, live reduced motion and automatic collapse", async () => {
  const props = reactive({ conversationKey: "a", replySender: "Ada" });
  const wrapper = setup(props);
  expect(animations).toHaveLength(0);
  await wrapper.get(".composer-field-expand").trigger("click");
  await nextTick();
  expect(animations).toHaveLength(2);
  props.conversationKey = "b";
  props.replySender = "";
  await flushPromises();
  expect(animations.every(a => a.cancel.mock.calls.length === 1)).toBe(true);
  reduce(true);
  await wrapper.get(".composer-field-expand").trigger("click");
  props.replySender = "Bob";
  await flushPromises();
  reduce(false);
  expect(animations).toHaveLength(2);
  expect(wrapper.get(".composer-reply-strip").text()).toContain("Bob");
});

it("disables send immediately and fades only the busy glyph without replaying on typing", async () => {
  const props = reactive({ modelValue: "", sending: false });
  const wrapper = setup(props);
  const send = wrapper.get(".flare-send");
  props.modelValue = "a";
  await nextTick();
  props.modelValue = "ab";
  await nextTick();
  expect(animations).toHaveLength(0);
  props.sending = true;
  await nextTick();
  expect(send.attributes("disabled")).toBeDefined();
  expect(send.attributes("aria-busy")).toBe("true");
  expect(animations).toHaveLength(1);
  expect(send.element.contains(animations[0].element)).toBe(true);
  expect(animations[0].element).not.toBe(send.element);
  expect(animations[0].duration).toBe(117);
  await send.trigger("click");
  expect(wrapper.getComponent(Composer).emitted("send")).toBeUndefined();
});

it.each(["image", "imageGroup"])("fades an asynchronous %s frame once, then cancels on removal", async kind => {
  vi.spyOn(HTMLImageElement.prototype, "complete", "get").mockReturnValue(false);
  const item = { id: "x", kind: "image", name: "test.png", previewUrl: "blob:image" };
  const props = reactive({ show: true, kind, items: kind === "image" ? [item] : [item, { ...item, id: "y" }] });
  setup(props, Preview);
  await flushPromises();
  const image = document.querySelector<HTMLImageElement>(".media-composer-preview img")!;
  expect(image).toBeTruthy();
  image.dispatchEvent(new Event("load"));
  image.dispatchEvent(new Event("load"));
  const frames = animations.filter(a => a.element === image);
  expect(frames).toHaveLength(1);
  expect(frames[0].duration).toBe(117);
  props.items = [];
  await nextTick();
  expect(frames[0].cancel).toHaveBeenCalledOnce();
});

it("keeps the cached thumbnail static", async () => {
  vi.spyOn(HTMLImageElement.prototype, "complete", "get").mockReturnValue(true);
  const item = { id: "x", kind: "image", name: "test.png", previewUrl: "blob:image" };
  setup({ show: true, kind: "image", items: [item] }, Preview);
  await flushPromises();
  const image = document.querySelector<HTMLImageElement>(".media-composer-preview img")!;
  image.dispatchEvent(new Event("load"));
  expect(animations.filter(a => a.element === image)).toHaveLength(0);
});

it("reserves single image and video space before decoding", () => {
  const source = readFileSync(resolve(__dirname, "FlareComposerMediaPreview.vue"), "utf8");
  expect(/\.media-composer-preview__hero video\s*\{[^}]*\sheight: min\(40dvh,/.test(source)).toBe(true);
});
