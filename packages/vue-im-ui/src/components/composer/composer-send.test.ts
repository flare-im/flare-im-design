// @vitest-environment happy-dom
import { afterEach, expect, it } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { mount } from "@vue/test-utils";
import vectors from "../../../../../spec/composer-send-vectors.json";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";
import Composer from "./EnhancedComposer.vue";

let host: ReturnType<typeof mount>;
afterEach(() => host.unmount());

function phone(text: string, id?: string) {
  const props = reactive({
    formFactor: "mobile", modelValue: text, richMode: id === "format",
    editing: id === "edit", sending: false, statusHint: "",
    replyPreview: id === "reply" ? "question" : "",
    "onUpdate:modelValue": (next: string) => { props.modelValue = next; },
  });
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      useFlarePlatformProvider({ capabilities: { pointer: "coarse" } });
      return () => h(Composer as Component, props, {
        "media-panel": () => h("button", { class: "emoji-picker" }, "🙂"),
      });
    },
  }), { attachTo: document.body });
  const composer = host.findComponent(Composer);
  const editor = () => composer.get<HTMLElement>("textarea, .composer-rich-markdown-input__editable").element;
  editor().focus();
  return { composer, editor, props };
}

it.each(vectors.cases)("phone composer after send — $id", async ({ id, text, expected }) => {
  const { composer, editor, props } = phone(text, id);
  const input = editor();
  const visible = (selector: string) => composer.find(selector).exists();
  const expanded = () => composer.get(".composer-field-expand").attributes("aria-expanded") === "true";
  const mention = '[role="listbox"]';
  const format = '.composer-format-strip [role="radiogroup"]';
  if (id === "emoji") {
    await composer.get(".composer-toolbar__emoji").trigger("click");
    expect(visible(".emoji-picker")).toBe(true);
    expect(document.activeElement).not.toBe(input);
  } else if (id === "expanded") {
    await composer.get(".composer-field-expand").trigger("click");
    expect(expanded()).toBe(true);
  } else if (id === "mention") {
    await composer.get('[aria-label="@"]').trigger("click");
    expect(visible(mention)).toBe(true);
  } else if (id === "format") {
    await composer.get(".composer-heading-select").trigger("click");
    expect(visible(format)).toBe(true);
  } else if (id === "reply" || id === "edit") {
    expect(visible(".composer-reply-strip")).toBe(true);
  }

  const send = composer.get(".composer-toolbar__send");
  const down = new PointerEvent("pointerdown", { bubbles: true, cancelable: true, pointerType: "touch" });
  send.element.dispatchEvent(down);
  expect(down.defaultPrevented).toBe(true);
  if (expected.keyboard) expect(document.activeElement).toBe(input);
  expect(composer.emitted("send")).toBeUndefined();
  await send.trigger("click");
  expect(composer.emitted("send")).toEqual([[text]]);

  // The host owns reply and edit acceptance and restores a draft it couldn't build.
  if (id === "reply") props.replyPreview = "";
  if (id === "edit") {
    props.sending = true;
    await nextTick();
    expect(input.hasAttribute("disabled")).toBe(false);
    const change = new InputEvent("beforeinput", { bubbles: true, cancelable: true, data: "x" });
    input.dispatchEvent(change);
    expect(change.defaultPrevented).toBe(true);
    props.sending = false;
    props.editing = false;
    props.modelValue = "";
  }
  if (id === "rejected") {
    props.statusHint = "请重试";
    props.modelValue = text;
  }
  await nextTick();
  expect(props.modelValue).toBe(expected.text);
  const current = editor();
  expect(current instanceof HTMLTextAreaElement ? current.value : current.textContent).toBe(expected.text);
  if (expected.keyboard !== undefined) {
    expect(current === input).toBe(true);
    expect(document.activeElement === input).toBe(expected.keyboard);
  }
  if (expected.expanded !== undefined) expect(expanded()).toBe(expected.expanded);
  if (expected.emoji !== undefined) expect(visible(".emoji-picker")).toBe(expected.emoji);
  if (expected.mention !== undefined) expect(visible(mention)).toBe(expected.mention);
  if (expected.format !== undefined) expect(visible(format)).toBe(expected.format);
  if (expected.reply !== undefined) expect(visible(".composer-reply-strip")).toBe(expected.reply);
  if (expected.editing !== undefined) expect(visible(".composer-reply-strip--edit")).toBe(expected.editing);
  if (id === "rejected") expect(composer.get('[role="status"]').text()).toBe(props.statusHint);
});

it("keeps the focused inline emoji editor until blur when its last emoji is sent", async () => {
  const { composer, editor } = phone("hello [smile]");
  const input = editor();
  await composer.get(".composer-toolbar__send").trigger("click");
  expect(input.isConnected).toBe(true);
  expect(document.activeElement).toBe(input);
  expect(input.textContent).toBe("");
  input.blur();
  await nextTick();
  expect(editor()).toBeInstanceOf(HTMLTextAreaElement);
});

it("resets the plain text and accepts another IME commit on the same node", async () => {
  const { composer, editor, props } = phone("first");
  const input = composer.get("textarea");
  composer.vm.resetInput();
  await nextTick();
  expect(editor() === input.element).toBe(true);
  expect(input.element.value).toBe("");
  await input.trigger("compositionstart");
  await input.setValue("你好");
  await input.trigger("compositionend");
  expect(props.modelValue).toBe("你好");
  expect(document.activeElement).toBe(input.element);
});
