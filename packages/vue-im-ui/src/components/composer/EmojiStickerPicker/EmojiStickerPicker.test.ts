// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import {
  COMPOSER_CLASSIC_STICKER_ITEMS,
  COMPOSER_DEFAULT_STICKER_ITEMS,
  registerComposerStickerPacks,
  unregisterComposerStickerPack,
} from "../ComposerEmojiStickerPopover/composerStickers";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import { COMPOSER_EMOJI_ITEMS } from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import FrozenStickerThumb from "../FrozenStickerThumb/index.vue";
import EmojiStickerPicker from "./index.vue";

function mountPicker(locale: "zh-CN" | "en-US", props: Record<string, unknown> = {}) {
  return mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    return () => h(EmojiStickerPicker as Component, { activeTab: "emoji", ...props });
  } }), { attachTo: document.body });
}

describe("EmojiStickerPicker", () => {
  it("blocks sticker taps and pending picks offline while emoji stay editable", async () => {
    const props = reactive({ activeTab: "sticker", disabled: false, disabledReason: "", onSendSticker: vi.fn(), onInsertEmoji: vi.fn() });
    const host = mountPicker("zh-CN", props);
    let finish!: (url: string) => void;
    const loader = vi.spyOn(COMPOSER_CLASSIC_STICKER_ITEMS[0]!, "loadUrl")
      .mockReturnValueOnce(new Promise<string>(resolve => { finish = resolve; }));
    try {
      const sticker = () => host.get(".asset-cell--sticker");
      expect(sticker().attributes("disabled")).toBeDefined();
      await sticker().trigger("click");
      expect(loader).not.toHaveBeenCalled();
      const frame = () => sticker().getComponent(FrozenStickerThumb);
      frame().vm.$emit("ready", true);
      await nextTick();
      expect(sticker().attributes("disabled")).toBeUndefined();
      frame().vm.$emit("ready", false);
      await nextTick();
      expect(sticker().attributes("disabled")).toBeDefined();
      frame().vm.$emit("ready", true);
      await nextTick();
      await sticker().trigger("click");
      props.disabled = true;
      props.disabledReason = "网络已断开，恢复连接后可发送";
      await nextTick();
      finish("blob:sticker");
      await flushPromises();
      expect(sticker().attributes("disabled")).toBeDefined();
      expect(sticker().attributes("title")).toBe(props.disabledReason);
      expect(sticker().attributes("aria-description")).toBe(props.disabledReason);
      expect(host.find(".panel-hint").exists()).toBe(false);
      await sticker().trigger("click");
      expect(props.onSendSticker).not.toHaveBeenCalled();
      props.activeTab = "emoji";
      await nextTick();
      await host.get(".asset-grid--emoji button").trigger("click");
      expect(props.onInsertEmoji).toHaveBeenCalledOnce();
      props.disabled = false;
      props.disabledReason = "";
      props.activeTab = "sticker";
      await nextTick();
      frame().vm.$emit("ready", true);
      await nextTick();
      await sticker().trigger("click");
      await flushPromises();
      expect(props.onSendSticker).toHaveBeenCalledOnce();
    } finally {
      loader.mockRestore();
      host.unmount();
    }
  });

  it("puts the 表情 / 贴纸 modes and a close key on top, in the provider locale", async () => {
    const onClose = vi.fn();
    const onUpdateActiveTab = vi.fn();
    const host = mountPicker("zh-CN", { onClose, "onUpdate:activeTab": onUpdateActiveTab });
    expect(host.get("section.composer-emoji-sticker-panel").attributes("aria-label")).toBe("表情与贴纸");
    expect(host.findAll(".section-heading").map((heading) => heading.text())).toContain("全部表情");
    const [emojiTab, stickerTab] = host.findAll(".panel-head .mode-tab");
    expect([emojiTab!.text(), stickerTab!.text()]).toEqual(["表情", "贴纸"]);
    expect(emojiTab!.attributes("aria-pressed")).toBe("true");
    await stickerTab!.trigger("click");
    expect(onUpdateActiveTab).toHaveBeenCalledWith("sticker");
    await host.get(".panel-close").trigger("click");
    expect(onClose).toHaveBeenCalledOnce();
    expect(host.html()).not.toMatch(/Frequently used|Default emoji|More emoji|Sticker packs/);
    host.unmount();
  });

  it("opens the catalog with 微笑, 笑哭了, 哈哈", () => {
    expect(COMPOSER_EMOJI_ITEMS.slice(0, 3).map((item) => item.key))
      .toEqual(["smiling_face", "face_with_tears_of_joy", "grinning_face_with_big_eyes"]);
  });

  it("names every emoji cell by its localized label rather than the asset key", () => {
    const host = mountPicker("en-US");
    const cells = host.findAll(".asset-grid--emoji button.asset-cell");
    expect(cells.length).toBeGreaterThan(0);
    for (const cell of cells.slice(0, 5)) {
      const name = cell.attributes("aria-label") ?? "";
      expect(name).not.toBe("");
      expect(name).not.toMatch(/_/);
    }
    host.unmount();
  });

  it("names every control", () => {
    const host = mountPicker("zh-CN", { activeTab: "sticker" });
    for (const button of host.findAll(".panel-head button, .panel-packs button")) {
      expect(button.attributes("aria-label") || button.text()).toBeTruthy();
    }
    host.unmount();
  });

  it("shows recent and all emoji without a search field or no-match state", () => {
    const host = mountPicker("zh-CN", { recentEmoji: ["alien"] });
    expect(host.find("input, .panel-search, .section-empty").exists()).toBe(false);
    expect(host.findAll(".section-heading").map((heading) => heading.text())).toEqual(["最近使用", "全部表情"]);
    expect(host.findAll(".panel-section:last-child .asset-cell")).toHaveLength(COMPOSER_EMOJI_ITEMS.length);
    host.unmount();
  });

  it.each([
    { recentEmoji: [], headings: 1 },
    { recentEmoji: ["saluting_face", "alien"], headings: 2 },
  ])("reserves space for $headings headings above whole emoji rows", ({ recentEmoji, headings }) => {
    const host = mountPicker("zh-CN", { recentEmoji });
    const viewport = host.get(".emoji-viewport");
    expect(viewport.classes().includes("emoji-viewport--recent")).toBe(Boolean(recentEmoji.length));
    const scroll = viewport.get(".emoji-scroll");
    expect(scroll.findAll(".section-heading")).toHaveLength(headings);
    expect(scroll.findAll(".asset-cell")).toHaveLength(COMPOSER_EMOJI_ITEMS.length + recentEmoji.length);
    host.unmount();
  });

  it("draws the host's recent keys read once at opening and reports every insert", async () => {
    const [first, second] = COMPOSER_EMOJI_ITEMS;
    const onInsertEmoji = vi.fn();
    const host = mountPicker("zh-CN", { recentEmoji: [second!.key, "retired_key", first!.key], onInsertEmoji });
    const recent = () => host.findAll(".panel-section--recent-emoji button").map((cell) => cell.attributes("aria-label"));
    const before = recent();
    expect(before).toHaveLength(2);
    expect(host.get(".panel-section--recent-emoji .section-heading").text()).toBe("最近使用");
    await host.findAll(".panel-section--recent-emoji button")[1]!.trigger("click");
    expect(onInsertEmoji).toHaveBeenCalledWith(first!.key);
    expect(recent()).toEqual(before);
    host.unmount();
  });

  it("shows no recent row without recent keys", () => {
    const host = mountPicker("zh-CN");
    expect(host.find(".panel-section--recent-emoji").exists()).toBe(false);
    host.unmount();
  });

  it("always says on the sticker page that a tap sends", () => {
    const host = mountPicker("zh-CN", { activeTab: "sticker" });
    expect(host.get(".panel-hint").text()).toBe("点按即发送");
    expect(host.find(".panel-search").exists()).toBe(false);
    host.unmount();
  });

  it("omits relative url for bundled classic and gifs packs and keeps http(s) url only for runtime packs", async () => {
    const onSendSticker = vi.fn();
    registerComposerStickerPacks([
      {
        packageId: "runtime_remote",
        title: "Remote Pack",
        stickers: [
          { stickerId: "party", url: "https://cdn.example/stickers/party.webp" },
          { stickerId: "local_only", url: "/local/stickers/local_only.webp" },
        ],
      },
    ]);
    const host = mountPicker("zh-CN", { activeTab: "sticker", onSendSticker });
    try {
      const pickVisibleSticker = async (index = 0) => {
        const cell = host.findAll(".panel-section:last-child .asset-cell--sticker")[index]!;
        cell.getComponent(FrozenStickerThumb).vm.$emit("ready", true);
        await nextTick();
        await cell.trigger("click");
        await flushPromises();
      };

      // 1. Bundled classic pack ("头像贴纸"): no relative url emitted.
      await pickVisibleSticker(0);
      expect(onSendSticker).toHaveBeenLastCalledWith({
        picks: [{ stickerId: COMPOSER_CLASSIC_STICKER_ITEMS[0]!.stickerId, packageId: "classic" }],
      });
      expect("url" in onSendSticker.mock.calls.at(-1)![0].picks[0]).toBe(false);

      // 2. Bundled default pack ("默认贴纸" / gifs): no relative url emitted.
      const packTabs = () => host.findAll(".panel-packs button");
      await packTabs()[1]!.trigger("click");
      await nextTick();
      await pickVisibleSticker(0);
      expect(onSendSticker).toHaveBeenLastCalledWith({
        picks: [{ stickerId: COMPOSER_DEFAULT_STICKER_ITEMS[0]!.stickerId, packageId: "gifs" }],
      });
      expect("url" in onSendSticker.mock.calls.at(-1)![0].picks[0]).toBe(false);

      // 3. Runtime pack: keeps http(s) url, omits non-http(s) relative url.
      await packTabs()[2]!.trigger("click");
      await nextTick();
      await pickVisibleSticker(0);
      expect(onSendSticker).toHaveBeenLastCalledWith({
        picks: [{ stickerId: "party", packageId: "runtime_remote", url: "https://cdn.example/stickers/party.webp" }],
      });

      await pickVisibleSticker(1);
      expect(onSendSticker).toHaveBeenLastCalledWith({
        picks: [{ stickerId: "local_only", packageId: "runtime_remote" }],
      });
      expect("url" in onSendSticker.mock.calls.at(-1)![0].picks[0]).toBe(false);
    } finally {
      unregisterComposerStickerPack("runtime_remote");
      host.unmount();
    }
  });
});
