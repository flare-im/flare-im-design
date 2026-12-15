// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareProfileEditor from "./FlareProfileEditor.vue";
import FlareQRCard from "./FlareQRCard.vue";
import FlareDangerConfirm from "../scenes/FlareDangerConfirm.vue";

let view: ReturnType<typeof mount>;
const played: { el: HTMLElement; duration: number; cancel: ReturnType<typeof vi.fn> }[] = [];
const media = Object.assign(new EventTarget(), { matches: false });
const style = document.createElement("style");
style.textContent = ".flare-profile-editor__feedback, .flare-qr-card span, .flare-qr-card p, .flare-danger-confirm__error { --flare-transition-fast:118ms ease-out; --flare-transition-normal:211ms ease-out; }";
beforeEach(() => {
  played.length = 0;
  media.matches = false;
  document.head.append(style);
  vi.stubGlobal("matchMedia", () => media);
  Object.defineProperty(HTMLElement.prototype, "animate", {
    configurable: true,
    value(this: HTMLElement, _frames: Keyframe[], options: KeyframeAnimationOptions) {
      const cancel = vi.fn();
      played.push({ el: this, duration: Number(options.duration), cancel });
      return Object.assign(new EventTarget(), { cancel });
    },
  });
});
afterEach(() => {
  view.unmount();
  style.remove();
  Reflect.deleteProperty(HTMLElement.prototype, "animate");
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});
function setup(component: Component, props: Record<string, unknown>) {
  view = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(component, { ...props });
    },
  }), { attachTo: document.body });
}

it("only expands feedback below the profile fields, preserving focus and the draft", async () => {
  const props = reactive({ user: { id: "one", name: "Ada" }, busy: false, saveError: "" });
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
    return { height: this.querySelector(".flare-status-banner") ? 48 : 0 } as DOMRect;
  });
  setup(FlareProfileEditor, props);
  const field = view.get<HTMLInputElement>("input");
  field.element.focus();
  await field.setValue("Ada B");
  props.busy = true;
  await nextTick();
  field.element.blur();
  props.busy = false;
  props.saveError = "Retry later";
  await flushPromises();
  const feedback = view.get(".flare-profile-editor__feedback");
  expect(feedback.get('[role="status"]').text()).toContain("Retry later");
  expect(view.get("textarea").element.compareDocumentPosition(feedback.element) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
  expect(document.activeElement).toBe(field.element);
  expect(field.element.value).toBe("Ada B");
  expect(played.map(a => a.duration)).toEqual([211]);
  props.saveError = "";
  await flushPromises();
  expect(feedback.find('[role="status"]').exists()).toBe(false);
  expect(played.at(-1)?.duration).toBe(118);
  media.matches = true;
  media.dispatchEvent(new Event("change"));
  expect(played.at(-1)?.cancel).toHaveBeenCalledOnce();
  props.saveError = "Still unavailable";
  await flushPromises();
  expect(feedback.text()).toContain(props.saveError);
  expect(played).toHaveLength(2);
});

it("refreshes once before the next render and never lets the old code act during rotation", async () => {
  const onRefresh = vi.fn(() => { props.phase = "refreshing"; });
  const props = reactive({ name: "Ada", qrPayload: "one", phase: "ready", onRefresh, onSave: vi.fn() });
  setup(FlareQRCard, props);
  const button = view.get<HTMLButtonElement>(".flare-qr-card__refresh");
  button.element.click();
  button.element.click();
  view.get<HTMLButtonElement>(".flare-qr-card__save").element.click();
  expect(onRefresh).toHaveBeenCalledOnce();
  expect(props.onSave).not.toHaveBeenCalled();
  await nextTick();
  expect(view.find(".flare-qr-card__code").exists()).toBe(false);
  expect(view.find(".flare-qr-card__actions").exists()).toBe(false);
});

it("changes one QR symbol immediately, animating only the live status or hint", async () => {
  const props = reactive({ name: "Ada", qrPayload: "one", phase: "ready", refreshInMs: 100 });
  setup(FlareQRCard, props);
  expect(played).toHaveLength(0);
  props.phase = "refreshing";
  await nextTick();
  expect(played.map(a => a.duration)).toEqual([118]);
  expect(played[0].el.closest(".flare-empty__title")).toBeTruthy();
  props.qrPayload = "two";
  props.phase = "ready";
  await nextTick();
  expect(view.findAll(".flare-qr-card__code")).toHaveLength(1);
  expect(played[1]?.el).toBe(view.get(".flare-qr-card__hint").element);
  props.refreshInMs = 1;
  await nextTick();
  expect(played).toHaveLength(2);
  expect(view.get(".flare-qr-card__code").element.getAttribute("style")).not.toContain("opacity");
});

it("fades only the current confirmation failure, never an outgoing reason or action", async () => {
  const props = reactive({ open: true, title: "Confirm", description: "This device", error: "" });
  setup(FlareDangerConfirm, props);
  props.error = "Retry";
  await flushPromises();
  const alert = document.querySelector(".flare-danger-confirm__error");
  expect(alert?.textContent).toBe("Retry");
  expect(played.filter(a => a.el === alert).map(a => a.duration)).toEqual([118]);
  props.error = "";
  await nextTick();
  expect(document.querySelector(".flare-danger-confirm__error")).toBeNull();
});
