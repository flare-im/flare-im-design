// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { mount } from "@vue/test-utils";
import Composer from "./EnhancedComposer.vue";
import EmojiPicker from "./EmojiStickerPicker/index.vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";

let host: ReturnType<typeof mount>;
afterEach(() => host.unmount());

function setup(formFactor = "mobile") {
  const back: Array<() => boolean> = [];
  const props = reactive({
    formFactor, modelValue: "", activePanel: null as string | null,
    capabilities: { mentions: true },
    mentionCandidates: [{ userId: "alice", label: "Alice" }, { userId: "user-42", label: "Bob" }],
    "onUpdate:modelValue": (text: string) => { props.modelValue = text; },
    onTogglePanel: (panel: string | null) => { props.activePanel = panel; },
  });
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      useFlarePlatformProvider({
        capabilities: { nativeBack: true },
        adapter: { onNativeBack(handler) { back.push(handler); return () => back.splice(back.indexOf(handler), 1); } },
      });
      return () => h(Composer as Component, props, {
        "media-panel": () => h(EmojiPicker, { activeTab: "emoji" }),
      });
    },
  }), { attachTo: document.body });
  const composer = host.findComponent(Composer);
  const editor = composer.get<HTMLTextAreaElement>("textarea");
  editor.element.focus();
  return { composer, editor, props, back, toggle: composer.get('button[aria-label="@"]') };
}

