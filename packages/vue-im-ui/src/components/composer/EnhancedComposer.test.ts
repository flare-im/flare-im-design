// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { mount, flushPromises } from "@vue/test-utils";
import Composer from "./EnhancedComposer.vue";
import FlareGlyph from "../general/FlareGlyph.vue";
import FlareDrawer from "../general/FlareDrawer.vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { listFlareLocales, resolveFlareMessage, type FlareLocale } from "../../shared/i18n/messages";
import { provideFlareVoiceRecorder, type FlareVoiceRecorderAdapter, type FlareVoiceCaptureState } from "../../composables/composer/voiceRecorder";

const wrappers: ReturnType<typeof mount>[] = [];
function setup(props: Record<string, unknown> = {}, recorder?: FlareVoiceRecorderAdapter, locale: FlareLocale = "zh-CN") {
  const host = mount(defineComponent({
    setup() { useFlareI18nProvider(locale); if (recorder) provideFlareVoiceRecorder(recorder); return () => h(Composer as Component, props); },
  }), { attachTo: document.body });
  wrappers.push(host);
  return host.findComponent(Composer);
}
afterEach(() => { wrappers.splice(0).forEach(w => w.unmount()); vi.unstubAllGlobals(); vi.restoreAllMocks(); vi.useRealTimers(); });

