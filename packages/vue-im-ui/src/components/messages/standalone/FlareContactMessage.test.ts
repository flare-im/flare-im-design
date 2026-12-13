// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { describe, expect, it } from "vitest";
import { flareDesignTokens } from "@flareim/design-tokens";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import FlareAvatar from "../../conversation/FlareAvatar.vue";
import FlareContactMessage from "./FlareContactMessage.vue";

/** P6-10: a person's card is about 300 wide with a 48 avatar and ends in 「个人名片 ›」; a group's card is read-only. */
function render(props: Record<string, unknown>, locale = "zh-CN") {
  return mount(defineComponent({
    setup() {
      useFlareI18nProvider(locale);
      return () => h(FlareContactMessage, props);
    },
  }));
}

describe("FlareContactMessage kinds", () => {
  it("ends a person's card in its kind, with the arrow only while it opens the profile", async () => {
    const ids: string[] = [];
    const card = render({ name: "周屿", subtitle: "产品设计组", userId: "u_4f3a91", onOpen: (id: string) => ids.push(id) });
    expect(card.get(".fm-contact__kind").text()).toBe("个人名片");
    expect(card.find(".fm-contact__kind .chev").exists()).toBe(true);
    await card.get("button.fm-contact").trigger("click");
    expect(ids).toEqual(["u_4f3a91"]);
    const plain = render({ name: "周屿", userId: "u_4f3a91" }, "en-US");
    expect(plain.get(".fm-contact__kind").text()).toBe("Contact card");
    expect(plain.find(".chev").exists()).toBe(false);
  });

  it("draws the person's avatar at the card avatar size and falls back to initials without a picture", () => {
    const card = render({ name: "周屿", userId: "u1" });
    const avatar = card.getComponent(FlareAvatar);
    expect(avatar.props("size")).toBe(parseFloat(flareDesignTokens.sizes.component.personalCardAvatarSize));
    expect(avatar.props("size")).toBe(48);
    expect(card.find(".im-avatar__fallback").text()).toBe("周");
  });

  it("keeps a group's card read-only, says so, and never opens it", async () => {
    const ids: string[] = [];
    const card = render({ name: "周末徒步小队", userId: "g1", kind: "group", onOpen: (id: string) => ids.push(id) });
    expect(card.find("button").exists()).toBe(false);
    expect(card.get(".fm-contact__kind").text()).toBe("群名片 · 仅供查看");
    expect(card.find(".chev").exists()).toBe(false);
    expect(card.getComponent(FlareAvatar).props("group")).toBe(true);
    await card.get(".fm-contact").trigger("click");
    expect(ids).toEqual([]);
    expect(render({ name: "Hikers", kind: "group" }, "en-US").get(".fm-contact__kind").text()).toBe("Group card · view only");
  });

  it("shows a card of an unknown kind with no kind line and no action", () => {
    const card = render({ name: "某张卡", userId: "x1", kind: "generic", onOpen: () => {} });
    expect(card.find("button").exists()).toBe(false);
    expect(card.find(".fm-contact__kind").exists()).toBe(false);
  });

  it("sizes the card from the card width token and lets it shrink in a narrow window", () => {
    const source = readFileSync(resolve(__dirname, "FlareContactMessage.vue"), "utf8");
    expect(source).toMatch(/\.fm-contact \{[^}]*width: var\(--flare-size-component-personal-card-width\); max-width: 100%;/);
    expect(flareDesignTokens.sizes.component.personalCardWidth).toBe("300px");
  });
});
