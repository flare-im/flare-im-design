// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";
import { platformOk, type FlarePlatformAdapter } from "../../shared/platform/contract";
import Composer from "./EnhancedComposer.vue";
import ComposerMoreSurface from "./ComposerMoreSurface.vue";

const offline = "网络已断开，恢复连接后可发送";
const hosts: ReturnType<typeof mount>[] = [];
function setup(props: Record<string, unknown>, adapter: FlarePlatformAdapter = {}, locale = "zh-CN") {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider(locale);
      useFlarePlatformProvider({ adapter });
      return () => h(Composer as Component, props);
    },
  }), { attachTo: document.body });
  hosts.push(host);
  return host.getComponent(Composer);
}
afterEach(() => {
  hosts.splice(0).forEach((host) => host.unmount());
  vi.restoreAllMocks();
});

it.each(["mobile", "desktop"])("explains offline actions and refreshes the open %s panel without losing restrictions", async (formFactor) => {
  const props = reactive({
    formFactor, sendBlocked: false, sendVoiceHandler: vi.fn(), richMode: true,
    actions: [
      { id: "file" }, { id: "voice" }, { id: "camera" },
      { id: "plugin:poll", label: "投票" }, { id: "custom", label: "审批", enabled: false, disabledReason: "无权限" },
    ],
  });
  const pickFiles = vi.fn();
  const wrapper = setup(props, { pickFiles });
  await wrapper.get(".composer-toolbar__more").trigger("click");
  const surface = wrapper.getComponent(ComposerMoreSurface);
  const before = surface.props("actions")[0]!;
  props.sendBlocked = true;
  await nextTick();
  expect(wrapper.get(".composer-status-hint").text()).toBe(offline);
  expect(wrapper.get('[data-action-id="voice"]').attributes("disabled")).toBeUndefined();
  const disabled = wrapper.findAll('[data-action-id]:not([data-action-id="voice"]), .composer-toolbar__image, .composer-toolbar__send, .composer-format-button--image');
  expect(disabled).toHaveLength(7);
  for (const button of disabled) {
    expect(button.attributes("disabled")).toBeDefined();
    expect(button.attributes("aria-description")).toBe(button.attributes("data-action-id") === "custom" ? "无权限" : offline);
    await button.trigger("click");
  }
  expect(wrapper.get(".composer-format-button--bold").attributes("disabled")).toBeUndefined();
  expect(wrapper.get(".composer-toolbar__voice").attributes("disabled")).toBeUndefined();
  surface.vm.$emit("select", before);
  expect(pickFiles).not.toHaveBeenCalled();
  expect(wrapper.emitted("build")).toBeUndefined();
  props.sendBlocked = false;
  await nextTick();
  expect(wrapper.find(".composer-status-hint").exists()).toBe(false);
  expect(wrapper.get('[data-action-id="file"]').attributes("disabled")).toBeUndefined();
  expect(wrapper.get('[data-action-id="custom"]').attributes("disabled")).toBeDefined();
  await wrapper.get('[data-action-id="plugin:poll"]').trigger("click");
  expect(wrapper.emitted("build")).toEqual([["plugin:poll"]]);
});

it("preserves the host read-only reason and reports a disconnect during submission in English", async () => {
  const props = reactive({ readOnly: true, statusHint: "Chat closed", sendBlocked: true, sending: true });
  const wrapper = setup(props, {}, "en-US");
  expect(wrapper.get(".composer-status-hint").text()).toBe("Chat closed");
  props.readOnly = false;
  props.statusHint = "";
  await nextTick();
  expect(wrapper.get(".composer-status-hint").text()).toBe("Offline. Reconnect to send.");
  expect(wrapper.get(".composer-toolbar__send").attributes("aria-description")).toBe("Offline. Reconnect to send.");
});

it("ignores a picker result if the connection was lost while the picker was open", async () => {
  let complete!: () => void;
  const pickImages: FlarePlatformAdapter["pickImages"] = () => new Promise((resolve) => {
    complete = () => resolve(platformOk([{ name: "photo.png", file: new File(["x"], "photo.png") }]));
  });
  const props = reactive({ sendBlocked: false });
  const wrapper = setup(props, { pickImages });
  await wrapper.get(".composer-toolbar__image").trigger("click");
  props.sendBlocked = true;
  await nextTick();
  complete();
  await flushPromises();
  expect(wrapper.emitted("files-drop")).toBeUndefined();
});

it.each(["所有人", "Ivy"])("returns the phone caret after choosing @%s offline", async (name) => {
  const wrapper = setup({ formFactor: "mobile", sendBlocked: true, mentionCandidates: [{ userId: "ivy", label: "Ivy" }] });
  const input = wrapper.get<HTMLTextAreaElement>("textarea");
  input.element.focus();
  await input.setValue("Hi !");
  input.element.setSelectionRange(3, 3);
  await wrapper.get('[aria-label="@"]').trigger("click");
  expect(document.activeElement).not.toBe(input.element);
  await wrapper.findAll('[role="option"]').find((row) => row.text().includes(name))!.trigger("click");
  await nextTick();
  expect(input.element.value).toBe("Hi @" + name + " !");
  expect(document.activeElement).toBe(input.element);
  expect(input.element.selectionStart).toBe(5 + name.length);
  expect(input.element.selectionEnd).toBe(input.element.selectionStart);
  expect(wrapper.emitted("send")).toBeUndefined();
});

it("focuses a new reply even when the summary matches, without stealing focus for edits of that summary", async () => {
  const props = reactive({ replyId: "m1", replySender: "Ann", replyPreview: "Hi", sendBlocked: true, formFactor: "mobile" });
  const wrapper = setup(props);
  const other = wrapper.get<HTMLButtonElement>(".composer-toolbar__emoji");
  other.element.focus();
  await other.trigger("click");
  props.replyId = "m2";
  await flushPromises();
  await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
  expect(document.activeElement).toBe(wrapper.get("textarea").element);
  other.element.focus();
  props.replyPreview = "Hey";
  await flushPromises();
  await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
  expect(document.activeElement).toBe(other.element);
});