describe("FlareComposer interaction boundaries", () => {
  it("forwards clipboard images without replacing the draft and leaves text-only paste alone", async () => {
    const props = reactive({ modelValue: "draft", imagePasteEnabled: true, sendBlocked: false });
    const wrapper = setup(props);
    const paste = (files: File[]) => {
      const event = new Event("paste", { bubbles: true, cancelable: true });
      Object.defineProperty(event, "clipboardData", { value: { files, getData: () => "text" } });
      wrapper.get("textarea").element.dispatchEvent(event);
      return event.defaultPrevented;
    };
    const image = new File(["image"], "image.png", { type: "image/png" });
    expect(paste([])).toBe(false);
    expect(paste([image])).toBe(true);
    expect(wrapper.emitted("image-paste")).toEqual([[image]]);
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
    props.sendBlocked = true;
    await nextTick();
    expect(paste([image])).toBe(false);
    expect(wrapper.emitted("image-paste")).toHaveLength(1);
  });

  it.each([
    ["NotAllowedError", "麦克风权限未开启"],
    ["NotFoundError", "未检测到麦克风"],
    ["NotReadableError", "麦克风暂时无法使用"],
  ])("explains %s while retaining the text draft and retry action", async (name, message) => {
    const wrapper = setup({ modelValue: "保留文字草稿", sendVoiceHandler: vi.fn() }, {
      isSupported: () => true,
      open: async () => { throw new DOMException("private capture diagnostic", name); },
    });
    await wrapper.get('[aria-label="语音"]').trigger("click");
    await flushPromises();
    expect(wrapper.get('[role="status"]').text()).toContain(message);
    expect(wrapper.text()).not.toContain("private capture diagnostic");
    expect(wrapper.get('[aria-label="开始录音"]').attributes("disabled")).toBeUndefined();
    expect(wrapper.emitted("send-voice")).toBeUndefined();
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
  });

  it("does not run a delayed editor focus behind a newly opened plugin drawer", async () => {
    const frames: FrameRequestCallback[] = [];
    vi.stubGlobal("requestAnimationFrame", (callback: FrameRequestCallback) => { frames.push(callback); return frames.length; });
    const composer = setup();
    composer.vm.focus();
    await nextTick();
    const overlay = mount(defineComponent({
      setup() { useFlareI18nProvider("zh-CN"); return () => h(FlareDrawer, { open: true, title: "插件" }, () => h("input", { "aria-label": "插件标题" })); },
    }), { attachTo: document.body });
    wrappers.push(overlay);
    await nextTick();
    const field = document.querySelector<HTMLInputElement>('[aria-label="插件标题"]')!;
    field.focus();
    frames.splice(0).forEach(callback => callback(0));
    expect(document.activeElement).toBe(field);
  });
  it("restores backward selection only for a matching draft in the same login", async () => {
    const props = reactive({ conversationKey: "a", modelValue: "words", draftSelections: new Map() });
    const wrapper = setup(props);
    const input = () => wrapper.get<HTMLTextAreaElement>("textarea").element;
    const move = async (key: string, text: string) => {
      props.conversationKey = key;
      props.modelValue = text;
      await nextTick();
      await nextTick();
    };
    await nextTick();
    input().setSelectionRange(1, 4, "backward");
    await move("b", "other");
    await move("a", "words");
    expect([input().selectionStart, input().selectionEnd, input().selectionDirection]).toEqual([1, 4, "backward"]);
    await move("b", "other");
    await move("a", "changed".slice(0, 5));
    expect(input().selectionStart).toBe(5);
    input().setSelectionRange(1, 2);
    props.draftSelections = new Map();
    await nextTick(); await nextTick();
    expect(input().selectionStart).toBe(5);
  });

  it.each(["picked", "typed", "edited", "revoked"])("marks only authorized, intact everyone picks (%s)", async mode => {
    const capabilities = reactive({ mentions: true, mentionEveryone: true });
    const wrapper = setup({ capabilities, mentionCandidates: [{ userId: "x", label: "X" }] });
    const input = wrapper.get("textarea");
    if (mode !== "typed") {
      await wrapper.get('[aria-label="@"]').trigger("click");
      await wrapper.get('[role="option"]').trigger("click");
    }
    if (mode === "edited") await input.setValue("changed");
    if (mode === "typed" || mode === "edited") await input.setValue("@所有人 ");
    if (mode === "revoked") capabilities.mentionEveryone = false;
    await nextTick();
    await input.trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("send")?.[0]?.[1]).toBe(mode === "picked" ? true : undefined);
    expect(wrapper.emitted("send")).toHaveLength(1);
  });

  it.each(listFlareLocales())("inserts the Core mention-all token from the %s picker", async (locale) => {
    const wrapper = setup({ mentionCandidates: [{ userId: "user-42", label: "Bob" }] }, undefined, locale);
    const everyone = resolveFlareMessage(locale, "common.everyone");
    expect(["all", "everyone", "全员", "所有人"]).toContain(everyone.toLowerCase());

    await wrapper.get('[aria-label="@"]').trigger("click");
    const option = wrapper.get('[role="option"]');
    expect(option.get("strong").text()).toBe(everyone);
    await option.trigger("click");
    expect(wrapper.get<HTMLTextAreaElement>("textarea").element.value).toBe(`@${everyone} `);
    expect(wrapper.emitted("update:modelValue")?.at(-1)).toEqual([`@${everyone} `]);
  });

  it("switches from the editor to the emoji panel and back without stealing focus", async () => {
    vi.stubGlobal("matchMedia", vi.fn(() => ({ matches: true })));
    const wrapper = setup();
    const input = wrapper.get<HTMLTextAreaElement>("textarea");
    input.element.focus();
    await wrapper.get('[aria-label="表情"]').trigger("click");
    expect(wrapper.emitted("toggle-panel")?.at(-1)).toEqual(["emoji"]);
    expect(document.activeElement).not.toBe(input.element);
    input.element.focus();
    expect(wrapper.emitted("toggle-panel")?.at(-1)).toEqual([null]);
  });

  it("keeps an offline draft editable while blocking keyboard and button sends", async () => {
    const wrapper = setup({ modelValue: "未发送的草稿", sendBlocked: true });
    expect(wrapper.get("textarea").attributes("disabled")).toBeUndefined();
    expect(wrapper.get('[aria-label="发送"]').attributes("disabled")).toBeDefined();
    await wrapper.get("textarea").trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("send")).toBeUndefined();
    expect(wrapper.props("modelValue")).toBe("未发送的草稿");
  });
  it("makes a muted draft read-only without deleting it", async () => {
    const wrapper = setup({ modelValue: "保留草稿", readOnly: true, statusHint: "你已被禁言" });
    expect(wrapper.get("textarea").attributes("disabled")).toBeDefined();
    await wrapper.vm.insertAtCursor("禁止插入");
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
    expect(wrapper.text()).toContain("你已被禁言");
  });
  it("hides \"+\" for an empty action configuration, and suppresses disabled actions", async () => {
    const empty = setup({ activePanel: "more", actions: [] });
    expect(empty.find(".composer-more-surface").exists()).toBe(false);
    expect(empty.find('[aria-label="更多"]').exists()).toBe(false);
    const wrapper = setup({ activePanel: "more", actions: [{ id: "custom", label: "企业审批", enabled: false, disabledReason: "无权限" }] });
    await wrapper.get(".flare-action-panel__tile").trigger("click");
    expect(wrapper.emitted("build")).toBeUndefined();
  });
  it("opens the default more actions in uncontrolled simple mode", async () => {
    const wrapper = setup({ sendVoiceHandler: vi.fn() });
    await wrapper.get('[aria-label="更多"]').trigger("click");
    expect(wrapper.findAll(".flare-action-panel__tile")).toHaveLength(7);
    expect(wrapper.text()).toContain("图片");
    expect(wrapper.text()).toContain("文件");
    // composer 自己就能拾取视频,所以「+」里给得出这一格。
    expect(wrapper.text()).toContain("视频");
  });
  it("offers voice only when a recording has somewhere to go", async () => {
    const silent = setup();
    expect(silent.find('.composer-toolbar [aria-label="语音"]').exists()).toBe(false);
    await silent.get('[aria-label="更多"]').trigger("click");
    expect(silent.findAll(".flare-action-panel__tile").map((tile) => tile.attributes("data-action-id"))).toEqual(["image", "camera", "video", "file", "location", "card"]);
    const listening = setup({ onSendVoice: vi.fn() });
    expect(listening.find('.composer-toolbar [aria-label="语音"]').exists()).toBe(true);
  });
  it("opens the built-in features in panel order with the kit glyphs", async () => {
    const wrapper = setup({ sendVoiceHandler: vi.fn() });
    await wrapper.get('[aria-label="更多"]').trigger("click");
    expect(wrapper.findAll(".flare-action-panel__tile").map((tile) => tile.attributes("data-action-id")))
      .toEqual(["image", "camera", "video", "file", "voice", "location", "card"]);
    expect(wrapper.findAllComponents(FlareGlyph).map((glyph) => glyph.props("icon"))).toEqual(["image", "camera", "video", "file", "mic", "location", "card"]);
    expect(wrapper.findAll(".flare-action-panel__label").map((label) => label.text())).toEqual(["图片", "拍摄", "视频", "文件", "语音", "位置", "名片"]);
  });
  it("shows only the toolbar tools the host makes available", () => {
    const all = ["表情", "@", "语音", "图片", "富文本", "更多", "发送"];
    const tools = [
      ["emoji", "表情"], ["mention", "@"], ["voice", "语音"], ["image", "图片"], ["richText", "富文本"], ["attachments", "更多"],
    ] as const;
    const labels = (wrapper: ReturnType<typeof setup>) =>
      wrapper.findAll(".composer-toolbar button").map((button) => button.attributes("aria-label"));
    expect(labels(setup({ sendVoiceHandler: vi.fn(), capabilities: {} }))).toEqual(all);
    for (const [hidden, label] of tools) {
      const availableToolIds = tools.map(([tool]) => tool).filter((tool) => tool !== hidden);
      const wrapper = setup({ sendVoiceHandler: vi.fn(), capabilities: { availableToolIds } });
      expect(labels(wrapper)).toEqual(all.filter((entry) => entry !== label));
    }
    // 一个都不给：只剩发送；单聊的 mentions:false 与工具名单同时生效。
    expect(labels(setup({ sendVoiceHandler: vi.fn(), capabilities: { availableToolIds: [] } }))).toEqual(["发送"]);
    expect(labels(setup({ sendVoiceHandler: vi.fn(), capabilities: { mentions: false, availableToolIds: ["mention", "emoji"] } }))).toEqual(["表情", "发送"]);
  });
  it("closes what a revoked tool opened and keeps the draft", async () => {
    const props = reactive<Record<string, unknown>>({
      modelValue: "保留的草稿",
      richMode: true,
      capabilities: {},
      "onUpdate:modelValue": (next: string) => { props.modelValue = next; },
    });
    const wrapper = setup(props);
    await wrapper.get('[aria-label="更多"]').trigger("click");
    expect(wrapper.find(".composer-more-surface").exists()).toBe(true);
    expect(wrapper.find(".composer-heading-select").exists()).toBe(true);
    props.capabilities = { availableToolIds: ["emoji"] };
    await nextTick();
    await nextTick();
    expect(wrapper.find(".composer-more-surface").exists()).toBe(false);
    expect(wrapper.emitted("toggle-panel")?.at(-1)).toEqual([null]);
    // 富文本工具收走后，格式条也不再出现；宿主的 richMode 与草稿原样不动。
    expect(wrapper.find(".composer-heading-select").exists()).toBe(false);
    expect(wrapper.find(".composer--format").exists()).toBe(false);
    expect(props.modelValue).toBe("保留的草稿");
  });
  it("does not open the member picker on a typed @ without the mention tool", async () => {
    const props = reactive({
      modelValue: "",
      mentionCandidates: [{ userId: "u1", label: "Ivy" }],
      capabilities: { availableToolIds: ["emoji", "attachments"] },
      "onUpdate:modelValue": (next: string) => { props.modelValue = next; },
    });
    const wrapper = setup(props);
    await wrapper.get("textarea").setValue("@");
    await nextTick();
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(false);
  });
  it("keeps kit glyphs on host actions that bring no icon", async () => {
    const wrapper = setup({ activePanel: "more", actions: [{ id: "file", label: "文件" }, { id: "video", label: "视频" }] });
    const tiles = wrapper.findAll(".flare-action-panel__tile");
    expect(tiles.map((tile) => tile.attributes("data-action-id"))).toEqual(["file", "video"]);
    expect(wrapper.findAllComponents(FlareGlyph).map((glyph) => glyph.props("icon"))).toEqual(["file", "video"]);
  });
  it("adds the inline enlarge shortcut to the expanded toolbar", () => {
    // 基础动作在窄屏和宽屏是同一排：换个屏幕宽度不该少掉 @ / 图片 / 富文本三个入口。
    const base = ["表情", "@", "图片", "富文本", "更多", "发送"];
    const minimal = setup();
    expect(minimal.findAll(".composer-toolbar button").map((button) => button.attributes("aria-label"))).toEqual(base);
    const withVoice = setup({ sendVoiceHandler: vi.fn() });
    expect(withVoice.findAll(".composer-toolbar button").map((button) => button.attributes("aria-label")))
      .toEqual(["表情", "@", "语音", "图片", "富文本", "更多", "发送"]);
    const expanded = setup({ toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    const expandedLabels = expanded.findAll(".composer-toolbar button").map((button) => button.attributes("aria-label"));
    expect(expandedLabels).toEqual(["展开输入", "表情", "@", "语音", "图片", "富文本", "更多", "发送"]);
    expect(minimal.find(".composer-expand").exists()).toBe(false);
    expect(expanded.find(".composer-expand").exists()).toBe(true);
  });
  // 文本样式是 kit 自己的菜单(手机上底部面板、桌面锚定菜单),不再是浏览器画的 <select>:
  // 触发器上是短记号(P / H2),菜单里每一项是一句完整的名字,当前那一项打勾。
  it("presents paragraph and heading levels as one compact text-style control", async () => {
    const wrapper = setup({ richMode: true, toolbarPresentation: "expanded" });
    const trigger = wrapper.get('.composer-heading-select');
    expect(trigger.element.tagName).toBe('BUTTON');
    expect(trigger.attributes('aria-label')).toBe('文本样式');
    expect(trigger.attributes('aria-haspopup')).toBe('menu');
    expect(trigger.attributes('title')).toBe('正文');
    expect(trigger.get('.composer-heading-select__value').text()).toBe('P');
    expect(wrapper.find('select').exists()).toBe(false);
    await trigger.trigger('click');
    await flushPromises();
    const items = Array.from(document.body.querySelectorAll<HTMLElement>('[data-action-menu-item]'));
    expect(items.map((item) => item.textContent?.trim())).toEqual([
      '正文', '标题 1', '标题 2', '标题 3', '标题 4', '标题 5', '标题 6',
    ]);
    expect(items.map((item) => item.getAttribute('role'))).toEqual(Array(7).fill('menuitemcheckbox'));
    expect(items[0]?.getAttribute('aria-checked')).toBe('true');
  });
  // 文本样式菜单锚定后传送到 body,在 composer 根之外:点它的一项不能被当成「点到了别处」,
  // 否则正开着的表情面板会被关掉、宿主收到一次 toggle-panel(null)。
  it("picking a text style from the menu does not close an open panel", async () => {
    const wrapper = setup({ richMode: true, toolbarPresentation: "expanded", activePanel: "emoji" });
    await wrapper.get(".composer-heading-select").trigger("click");
    await flushPromises();
    const item = document.body.querySelector<HTMLElement>('[data-action-menu-item="heading-2"]') ?? document.body.querySelectorAll<HTMLElement>("[data-action-menu-item]")[2];
    expect(item).toBeTruthy();
    item!.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    item!.click();
    await flushPromises();
    expect(wrapper.emitted("toggle-panel")).toBeUndefined();
    // 对照:真点到别处,面板照关。
    document.body.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
    await flushPromises();
    expect(wrapper.emitted("toggle-panel")).toEqual([[null]]);
  });
  it("keeps context, input, and actions inside one explicit composer surface", () => {
    const wrapper = setup({
      replySender: "Ivy Chen",
      replyPreview: "Review the surface contract",
      uploadItems: [{ id: "asset-1", name: "review.png", progress: 0.42, state: "uploading" }],
      toolbarPresentation: "expanded",
    });
    const surface = wrapper.get('[data-flare-surface-owner="composer"]');
    expect(surface.find(".composer-reply-strip").exists()).toBe(true);
    expect(surface.find(".composer-upload-strip").exists()).toBe(true);
    expect(surface.find(".composer-editor-area .composer-input-layer").exists()).toBe(true);
    expect(surface.find(".composer-editor-area .composer-toolbar").exists()).toBe(true);
    expect(wrapper.get("footer").attributes("aria-busy")).toBe("true");
  });
  it("exposes upload recovery actions without transferring upload ownership to the host layout", async () => {
    const wrapper = setup({
      uploadItems: [{ id: "asset-1", name: "failed.mov", progress: 0.6, state: "failed" }],
    });
    await wrapper.get('[aria-label="重试上传"]').trigger("click");
    await wrapper.get('[aria-label="移除附件"]').trigger("click");
    expect(wrapper.emitted("retry-upload")).toEqual([["asset-1"]]);
    expect(wrapper.emitted("remove-upload")).toEqual([["asset-1"]]);
  });
  it("separates disabled, read-only, send-blocked, and uploading semantics", () => {
    const wrapper = setup({
      readOnly: true,
      sendBlocked: true,
      uploadItems: [{ id: "asset-1", name: "file.pdf" }],
    });
    const root = wrapper.get("footer");
    expect(root.classes()).toEqual(expect.arrayContaining([
      "composer--disabled",
      "composer--read-only",
      "composer--send-blocked",
      "composer--uploading",
    ]));
    expect(root.attributes("aria-busy")).toBe("true");
    // Disabled / read-only live on the control that has a widget role — the
    // editable textbox. A <footer> is not a widget, so aria-disabled /
    // aria-readonly on it are invalid ARIA (axe `aria-allowed-attr`).
    expect(root.attributes("aria-disabled")).toBeUndefined();
    expect(root.attributes("aria-readonly")).toBeUndefined();
    expect(wrapper.get("textarea").attributes("disabled")).toBeDefined();
  });
  it("keeps a file drag inside the existing surface and blocks drops in read-only mode", async () => {
    const props = reactive({ fileDropEnabled: true, fileDropBlocked: false, readOnly: false });
    const wrapper = setup(props);
    const file = new File(["image"], "review.png", { type: "image/png" });
    const dataTransfer = { types: ["Files"], files: [file], dropEffect: "none" };
    await wrapper.get("footer").trigger("dragenter", { dataTransfer });
    expect(wrapper.get('[data-flare-surface-owner="composer"]').classes()).toContain("composer-field--drag-over");
    await wrapper.get("footer").trigger("drop", { dataTransfer });
    expect(wrapper.emitted("files-drop")).toEqual([[[file]]]);
    props.fileDropBlocked = true;
    await nextTick();
    await wrapper.get("footer").trigger("drop", { dataTransfer });
    expect(wrapper.emitted("files-drop")).toHaveLength(1);
    props.fileDropBlocked = false;
    expect(wrapper.find(".composer-drop-hint").exists()).toBe(false);
    props.readOnly = true;
    await nextTick();
    await wrapper.get("footer").trigger("dragenter", { dataTransfer });
    await wrapper.get("footer").trigger("drop", { dataTransfer });
    expect(wrapper.emitted("files-drop")).toHaveLength(1);
    expect(wrapper.find(".composer-drop-hint").exists()).toBe(false);
  });
  it("pages actions on a phone, scrolls them on a desktop, and removes hidden search filters", async () => {
    const actions = Array.from({ length: 10 }, (_, index) => ({ id: `action-${index}`, label: index === 9 ? "文件" : `动作 ${index}` }));
    const props = reactive({ activePanel: "more", moreSearchVisible: true, actions, formFactor: "mobile" });
    const wrapper = setup(props);
    const pages = () => wrapper.findAll(".flare-action-panel__grid").map((page) => page.findAll(".flare-action-panel__tile").length);
    expect(pages()).toEqual([8, 2]);
    await wrapper.get('.flare-action-panel__dots [aria-label="第 2 页"]').trigger("click");
    expect(wrapper.get('.flare-action-panel__dots [aria-label="第 2 页"]').attributes("aria-current")).toBe("page");
    await wrapper.get(".composer-panel-search").setValue("文件");
    expect(pages()).toEqual([1]);
    expect(wrapper.find(".flare-action-panel__dots").exists()).toBe(false);
    props.moreSearchVisible = false;
    await nextTick();
    expect(pages()).toEqual([8, 2]);
    props.formFactor = "desktop";
    await nextTick();
    expect(pages()).toEqual([10]);
    expect(wrapper.find(".flare-action-panel__dots").exists()).toBe(false);
  });
  it("closes \"+\" and hides its key when the menu empties while open", async () => {
    const props = reactive({ activePanel: "more", actions: [{ id: "image", label: "图片" }] as { id: string; label: string }[] });
    const wrapper = setup(props);
    expect(wrapper.find(".composer-more-surface").exists()).toBe(true);
    props.actions = [];
    await nextTick();
    expect(wrapper.find(".composer-more-surface").exists()).toBe(false);
    expect(wrapper.find('[aria-label="更多"]').exists()).toBe(false);
    expect(wrapper.emitted("toggle-panel")).toEqual([[null]]);
  });
  it("keeps the desktop editor focused and replaces the full typed mention token", async () => {
    const props = reactive({
      formFactor: "desktop",
      modelValue: "",
      mentionCandidates: [{ userId: "u1", label: "Ivy" }],
      "onUpdate:modelValue": (next: string) => { props.modelValue = next; },
    });
    const wrapper = setup(props);
    wrapper.get("textarea").element.focus();
    // One keystroke at a time, as typing does.
    await wrapper.get("textarea").setValue("hi ");
    await wrapper.get("textarea").setValue("hi @");
    await nextTick();
    expect(wrapper.classes()).toContain("composer--panels-above");
    expect(wrapper.find(".composer-media-surface").exists()).toBe(false);
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(true);
    expect(document.activeElement).toBe(wrapper.get("textarea").element);
    expect(wrapper.find(".flare-mention__search").exists()).toBe(false);
    await wrapper.get("textarea").setValue("hi @iv");
    const ivy = wrapper.findAll(".flare-mention__person").find((person) => person.text().includes("Ivy"));
    if (!ivy) throw new Error("Expected Ivy in the member picker");
    await ivy.trigger("click");
    await nextTick();
    expect(props.modelValue).toBe("hi @Ivy ");
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(false);
  });
  it("leaves an @ inside a word, or without a roster, as plain text", async () => {
    const withRoster = reactive({
      modelValue: "",
      mentionCandidates: [{ userId: "u1", label: "Ivy" }],
      "onUpdate:modelValue": (next: string) => { withRoster.modelValue = next; },
    });
    const inWord = setup(withRoster);
    await inWord.get("textarea").setValue("mail a");
    await inWord.get("textarea").setValue("mail a@");
    await nextTick();
    expect(inWord.find(".composer-mention-menu").exists()).toBe(false);

    const noRoster = reactive({ modelValue: "", "onUpdate:modelValue": (next: string) => { noRoster.modelValue = next; } });
    const direct = setup(noRoster);
    await direct.get("textarea").setValue("@");
    await nextTick();
    expect(direct.find(".composer-mention-menu").exists()).toBe(false);
  });
  it("reports user-input for the user's own edits, not for a restored draft or the clear after sending", async () => {
    const props = reactive({ modelValue: "", "onUpdate:modelValue": (next: string) => { props.modelValue = next; } });
    const wrapper = setup(props);
    props.modelValue = "恢复的草稿";
    await nextTick();
    expect(wrapper.emitted("user-input")).toBeUndefined();
    await wrapper.get("textarea").setValue("恢复的草稿，");
    await wrapper.vm.insertAtCursor("继续");
    expect(wrapper.emitted("user-input")).toEqual([["恢复的草稿，"], ["恢复的草稿，继续"]]);
    await wrapper.get('[aria-label="发送"]').trigger("click");
    await nextTick();
    expect(wrapper.emitted("send")).toEqual([["恢复的草稿，继续"]]);
    expect(props.modelValue).toBe("");
    expect(wrapper.emitted("user-input")).toHaveLength(2);
  });
  it("selects the exact edit source and keeps it until the host accepts the save", async () => {
    const original = "  **[smile]**\n\n<em>📷</em>  ";
    const props = reactive({ modelValue: original, editing: false, richMode: true, sendAsRichDoc: true, editId: "" });
    const wrapper = setup(props);
    props.editing = true;
    props.editId = "one";
    await flushPromises();
    await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
    const input = wrapper.get<HTMLTextAreaElement>("textarea");
    expect(input.element.value).toBe(original);
    expect(document.activeElement).toBe(input.element);
    expect([input.element.selectionStart, input.element.selectionEnd]).toEqual([0, original.length]);
    input.element.setSelectionRange(2, 2);
    await wrapper.get(".composer-field").trigger("click");
    await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
    expect([input.element.selectionStart, input.element.selectionEnd]).toEqual([2, 2]);
    expect(wrapper.find(".composer-toolbar__rich").exists()).toBe(false);
    await wrapper.get(".composer-toolbar__send").trigger("click");
    expect(wrapper.emitted("send")).toEqual([[original]]);
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
    props.editing = false;
    await nextTick();
    expect(wrapper.find(".composer-rich-markdown-input__editable").exists()).toBe(true);
  });

  it("puts the caret in the input when the host starts a reply or an edit", async () => {
    const props = reactive({ replySender: "", replyPreview: "", editing: false, editPreview: "" });
    const wrapper = setup(props);
    const toolbarButton = document.createElement("button");
    document.body.append(toolbarButton);
    toolbarButton.focus();
    props.replySender = "陈默";
    props.replyPreview = "安装包已上传";
    await flushPromises();
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(document.activeElement).toBe(wrapper.get("textarea").element);
    toolbarButton.focus();
    props.replySender = "";
    props.replyPreview = "";
    await flushPromises();
    expect(document.activeElement).toBe(toolbarButton);
    props.editing = true;
    props.editPreview = "原文";
    await flushPromises();
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(document.activeElement).toBe(wrapper.get("textarea").element);
    toolbarButton.remove();
  });
  it("leaves the member picker closed when the host restores a draft that ends in @", async () => {
    const props = reactive({
      modelValue: "",
      mentionCandidates: [{ userId: "u1", label: "Ivy" }],
      "onUpdate:modelValue": (next: string) => { props.modelValue = next; },
    });
    const wrapper = setup(props);
    props.modelValue = "hi @";
    await nextTick();
    await nextTick();
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(false);
  });
  it("opens @ search even with an empty roster, and Escape dismisses it", async () => {
    const wrapper = setup({ toolbarPresentation: "expanded" });
    await wrapper.get('[aria-label="@"]').trigger("click");
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(true);
    await wrapper.get(".flare-mention__search").setValue("Nobody");
    expect(wrapper.text()).toContain("暂无可用内容");
    await wrapper.get(".flare-mention__search").trigger("keydown", { key: "Escape" });
    expect(wrapper.find(".composer-mention-menu").exists()).toBe(false);
  });
  it("does not acquire or leak a microphone after the panel was dismissed", async () => {
    let resolveStream!: (stream: MediaStream) => void;
    const stop = vi.fn();
    const getUserMedia = vi.fn(() => new Promise<MediaStream>(resolve => { resolveStream = resolve; }));
    vi.stubGlobal("navigator", { mediaDevices: { getUserMedia } });
    vi.stubGlobal("MediaRecorder", class {});
    const wrapper = setup({ onSendVoice: vi.fn() });
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    await wrapper.get('[aria-label="返回键盘并删除录音"]').trigger("click");
    resolveStream({ getTracks: () => [{ stop }] } as unknown as MediaStream);
    await flushPromises();
    expect(stop).toHaveBeenCalledOnce();
    expect(wrapper.emitted("send-voice")).toBeUndefined();
  });
  it("records to a preview and only sends after explicit confirmation", async () => {
    let now = 1000;
    vi.spyOn(Date, "now").mockImplementation(() => now);
    const stop = vi.fn();
    vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [{ stop }] }) } });
    vi.stubGlobal("MediaRecorder", class {
      static isTypeSupported() { return true; }
      mimeType = "audio/webm";
      state = "inactive";
      ondataavailable: ((event: { data: Blob }) => void) | null = null;
      onstop: (() => void) | null = null;
      start() { this.state = "recording"; }
      pause() { this.state = "paused"; }
      resume() { this.state = "recording"; }
      requestData() { this.ondataavailable?.({ data: new Blob(["recording"]) }); }
      stop() { this.state = "inactive"; this.onstop?.(); }
    });
    vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:preview");
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
    const send = vi.fn();
    const wrapper = setup({ modelValue: "文字草稿", sendVoiceHandler: send });
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    await flushPromises();
    now = 2000;
    await wrapper.get('[aria-label="暂停录音"]').trigger("click");
    expect(wrapper.get("audio").attributes("src")).toBe("blob:preview");
    expect(send).not.toHaveBeenCalled();
    expect(stop).not.toHaveBeenCalled();
    now = 8000;
    await wrapper.get('[aria-label="继续录音"]').trigger("click");
    now = 9000;
    await wrapper.get('[aria-label="暂停录音"]').trigger("click");
    await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
    await flushPromises();
    expect(send).toHaveBeenCalledOnce();
    expect(send.mock.calls[0][0].durationMs).toBe(2000);
    expect(stop).toHaveBeenCalledOnce();
    expect(wrapper.props("modelValue")).toBe("文字草稿");
    expect(wrapper.find("audio").exists()).toBe(false);
  });
  it.each([false, true])("sends a 65 s clip only while online (disconnect at limit: %s)", async (disconnect) => {
    vi.useFakeTimers({ toFake: ["setInterval", "clearInterval"] });
    let now = 1000;
    vi.spyOn(Date, "now").mockImplementation(() => now);
    vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [{ stop: vi.fn() }] }) } });
    vi.stubGlobal("MediaRecorder", class {
      static isTypeSupported() { return true; }
      mimeType = "audio/webm";
      state = "inactive";
      ondataavailable: ((event: { data: Blob }) => void) | null = null;
      onstop: (() => void) | null = null;
      start() { this.state = "recording"; }
      pause() { this.state = "paused"; }
      resume() { this.state = "recording"; }
      requestData() { this.ondataavailable?.({ data: new Blob(["recording"]) }); }
      stop() { this.state = "inactive"; this.onstop?.(); }
    });
    vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:preview");
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
    const send = vi.fn();
    const props = reactive({ sendVoiceHandler: send, sendBlocked: false });
    const wrapper = setup(props);
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    await flushPromises();
    now = 1000 + 66_000;
    props.sendBlocked = disconnect;
    vi.advanceTimersByTime(150);
    await flushPromises();
    if (disconnect) {
      expect(send).not.toHaveBeenCalled();
      expect(wrapper.get('.composer-voice-inline [aria-label="发送"]').attributes("disabled")).toBeDefined();
      props.sendBlocked = false;
      await nextTick();
      expect(send).not.toHaveBeenCalled();
      await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
      await flushPromises();
    }
    expect(send).toHaveBeenCalledOnce();
    expect(send.mock.calls[0][0].durationMs).toBe(65_000);
    expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
  });
  it("discards late recorder callbacks after returning to keyboard", async () => {
    const stopTrack = vi.fn();
    let recorder: any;
    vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [{ stop: stopTrack }] }) } });
    vi.stubGlobal("MediaRecorder", class {
      state = "inactive"; mimeType = "audio/webm";
      ondataavailable: any; onstop: any;
      constructor() { recorder = this; }
      start() { this.state = "recording"; }
      pause() { this.state = "paused"; }
      requestData() {}
      stop() { this.state = "inactive"; }
    });
    const wrapper = setup({ modelValue: "保留文字", toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    await wrapper.get('[aria-label="语音"]').trigger("click");
    await flushPromises();
    await wrapper.get('[aria-label="返回键盘并删除录音"]').trigger("click");
    await wrapper.get(".voice-discard-confirm button:last-child").trigger("click");
    recorder.ondataavailable({ data: new Blob(["late data"]) });
    recorder.onstop();
    expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
    expect(stopTrack).toHaveBeenCalledOnce();
    expect(wrapper.find("audio").exists()).toBe(false);
    expect(wrapper.find("time").exists()).toBe(false);
    expect(wrapper.props("modelValue")).toBe("保留文字");
  });
  it("retains the finalized clip when upload fails and retries the same blob", async () => {
    let now = 1000;
    vi.spyOn(Date, "now").mockImplementation(() => now);
    vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [{ stop: vi.fn() }] }) } });
    vi.stubGlobal("MediaRecorder", class {
      state = "inactive"; mimeType = "audio/webm";
      ondataavailable: any; onstop: any;
      start() { this.state = "recording"; }
      pause() { this.state = "paused"; }
      requestData() { this.ondataavailable({ data: new Blob(["clip"]) }); }
      stop() { this.state = "inactive"; this.onstop(); }
    });
    vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:retry");
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
    const send = vi.fn().mockRejectedValueOnce(new Error("offline")).mockResolvedValueOnce(undefined);
    const wrapper = setup({ sendVoiceHandler: send });
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    await flushPromises(); now = 2500;
    await wrapper.get('[aria-label="暂停录音"]').trigger("click");
    await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
    await flushPromises();
    expect(wrapper.find("audio").exists()).toBe(true);
    await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
    await flushPromises();
    expect(send).toHaveBeenCalledTimes(2);
    expect(send.mock.calls[1][0].blob).toBe(send.mock.calls[0][0].blob);
    expect(wrapper.find("audio").exists()).toBe(false);
  });
  it.each([true, false])("keeps a voice draft until a manual send after reconnect (started offline: %s)", async (offline) => {
    let now = 1000;
    vi.spyOn(Date, "now").mockImplementation(() => now);
    vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:offline-draft");
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
    let state: FlareVoiceCaptureState = "inactive";
    let onData: (chunk: BlobPart) => void = () => {};
    let onStop: () => void = () => {};
    const release = vi.fn();
    const adapter: FlareVoiceRecorderAdapter = { isSupported: () => true, open: async () => ({
      mimeType: "audio/webm", get state() { return state; },
      start() { state = "recording"; }, pause() { state = "paused"; }, resume() { state = "recording"; },
      requestData() { onData(new Blob(["recorded draft"])); },
      stop() { state = "inactive"; onStop(); }, release,
      onData(callback) { onData = callback; }, onStop(callback) { onStop = callback; }, onError() {}, onEnded() {},
    }) };
    const send = vi.fn();
    const props = reactive({ modelValue: "keep text", sendBlocked: offline, sendVoiceHandler: send });
    const wrapper = setup(props, adapter);
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    await flushPromises();
    expect(wrapper.find('[aria-label="返回键盘并删除录音"]').exists()).toBe(true);
    now = 2500;
    if (offline) await wrapper.get('[aria-label="暂停录音"]').trigger("click");
    else props.sendBlocked = true;
    await flushPromises();
    expect(state).toBe("paused");
    expect(wrapper.get("audio").attributes("src")).toBe("blob:offline-draft");
    expect(wrapper.get('[role="status"]').text()).toBe("录音已保留，联网后可用");
    expect(wrapper.get('.composer-voice-inline [aria-label="发送"]').attributes("disabled")).toBeDefined();
    expect(send).not.toHaveBeenCalled();
    props.sendBlocked = false; await nextTick();
    expect(send).not.toHaveBeenCalled();
    expect(wrapper.find(".voice-offline").exists()).toBe(false);
    expect(wrapper.get('[role="status"]').text()).toBe("录音已暂停");
    await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click"); await flushPromises();
    expect(send).toHaveBeenCalledOnce();
    expect(send.mock.calls[0][0].durationMs).toBe(1500);
    expect(wrapper.props("modelValue")).toBe("keep text");
    expect(release).toHaveBeenCalledOnce();
  });
  it("keeps a recorder error visible until another action, without discarding the text", async () => {
    vi.useFakeTimers();
    const wrapper = setup({ modelValue: "keep draft", sendVoiceHandler: vi.fn() }, {
      isSupported: () => false, open: vi.fn(),
    });
    await wrapper.get(".composer-toolbar__voice").trigger("click");
    expect(wrapper.find('.composer-voice-error').exists()).toBe(true);
    await vi.advanceTimersByTimeAsync(4000);
    expect(wrapper.find('.composer-voice-error').exists()).toBe(true);
    await wrapper.get('[aria-label="返回键盘"]').trigger("click");
    expect(wrapper.find('.composer-voice-error').exists()).toBe(false);
    expect(wrapper.props('modelValue')).toBe('keep draft');
  });
  it("shows the media-panel slot whenever the emoji or sticker panel is active", async () => {
    const mountWithPicker = (props: Record<string, unknown>) => {
      const host = mount(defineComponent({
        setup() {
          useFlareI18nProvider("zh-CN");
          return () => h(Composer as Component, props, {
            "media-panel": ({ sendBlocked }: { sendBlocked: boolean }) => h("button", { class: "picker-slot", disabled: sendBlocked }, "picker"),
          });
        },
      }), { attachTo: document.body });
      wrappers.push(host);
      return host.findComponent(Composer);
    };
    const uncontrolled = mountWithPicker({});
    expect(uncontrolled.find(".picker-slot").exists()).toBe(false);
    await uncontrolled.get('[aria-label="表情"]').trigger("click");
    expect(uncontrolled.emitted("toggle-panel")?.at(-1)).toEqual(["emoji"]);
    expect(uncontrolled.find(".picker-slot").exists()).toBe(true);

    const controlled = reactive<Record<string, unknown>>({ activePanel: "sticker" });
    const wrapper = mountWithPicker(controlled);
    expect(wrapper.find(".picker-slot").exists()).toBe(true);
    expect(wrapper.get(".picker-slot").attributes("disabled")).toBeUndefined();
    controlled.sendBlocked = true;
    await nextTick();
    expect(wrapper.get(".picker-slot").attributes("disabled")).toBeDefined();
    controlled.sendBlocked = false;
    controlled.activePanel = "more";
    await nextTick();
    expect(wrapper.find(".picker-slot").exists()).toBe(false);
  });
  it("dismisses transient panels on a conversation change", async () => {
    const props = reactive({ conversationKey: "a", toolbarPresentation: "expanded", sendVoiceHandler: vi.fn() });
    const wrapper = setup(props);
    await wrapper.get('[aria-label="语音"]').trigger("click");
    expect(wrapper.find(".composer-voice-inline").exists()).toBe(true);
    props.conversationKey = "b";
    await nextTick();
    expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
  });
  it("moves focus into voice mode and gives it back to the voice toggle on mobile Escape", async () => {
    const wrapper = setup({ formFactor: "mobile", sendVoiceHandler: vi.fn() });
    const toggle = wrapper.get('[aria-label="语音"]');
    (wrapper.get("textarea").element as HTMLTextAreaElement).focus();
    await toggle.trigger("click");
    const back = wrapper.get('[aria-label="返回键盘"]');
    expect(document.activeElement).toBe(back.element);
    await back.trigger("keydown", { key: "Escape" });
    await nextTick();
    expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
    expect(document.activeElement).toBe(toggle.element);
  });
  it("shares the diagonal resize state between layouts and preserves the draft on collapse", async () => {
    const wrapper = setup({ modelValue: "展开前的草稿", targetName: "Ivy Chen", toolbarPresentation: "expanded" });
    expect(wrapper.get("textarea").attributes("placeholder")).toBe("发送给 Ivy Chen");
    const mobile = wrapper.get(".composer-field-expand");
    const desktop = wrapper.get(".composer-expand");
    expect(mobile.attributes("aria-expanded")).toBe("false");
    await mobile.trigger("click");
    expect(wrapper.emitted("toggle-panel")).toBeUndefined();
    expect(mobile.attributes("aria-expanded")).toBe("true");
    expect(desktop.attributes("aria-expanded")).toBe("true");
    expect(mobile.get("path").attributes("d")).toBe(desktop.get("path").attributes("d"));
    await wrapper.get("textarea").trigger("keydown", { key: "Escape" });
    expect(mobile.attributes("aria-expanded")).toBe("false");
    expect(wrapper.props("modelValue")).toBe("展开前的草稿");
  });
  it("closes an active panel only once when resizing the input", async () => {
    const wrapper = setup({ activePanel: "more", toolbarPresentation: "expanded" });
    await wrapper.get(".composer-expand").trigger("click");
    expect(wrapper.emitted("toggle-panel")).toEqual([[null]]);
  });
  it("never submits on the legacy keyCode 229 IME signal either", async () => {
    // Some Android / Windows keyboards report a composition only through
    // keyCode 229 and leave `isComposing` false.
    const wrapper = setup();
    await wrapper.get("textarea").setValue("你好");
    await wrapper.get("textarea").trigger("keydown", { key: "Enter", keyCode: 229 });
    expect(wrapper.emitted("send")).toBeUndefined();

    await wrapper.get("textarea").trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("send")?.[0]).toEqual(["你好"]);
  });

  it("never submits during IME composition", async () => {
    const wrapper = setup({ modelValue: "拼音输入" });
    await wrapper.get("textarea").trigger("keydown", { key: "Enter", isComposing: true });
    expect(wrapper.emitted("send")).toBeUndefined();
    await nextTick();
  });
});