describe("composer member picker", () => {
  it("shares the phone emoji dock and header, keeps member search, lists everyone first and returns focus on selection", async () => {
    const { composer, editor, toggle, props } = setup();
    const header = ".composer-media-surface .composer-picker-panel .panel-head";
    const field = ".composer-media-surface .panel-search .flare-search__input";
    await composer.get('[aria-label="表情"]').trigger("click");
    expect(composer.get(header).find(".panel-close").exists()).toBe(true);
    expect(composer.find(field).exists()).toBe(false);
    await toggle.trigger("click");
    expect(composer.findAll(".composer-surface")).toHaveLength(1);
    expect(composer.find(".composer-mention-menu").exists()).toBe(false);
    expect(composer.get(header).get("h2").text()).toBe("提及");
    expect(composer.get(header).get(".panel-close").attributes("aria-label")).toBe("关闭");
    expect(toggle.classes()).toContain("is-selected");
    expect(toggle.attributes("aria-expanded")).toBe("true");
    const search = composer.get<HTMLInputElement>(field);
    expect(search.attributes("placeholder")).toBe("搜索成员");
    expect(document.activeElement).not.toBe(editor.element);
    expect(document.activeElement).not.toBe(search.element);
    const list = composer.get('.panel-scroll[role="listbox"]');
    expect(search.attributes("aria-controls")).toBe(list.attributes("id"));
    expect(list.findAll("strong").map(row => row.text())).toEqual(["所有人", "Alice", "Bob"]);
    expect(list.get("small").text()).toBe("通知全部群成员");
    expect(list.get(".im-avatar").attributes("style")).toContain("--avatar-size: 40px");
    search.element.focus();
    await search.setValue("nobody");
    expect(list.get('[role="status"]').text()).toBe("暂无可用内容");
    await search.setValue("bo");
    expect(list.findAll('[role="option"]')).toHaveLength(1);
    await list.get('[role="option"]').trigger("click");
    expect(props.modelValue).toBe("@Bob ");
    expect(toggle.attributes("aria-expanded")).toBe("false");
    expect(document.activeElement).toBe(editor.element);
  });

  it("dismisses the phone keyboard on a typed @ and replaces only the trigger after a separate search", async () => {
    const { composer, editor, props } = setup();
    await editor.setValue("hi there");
    await editor.setValue("hi @there");
    expect(document.activeElement).not.toBe(editor.element);
    expect(composer.get(".composer-media-surface .panel-head h2").text()).toBe("提及");
    const search = composer.get<HTMLInputElement>(".panel-search input");
    search.element.focus();
    await search.setValue("bo");
    expect(props.modelValue).toBe("hi @there");
    await search.trigger("keydown", { key: "Enter", isComposing: true });
    expect(props.modelValue).toBe("hi @there");
    await search.trigger("keydown", { key: "Enter" });
    expect(props.modelValue).toBe("hi @Bob there");
    expect(editor.element.selectionStart).toBe(8);
    expect(document.activeElement).toBe(editor.element);
    expect(composer.emitted("send")).toBeUndefined();
    expect(composer.find(".flare-mention").exists()).toBe(false);
  });

  it.each(["close", "back", "editor", "escape", "toggle", "more", "permission"])("keeps the typed @ on %s", async reason => {
    const { composer, editor, props, back, toggle } = setup();
    await editor.setValue("@");
    expect(back).toHaveLength(1);
    if (reason === "close") await composer.get(".panel-close").trigger("click");
    if (reason === "back") expect(back[0]!()).toBe(true);
    if (reason === "editor") editor.element.focus();
    if (reason === "escape") await composer.get(".panel-search input").trigger("keydown", { key: "Escape" });
    if (reason === "toggle") await toggle.trigger("click");
    if (reason === "more") await composer.get('[aria-label="更多"]').trigger("click");
    if (reason === "permission") props.capabilities.mentions = false;
    await nextTick();
    expect(props.modelValue).toBe("@");
    if (reason === "more") {
      expect(composer.find(".composer-more-surface").exists()).toBe(true);
      expect(back).toHaveLength(1);
      expect(back[0]()).toBe(true);
      await nextTick();
      expect(composer.find(".composer-more-surface").exists()).toBe(false);
    }
    expect(back).toHaveLength(0);
    expect(composer.find(".flare-mention").exists()).toBe(false);
  });

  it("replaces the typed @ after an inline emoji without losing the rich editor's caret to search", async () => {
    const { composer, editor, props } = setup();
    await editor.setValue("[alien]");
    await nextTick();
    const rich = composer.get<HTMLElement>(".composer-rich-markdown-input__editable");
    rich.element.focus();
    const typed = rich.element.appendChild(document.createTextNode(" @"));
    const range = document.createRange();
    range.setStart(typed, 2);
    range.collapse(true);
    window.getSelection()!.removeAllRanges();
    window.getSelection()!.addRange(range);
    await rich.trigger("input");
    expect(props.modelValue).toBe("[alien] @");
    expect(document.activeElement).not.toBe(rich.element);
    const search = composer.get<HTMLInputElement>(".panel-search input");
    search.element.focus();
    await search.setValue("Alice");
    await composer.get('[role="option"]').trigger("click");
    expect(props.modelValue).toBe("[alien] @Alice ");
    expect(document.activeElement).toBe(rich.element);
  });

  it("retains the desktop popover with its own focused search and no back claim", async () => {
    const { composer, toggle, back } = setup("desktop");
    await toggle.trigger("click");
    expect(composer.classes()).toContain("composer--panels-above");
    expect(composer.find(".composer-media-surface").exists()).toBe(false);
    const search = composer.get(".composer-mention-menu .flare-mention__search");
    expect(document.activeElement).toBe(search.element);
    expect(back).toHaveLength(0);
  });
});

it("uses one mobile back claim through emoji and plus and leaves the current draft", async () => {
  const { composer, props, back } = setup();
  props.modelValue = "keep";
  await composer.get(".composer-toolbar__emoji").trigger("click");
  expect(back).toHaveLength(1);
  props.activePanel = "more";
  await nextTick();
  expect(back).toHaveLength(1);
  expect(back[0]()).toBe(true);
  await nextTick();
  expect(props.activePanel).toBeNull();
  expect(props.modelValue).toBe("keep");
  expect(back).toHaveLength(0);
});
