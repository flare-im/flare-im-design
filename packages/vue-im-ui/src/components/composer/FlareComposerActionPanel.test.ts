// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareComposerActionPanel from "./FlareComposerActionPanel.vue";
import FlareGlyph from "../general/FlareGlyph.vue";
import { FLARE_DEFAULT_COMPOSER_ACTION_IDS, type FlareComposerAction } from "../../shared/contracts/composer";

let host: ReturnType<typeof mount>;
afterEach(() => { host?.unmount(); });

function mountSheet(props: Record<string, unknown> = {}, locale: "zh-CN" | "en-US" = "en-US") {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    return () => h(FlareComposerActionPanel as Component, props);
  } }));
  return host.findComponent(FlareComposerActionPanel);
}

describe("FlareComposerActionPanel", () => {
  it("filters a mixed SDK list, resets the page, and returns unknown items to All after revocation", async () => {
    const props = reactive({ columns: 1, rows: 1, actions: [
      { id: "file" }, { id: "poll", group: "interaction" }, { id: "unknown" }, { id: "image" },
    ] });
    const panel = mountSheet(props);
    const ids = () => panel.findAll("[data-action-id]").map(tile => tile.attributes("data-action-id"));
    const tabs = () => panel.findAll('[role="tab"]');
    await tabs()[1]!.trigger("click");
    expect(ids()).toEqual(["file", "image"]);
    await panel.findAll(".flare-action-panel__dots button")[1]!.trigger("click");
    await tabs()[0]!.trigger("click");
    expect(ids()).toEqual(["file", "poll", "unknown", "image"]);
    expect(panel.findAll(".flare-action-panel__dots button")[0]!.attributes("aria-current")).toBe("page");
    await tabs()[2]!.trigger("click");
    expect(ids()).toEqual(["poll"]);
    props.actions.splice(1, 1);
    await nextTick();
    expect(tabs()).toHaveLength(0);
    expect(ids()).toEqual(["file", "unknown", "image"]);
  });

  it("defaults to the built-in features in panel order, each with its glyph and t() label", () => {
    const sheet = mountSheet();
    const ids = sheet.findAll("button").map((b) => b.attributes("data-action-id"));
    expect(ids).toEqual([...FLARE_DEFAULT_COMPOSER_ACTION_IDS]);
    expect(ids).toEqual(["image", "camera", "video", "file", "voice", "location", "card"]);
    expect(sheet.findAllComponents(FlareGlyph).map((glyph) => glyph.props("icon"))).toEqual(["image", "camera", "video", "file", "mic", "location", "card"]);
    expect(sheet.findAll(".flare-action-panel__label").map((label) => label.text()))
      .toEqual(["Image", "Camera", "Video", "File", "Voice", "Location", "Contact card"]);
    // Polls come from the poll plugin now.
    expect(sheet.find('[data-action-id="poll"]').exists()).toBe(false);
    expect(sheet.find('[data-action-id="contact"]').exists()).toBe(false);
    expect(sheet.attributes("aria-label")).toBe("Message features");
  });

  it("localizes default labels through the strings provider", () => {
    const sheet = mountSheet({}, "zh-CN");
    expect(sheet.findAll(".flare-action-panel__label").map((label) => label.text()))
      .toEqual(["图片", "拍摄", "视频", "文件", "语音", "位置", "名片"]);
  });

  it("labels built-in items a host passes without a label, and draws plugin items after them", () => {
    const actions: FlareComposerAction[] = [
      { id: "image", kind: "feature", icon: "image", order: 10 },
      { id: "poll", kind: "feature", icon: "poll", order: 60 },
      { id: "plugin:plugin.redpacket.send", kind: "plugin", label: "红包", icon: "red-packet", order: 100 },
      { id: "plugin:acme.form", kind: "plugin", label: "表单", icon: "clipboard-form", order: 110 },
      { id: "plugin:acme.vote", kind: "plugin", label: "投票插件", order: 120 },
    ];
    const sheet = mountSheet({ actions }, "zh-CN");
    expect(sheet.findAll(".flare-action-panel__label").map((label) => label.text())).toEqual(["图片", "投票", "红包", "表单", "投票插件"]);
    // 注册表里没有的插件图标名回退到通用插件图标；认识的（red-packet）照用。
    expect(sheet.findAllComponents(FlareGlyph).map((glyph) => glyph.props("icon"))).toEqual(["image", "poll", "red-packet", "plugin", "plugin"]);
    expect(sheet.find('[data-action-id="plugin:acme.form"] [data-flare-glyph="Puzzle"]').exists()).toBe(true);
  });

  it("emits the selected action object", async () => {
    const sheet = mountSheet();
    await sheet.find('[data-action-id="image"]').trigger("click");
    const action = sheet.emitted("action")?.[0]?.[0] as FlareComposerAction;
    expect(action.id).toBe("image");
  });

  it("renders host-supplied actions verbatim and passes their ids through", async () => {
    const actions: FlareComposerAction[] = [
      { id: "app_form", label: "Form", hint: "Survey", icon: "edit" },
      { id: "vote", label: "Poll" },
    ];
    const sheet = mountSheet({ actions });
    expect(sheet.findAll("button")).toHaveLength(2);
    expect(sheet.find('[data-action-id="app_form"] small').text()).toBe("Survey");
    await sheet.find('[data-action-id="app_form"]').trigger("click");
    expect((sheet.emitted("action")?.[0]?.[0] as FlareComposerAction).id).toBe("app_form");
  });

  it("filters hidden and unavailable actions while preserving disabled actions", async () => {
    const actions: FlareComposerAction[] = [
      { id: "image", label: "Image", enabled: false },
      { id: "voice", label: "Voice", visible: false },
      { id: "order", label: "Order", intent: "open-order" },
    ];
    const sheet = mountSheet({ actions, capabilities: { availableActionIds: ["image", "order"] } });
    expect(sheet.findAll("button").map((button) => button.attributes("data-action-id"))).toEqual(["image", "order"]);
    expect(sheet.find('[data-action-id="image"]').attributes("disabled")).toBeDefined();
    await sheet.find('[data-action-id="image"]').trigger("click");
    expect(sheet.emitted("action")).toBeUndefined();
  });

  it("renders Vue icon components as well as semantic glyph names", () => {
    const Glyph = defineComponent({ render: () => h("svg", { "data-custom-icon": "true" }) });
    const wrapper = mountSheet({ actions: [
      { id: "image", label: "Image", icon: "image" },
      { id: "custom", label: "Approval", icon: Glyph, tone: "amber" },
    ] });
    expect(wrapper.findAll("[data-custom-icon]")).toHaveLength(1);
    expect(wrapper.get('[data-action-id="custom"]').attributes("data-tone")).toBe("amber");
  });

  it("shows every item on a desktop and pages a phone by rows x columns", () => {
    const actions: FlareComposerAction[] = Array.from({ length: 11 }, (_, index) => ({ id: `a${index}`, label: `A${index}` }));
    const grids = (sheet: ReturnType<typeof mountSheet>) =>
      sheet.findAll(".flare-action-panel__grid").map((grid) => grid.findAll("button").length);
    const desktop = mountSheet({ actions, formFactor: "desktop" });
    expect(desktop.attributes("data-form-factor")).toBe("desktop");
    expect(grids(desktop)).toEqual([11]);
    expect(desktop.find(".flare-action-panel__dots").exists()).toBe(false);
    host.unmount();
    const phone = mountSheet({ actions });
    expect(phone.attributes("data-form-factor")).toBe("mobile");
    expect(grids(phone)).toEqual([8, 3]);
    expect(phone.findAll(".flare-action-panel__grid").map((grid) => grid.attributes("aria-label"))).toEqual(["Page 1", "Page 2"]);
    expect(phone.findAll(".flare-action-panel__dots button")).toHaveLength(2);
    host.unmount();
    expect(grids(mountSheet({ actions, formFactor: "mobile", rows: 1, columns: 5 }))).toEqual([5, 5, 1]);
  });

  it("keeps the page across a new list and clamps when pages go away", async () => {
    const props = reactive({
      formFactor: "mobile",
      actions: Array.from({ length: 12 }, (_, index) => ({ id: `a${index}`, label: `A${index}` })) as FlareComposerAction[],
    });
    const sheet = mountSheet(props);
    const current = () => sheet.findAll(".flare-action-panel__dots button").findIndex((dot) => dot.attributes("aria-current") === "page");
    await sheet.findAll(".flare-action-panel__dots button")[1]!.trigger("click");
    expect(current()).toBe(1);
    props.actions = props.actions.slice(1);
    await nextTick();
    expect(current()).toBe(1);
    props.actions = props.actions.slice(0, 4);
    await nextTick();
    expect(sheet.find(".flare-action-panel__dots").exists()).toBe(false);
    props.actions = Array.from({ length: 9 }, (_, index) => ({ id: `b${index}`, label: `B${index}` }));
    await nextTick();
    expect(current()).toBe(0);
  });
});