it.each([false, true])("keeps native preedit visible through a render and submits only the committed candidate (rich=%s)", async richMode => {
  const props = reactive({ modelValue: "A", richMode, targetName: "test",
    "onUpdate:modelValue": (text: string) => { props.modelValue = text; } });
  const composer = setup(props);
  const field = composer.get(richMode ? "[contenteditable=true]" : "textarea").element as HTMLElement;
  const plain = field instanceof HTMLTextAreaElement;
  const edit = (text: string, composing: boolean) => {
    if (plain) field.value = text;
    else field.textContent = text;
    field.dispatchEvent(new InputEvent("input", { bubbles: true, isComposing: composing,
      inputType: composing ? "insertCompositionText" : "insertText", data: text.slice(1) }));
  };
  field.focus();
  field.dispatchEvent(new CompositionEvent("compositionstart", { bubbles: true }));
  field.dispatchEvent(new CompositionEvent("compositionupdate", { bubbles: true, data: "ni" }));
  edit("Ani", true);
  props.targetName = "updated";
  await nextTick();
  expect.soft(plain ? field.value : field.textContent).toBe("Ani");
  expect.soft(composer.emitted("user-input")).toBeUndefined();
  const enter = () => field.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }));
  expect.soft(enter()).toBe(true);
  expect.soft(composer.emitted("send")).toBeUndefined();
  edit("A你", true);
  field.dispatchEvent(new CompositionEvent("compositionend", { bubbles: true, data: "你" }));
  edit("A你", false);
  await nextTick();
  expect.soft(composer.emitted("user-input")).toEqual([["A你"]]);
  enter();
  expect(composer.emitted("send")?.map(args => args[0])).toEqual(["A你"]);
});

