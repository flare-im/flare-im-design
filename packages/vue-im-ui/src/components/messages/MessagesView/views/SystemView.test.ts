// @vitest-environment happy-dom
import { expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { useFlareI18nProvider } from "../../../../shared/i18n/useFlareI18n";
import { resolveFlareMessage } from "../../../../shared/i18n/messages";
import SystemView from "./SystemView.vue";

const muted = JSON.stringify({ k: "im.preview.system", a: { ek: "group.muted", ik: "im.group.muted", p: { group_id: "g-1", mute_all: "true" } } });
const renamed = JSON.stringify({ k: "im.preview.system", a: { ek: "group.profile_updated", ik: "im.group.profile_updated", p: { display_name: "周末徒步群", group_id: "g-1" } } });
const withWords = JSON.stringify({ k: "im.preview.system", a: { ek: "group.muted", fb: "群已开启全员禁言", ik: "im.group.muted" } });

function render(locale: "zh-CN" | "en-US", textPreview: string) {
  return mount(defineComponent({
    setup() {
      useFlareI18nProvider(locale);
      return () => h(SystemView, {
        content: { contentType: "system", system: { eventKind: "", body: "" } } as never,
        isSelf: false,
        messageExtra: { textPreview },
      });
    },
  }));
}

it("names a timeline event without the server's words in the reader's language", () => {
  const zh = render("zh-CN", muted);
  expect(zh.text()).toBe("已开启全员禁言");
  const en = render("en-US", muted);
  expect(en.text()).toBe("All members were muted");
  const named = render("en-US", renamed);
  expect(named.text()).toBe("Group renamed to 周末徒步群");
  zh.unmount(); en.unmount(); named.unmount();
});

it("shows the server's own words for the event when it sends them", () => {
  const en = render("en-US", withWords);
  expect(en.text()).toBe("群已开启全员禁言");
  en.unmount();
});

function renderContent(locale: "zh-CN" | "en-US", system: Record<string, unknown>) {
  return mount(defineComponent({
    setup() {
      useFlareI18nProvider(locale);
      return () => h(SystemView, { content: { contentType: "system", system } as never, isSelf: false });
    },
  }));
}

it("names a friend-added line in the reader's language, while a line naming its group keeps the stored name", () => {
  const friends = renderContent("en-US", { eventKind: "relation.friendship_established", body: "你们已成为好友，可以开始聊天了" });
  expect(friends.text()).toBe(resolveFlareMessage("en-US", "systemEvent.relation.friendship_established"));
  for (const locale of ["en-US", "zh-CN"] as const) {
    const created = renderContent(locale, { eventKind: "group.created", body: "群聊「周末计划」已创建" });
    expect(created.text()).toBe("群聊「周末计划」已创建");
    const dissolved = renderContent(locale, { eventKind: "group.dissolved", body: "群聊「周末计划」已被解散" });
    expect(dissolved.text()).toBe("群聊「周末计划」已被解散");
    created.unmount(); dissolved.unmount();
  }
  friends.unmount();
});

it("reads a group profile change as a rename only when the content carries the new name", () => {
  const named = renderContent("en-US", { eventKind: "group.profile_updated", body: "群资料已更新", data: { display_name: "周末徒步群" } });
  expect(named.text()).toBe("Group renamed to 周末徒步群");
  const bare = renderContent("en-US", { eventKind: "group.profile_updated", body: "群资料已更新" });
  expect(bare.text()).toBe("群资料已更新");
  named.unmount(); bare.unmount();
});