describe("FlareComposerActionPanel loading (§4.1 of docs/plugin-experience.md)", () => {
  it("opens with its items and a row of skeleton squares while plugin items load, never as actions", async () => {
    const state = reactive({ loading: true, formFactor: "desktop" });
    const sheet = mountSheet(state);
    expect(sheet.attributes("aria-busy")).toBe("true");
    expect(sheet.findAll("button[data-action-id]").map((b) => b.attributes("data-action-id"))).toEqual([...FLARE_DEFAULT_COMPOSER_ACTION_IDS]);
    const squares = sheet.findAll("[data-action-skeleton]");
    expect(squares).toHaveLength(4);
    expect(squares.every((square) => square.attributes("aria-hidden") === "true" && square.element.tagName === "SPAN")).toBe(true);
    expect(squares.every((square) => square.find(".flare-skeleton--tile").exists())).toBe(true);
    state.loading = false;
    await nextTick();
    expect(sheet.find("[data-action-skeleton]").exists()).toBe(false);
    expect(sheet.attributes("aria-busy")).toBeUndefined();
  });
});

it("settles the selected dot immediately when reduced motion interrupts paging", async () => {
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  try {
    const sheet = mountSheet({ formFactor: "mobile", actions: Array.from({ length: 12 }, (_, n) => ({ id: String(n), label: String(n) })) });
    const pane = sheet.get(".flare-action-panel__pages").element;
    const scrollTo = vi.fn();
    Object.defineProperties(pane, { clientWidth: { value: 390 }, scrollTo: { value: scrollTo } });
    await sheet.findAll(".flare-action-panel__dots button")[1].trigger("click");
    expect(scrollTo).toHaveBeenCalledWith({ left: 390, behavior: "smooth" });
    media.matches = true;
    media.dispatchEvent(new Event("change"));
    await nextTick();
    expect(scrollTo).toHaveBeenLastCalledWith({ left: 390, behavior: "auto" });
    media.matches = false;
    media.dispatchEvent(new Event("change"));
    await nextTick();
    expect(scrollTo).toHaveBeenCalledTimes(2);
  } finally { vi.unstubAllGlobals(); }
});