it.each(["A", "A你好"])("keeps the prior draft after cancelled or oversized preedit (%s)", async text => {
  const props = reactive({ modelValue: "A", maxLength: 2,
    "onUpdate:modelValue": (next: string) => { props.modelValue = next; } });
  const composer = setup(props);
  const field = composer.get("textarea").element;
  field.dispatchEvent(new CompositionEvent("compositionstart", { bubbles: true }));
  field.value = text;
  field.dispatchEvent(new InputEvent("input", { bubbles: true, isComposing: true }));
  await nextTick();
  field.dispatchEvent(new CompositionEvent("compositionend", { bubbles: true }));
  await nextTick();
  expect(props.modelValue).toBe("A");
  expect(field.value).toBe("A");
  expect(composer.emitted("user-input")).toBeUndefined();
});

it.each([
  { start: 1, end: 2, candidate: "你好", expected: "ABZ" },
  { start: 0, end: 0, candidate: "你", expected: "ABZ" },
  { start: 1, end: 2, candidate: "", expected: "ABZ" },
  { start: 0, end: 2, candidate: "你好", expected: "你好Z" },
  { start: 1, end: 2, candidate: "你", expected: "A你Z" },
])("preserves the rich draft around a composition from $start to $end ($candidate)", async ({ start, end, candidate, expected }) => {
  const props = reactive({ modelValue: "ABZ", richMode: true, maxLength: 3,
    "onUpdate:modelValue": (next: string) => { props.modelValue = next; } });
  const composer = setup(props);
  const editor = composer.get<HTMLElement>("[contenteditable=true]").element;
  editor.focus();
  const selection = window.getSelection()!;
  const select = (from: number, to: number) => {
    const range = document.createRange();
    range.setStart(editor.firstChild!, from);
    range.setEnd(editor.firstChild!, to);
    selection.removeAllRanges();
    selection.addRange(range);
  };
  select(start, end);
  editor.dispatchEvent(new CompositionEvent("compositionstart", { bubbles: true }));
  const edit = (text: string) => {
    editor.dispatchEvent(new CompositionEvent("compositionupdate", { data: text, bubbles: true }));
    editor.textContent = "ABZ".slice(0, start) + text + "ABZ".slice(end);
    select(start + text.length, start + text.length);
    editor.dispatchEvent(new InputEvent("input", { bubbles: true, isComposing: true }));
  };
  edit("nihao");
  await nextTick();
  expect(editor.textContent).toContain("nihao");
  expect(props.modelValue).toBe("ABZ");
  const enter = () => editor.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }));
  expect(enter()).toBe(true);
  edit(candidate);
  // happy-dom aliases CompositionEvent to Event, which discards the data option.
  const endEvent = new CompositionEvent("compositionend", { bubbles: true });
  Object.defineProperty(endEvent, "data", { value: candidate });
  editor.dispatchEvent(endEvent);
  editor.dispatchEvent(new InputEvent("input", { bubbles: true }));
  await nextTick();
  expect(composer.emitted("send")).toBeUndefined();
  expect(props.modelValue).toBe(expected);
  expect(editor.textContent).toBe(expected);
  const accepted = expected !== "ABZ";
  expect(composer.emitted("user-input") ?? []).toEqual(accepted ? [[expected]] : []);
  const range = selection.getRangeAt(0);
  expect([range.startOffset, range.endOffset]).toEqual(accepted ? [start + candidate.length, start + candidate.length] : [start, end]);
  enter();
  expect(composer.emitted("send")?.map(args => args[0])).toEqual([expected]);
});
