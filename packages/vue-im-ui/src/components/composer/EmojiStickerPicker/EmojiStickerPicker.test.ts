// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { describe, expect, it, vi } from "vitest";
import { defineComponent, h, type Component } from "vue";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import { COMPOSER_EMOJI_ITEMS } from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import EmojiStickerPicker from "./index.vue";

function mountPicker(locale: "zh-CN" | "en-US", props: Record<string, unknown> = {}) {
  return mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    return () => h(EmojiStickerPicker as Component, { activeTab: "emoji", ...props });
  } }), { attachTo: document.body });
}

describe("EmojiStickerPicker", () => {
  it("speaks the provider locale in headings, tabs and the send button", () => {
    const host = mountPicker("zh-CN", { canSend: true });
    expect(host.get("section.composer-emoji-sticker-panel").attributes("aria-label")).toBe("表情与贴纸");
    expect(host.findAll(".section-heading").map((heading) => heading.text())).toContain("所有表情");
    expect(host.get(".panel-send-btn").text()).toBe("发送");
    const emojiTab = host.get("button.tab-btn");
    expect(emojiTab.attributes("aria-label")).toBe("表情");
    expect(emojiTab.attributes("aria-pressed")).toBe("true");
    expect(host.html()).not.toMatch(/Frequently used|Default emoji|More emoji|Sticker packs/);
    host.unmount();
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

  it("renders only controls that do something", () => {
    const host = mountPicker("zh-CN");
    for (const button of host.findAll(".panel-tabbar button")) {
      expect(button.attributes("aria-label") || button.text()).toBeTruthy();
    }
    expect(host.find(".tab-btn--plus").exists()).toBe(false);
    host.unmount();
  });

  // P6-3: search, the recent row frozen at opening and the sticker page's constant hint.
  it("searches by the Chinese name or the English key and says when nothing matches", async () => {
    const host = mountPicker("en-US");
    const search = host.get(".panel-search input");
    // The first bundled key is `alien`, 外星人 in Chinese.
    const alien = COMPOSER_EMOJI_ITEMS[0]!;
    const alienLabel = host.findAll(".asset-grid--emoji button")[0]!.attributes("aria-label");
    await search.setValue(alien.key.toUpperCase());
    expect(host.findAll(".asset-grid--emoji button").map((cell) => cell.attributes("aria-label"))).toContain(alienLabel);
    await search.setValue("外星人");
    expect(host.findAll(".asset-grid--emoji button").map((cell) => cell.attributes("aria-label"))).toEqual([alienLabel]);
    await search.setValue("no-such-emoji-anywhere");
    expect(host.find(".asset-grid--emoji").exists()).toBe(false);
    expect(host.get(".section-empty[role=status]").text()).toBe("No matching emoji");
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
});
