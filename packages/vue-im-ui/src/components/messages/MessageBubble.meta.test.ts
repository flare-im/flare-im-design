// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount } from "@vue/test-utils";
import { h } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import FlareIcon from "../general/FlareIcon.vue";
import MessageBubble from "./MessageBubble.vue";
import MessageMeta from "./MessageMeta.vue";
import { defaultMessageLifecycle } from "../../shared/contracts/message-lifecycle";
import { flareImageGalleryItems } from "../../utils/imageGallery";
import { messageTakesFocus } from "./timelineFocus";

const hosts: ReturnType<typeof mount>[] = [];
const contents: MessageLike["content"][] = [
  { contentType: "image", image: { url: "/photo.webp" } },
  { contentType: "video", video: { url: "/clip.mp4" } },
  { contentType: "sticker", sticker: { url: "/sticker.webp" } },
  { contentType: "emoji", emoji: { key: "grinning_face" } },
  { contentType: "text", text: { text: "[grinning_face]" } },
];

function setup(
  content: MessageLike["content"],
  self = true,
  layoutMode: "pc" | "h5" = "pc",
  extra: Partial<MessageLike> = {},
  listeners: Record<string, unknown> = {},
  bubbleProps: Record<string, unknown> = {},
) {
  const message: MessageLike = {
    serverId: "server-1", clientMsgId: "client-1", senderId: self ? "me" : "ivy",
    senderDisplayName: "Ivy", conversationSeq: 1, createdAt: 1_736_922_600_000,
    clientCreatedAt: 1_736_922_600_000, messageType: 1, content, status: "read",
    isRecalled: false, isRead: true, timelineKey: "message-1", timelineSortTs: 1,
    attributes: {}, ...extra,
  };
  const host = mount(FlareUiProvider, {
    props: { layoutMode, themeMode: "light", locale: "zh-CN" },
    slots: { default: () => h(MessageBubble, { message, self, currentUserId: "me", ...bubbleProps, ...listeners }) },
    global: { stubs: { MessageContentView: { template: '<div class="test-media">Media</div>' } } },
  });
  hosts.push(host);
  return host.findComponent(MessageBubble);
}

afterEach(() => hosts.splice(0).forEach(host => host.unmount()));

describe("timeline notices", () => {
  it.each(["readOnce", "burnAfterRead", "expired"] as const)("C126–128 keeps %s out of all ordinary controls", async (ephemeral) => {
    const openEphemeral = vi.fn();
    const extra = { lifecycle: { ...defaultMessageLifecycle, ephemeral }, textPreview: "private" };
    const view = setup({ contentType: "image", image: { url: "https://example.com/private.png" } }, false, "pc",
      extra, {}, { openEphemeral });
    const message = view.props("message");
    expect(messageTakesFocus(message)).toBe(false);
    expect(flareImageGalleryItems([message])).toEqual([]);
    expect(view.html()).not.toMatch(/private|test-media|message-menu|message-hover-toolbar/);
    expect(setup(contents[0], false, "h5", extra, {}, { multiSelectMode: true })
      .find(".message-select").exists()).toBe(false);
    if (ephemeral === "expired") {
      expect(view.text()).toContain("已过期");
      expect(view.find("button").exists()).toBe(false);
      const senderExpired = setup(contents[0], true, "pc", extra, {}, { openEphemeral });
      expect(senderExpired.text()).toContain("对方已查看并销毁");
      expect(senderExpired.text()).toContain("对方已查看并销毁，或已超过可查看时间。");
      expect(senderExpired.find("button").exists()).toBe(false);
      return;
    }
    const senderActive = setup(contents[0], true, "pc", extra, {}, { openEphemeral });
    expect(senderActive.find(".ephemeral-card button").exists()).toBe(false);
    expect(senderActive.text()).toContain(
      ephemeral === "readOnce"
        ? "已发送仅看一次照片，仅对方可查看一次。"
        : "已发送阅后销毁消息，仅对方可查看一次。",
    );
    expect(senderActive.text()).not.toContain(ephemeral === "readOnce" ? "关闭后无法再次查看。" : "打开 10 秒后或关闭时销毁。");
    expect(setup(contents[0], false, "pc", extra).get(".ephemeral-card button").attributes("disabled")).toBeDefined();
    await view.get(".ephemeral-card button").trigger("click");
    expect(openEphemeral).toHaveBeenCalledExactlyOnceWith(message);
  });
  it("uses the stored event label when the system notice carries just an event kind", () => {
    const bubble = setup({ contentType: "system", data: { eventKind: "group.created" } }, false, "pc", {
      textPreview: JSON.stringify({ k: "im.preview.system", a: { ek: "group.created", fb: "群聊「周末计划」已创建" } }),
    });
    expect(bubble.get(".message-recalled-hint").text()).toBe("群聊「周末计划」已创建");
  });

  it("keeps the full notification body ahead of its preview", () => {
    const bubble = setup({ contentType: "notification", data: { body: "较完整的通知正文" } }, false, "h5", {
      textPreview: "较短的预览",
    });
    expect(bubble.get(".message-recalled-hint").text()).toBe("较完整的通知正文");
  });
});

describe("media message metadata", () => {
  it("keeps pin indicators with the time for compact text, media and reaction footers", () => {
    for (const layout of ["pc", "h5"] as const) {
      for (const content of [{ contentType: "text", text: { text: "pinned" } }, contents[0]]) {
        for (const reactions of [undefined, [{ emoji: "👍", count: 1, selected: false }]]) {
          const bubble = setup(content, false, layout, { pinned: true, reactions });
          const meta = bubble.getComponent(MessageMeta);
          expect(meta.props('pinned')).toBe(true);
          expect(meta.find('[role="img"][aria-label="置顶消息"]').exists()).toBe(true);
          expect(bubble.find('.message-pin-marker').exists()).toBe(false);
          expect(bubble.findAll('.message-meta-row__pin')).toHaveLength(1);
        }
      }
    }
  });
  for (const layout of ["pc", "h5"] as const) {
    for (const self of [false, true]) {
      it.each(contents)(`keeps $contentType metadata below media in ${layout}, self=${self}`, (content) => {
        const bubble = setup(content, self, layout);
        expect(bubble.find(".message-bubble--chromeless-media").exists()).toBe(true);
        const meta = bubble.findComponent(MessageMeta);
        expect(meta.props("placement")).toBe("below");
        expect(meta.props("tone")).toBe("default");
        expect(meta.props("status")).toBe(self ? "read" : undefined);
        expect(bubble.get(".message-bubble-body").element.nextElementSibling).toBe(meta.element);
      });
    }
  }

  it("keeps outgoing text and quoted media on their bubble palette, and puts a voice's time under the bubble", () => {
    const text = setup({ contentType: "text", text: { text: "Hello" } }).findComponent(MessageMeta);
    expect(text.props("tone")).toBe("onOutgoing");
    expect(text.props("placement")).toBe("inline");
    const voiceRow = setup({ contentType: "audio", audio: { url: "/voice.webm" } });
    const voice = voiceRow.findComponent(MessageMeta);
    expect(voice.props("tone")).toBe("default");
    expect(voice.props("placement")).toBe("below");
    expect(voiceRow.find(".message-bubble .message-meta-row").exists(), "the time is outside the painted bubble").toBe(false);
    expect(voice.classes()).toContain("message-meta-row--under-surface");
    const quoted = setup(contents[0], true, "pc", { quotePreview: "A reference" });
    expect(quoted.find(".message-bubble--chromeless-media").exists()).toBe(false);
    expect(quoted.findComponent(MessageMeta).props("tone")).toBe("onOutgoing");
    expect(quoted.findComponent(MessageMeta).props("placement")).toBe("bubbleFooter");
  });

  it("puts a card's time under it, never over it (no overlay pill)", () => {
    for (const content of [
      { contentType: "location", location: { latitude: 1, longitude: 2 } },
      { contentType: "custom", type: "flare.plugin.message.v1", data: {} },
    ]) {
      const bubble = setup(content, true);
      expect(bubble.attributes("data-surface")).toBe("card");
      expect(bubble.find(".message-bubble--chromeless-card").exists()).toBe(true);
      const meta = bubble.findComponent(MessageMeta);
      expect(meta.props("placement")).toBe("below");
      expect(meta.props("tone")).toBe("default");
      expect(meta.classes()).not.toContain("message-meta-row--overlay");
      expect(bubble.get(".message-bubble-body").element.nextElementSibling).toBe(meta.element);
    }
  });

  it("keeps edited and ephemeral labels below media and puts the failed badge last in the meta", async () => {
    const onResend = vi.fn();
    const bubble = setup(contents[2], true, "h5", {
      status: "failed", isEdited: true, attributes: { ephemeralState: "readOnce" },
    }, { onResend });
    const meta = bubble.findComponent(MessageMeta);
    expect(meta.text()).toContain("已编辑");
    expect(meta.props("ephemeral")).toBe("readOnce");
    expect(meta.props("placement")).toBe("below");
    expect(meta.find(".message-status--failed").exists()).toBe(true);
    expect(bubble.find("[data-meta-retry]").exists()).toBe(false);
    const badge = bubble.get(".message-failed-badge button.status-failed");
    expect(badge.attributes("aria-label")).toBe("发送失败，重试");
    expect(badge.element.closest(".message-meta-row")).toBe(meta.element);
    await badge.trigger("click");
    expect(onResend).toHaveBeenCalledWith("client-1");
  });

  it("marks only the viewer's own message as failed", () => {
    const own = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "failed" });
    expect(own.find(".message-row--failed .message-bubble-self").exists()).toBe(true);
    const sent = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "sent" });
    expect(sent.find(".message-row--failed").exists()).toBe(false);
    // A failed status on someone else's message is not a state the core reports: it keeps the incoming palette.
    const peer = setup({ contentType: "text", text: { text: "Hello" } }, false, "pc", { status: "failed" });
    expect(peer.find(".message-row--failed").exists()).toBe(false);
  });

  it("retries from the badge, keeps it passive without a listener and, offline, disables retry with the reason where it cannot queue", async () => {
    const onResend = vi.fn();
    const framed = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "failed" }, { onResend });
    expect(framed.findComponent(MessageMeta).props("placement")).toBe("inline");
    await framed.get(".message-failed-badge button").trigger("click");
    expect(onResend).toHaveBeenCalledWith("client-1");
    const passive = setup(contents[0], true, "pc", { status: "failed" });
    expect(passive.find(".message-failed-badge button").exists()).toBe(false);
    expect(passive.get(".message-failed-badge").attributes("aria-label")).toBe("发送失败");
    const offline = vi.fn();
    const reason = { menuConfig: { retryUnavailableReason: "离线，暂不可发送" } };
    // A text can wait in the outbox, so it still retries offline.
    const queued = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "failed" }, { onResend: offline }, reason);
    expect(queued.get(".message-failed-badge button").attributes("aria-disabled")).toBeUndefined();
    const blocked = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "failed", messageType: 19 }, { onResend: offline }, reason);
    const key = blocked.get(".message-failed-badge button");
    expect(key.attributes("aria-disabled")).toBe("true");
    expect(key.attributes("aria-label")).toBe("发送失败，离线，暂不可发送");
    expect(key.attributes("title")).toBe("离线，暂不可发送");
    await key.trigger("click");
    expect(offline).not.toHaveBeenCalled();
    expect(blocked.get(".message-failed-badge [role=status]").text()).toBe("离线，暂不可发送");
  });

  it("draws the group read ring: empty, a sector, a solid check; a button only while the host listens (P5-4)", async () => {
    const onReadReceiptOpen = vi.fn();
    const text = { contentType: "text", text: { text: "Hello" } };
    const partial = setup(text, true, "pc", { status: "sent", readSummary: { readCount: 2, unreadCount: 3, total: 5 } }, { onReadReceiptOpen }, { conversationKind: "group" });
    const key = partial.get("button[data-read-ring]");
    expect(key.attributes("data-read-ring")).toBe("partial");
    expect(key.attributes("aria-label")).toBe("2 人已读，3 人未读，查看群消息回执");
    expect(key.attributes("title")).toBe("2 人已读，3 人未读");
    await key.trigger("mouseenter");
    expect(key.get("[role=tooltip]").text()).toBe("2 人已读，3 人未读");
    await key.trigger("focus");
    await key.trigger("mouseleave");
    expect(key.find("[role=tooltip]").exists()).toBe(true);
    await key.trigger("blur");
    expect(key.find("[role=tooltip]").exists()).toBe(false);
    expect(key.find("path.message-meta-row__ring-fill").exists()).toBe(true);
    await key.trigger("click");
    expect(onReadReceiptOpen).toHaveBeenCalledWith("server-1");
    const none = setup(text, true, "pc", { status: "sent", readSummary: { readCount: 0, unreadCount: 4, total: 4 } }, {}, { conversationKind: "group" });
    expect(none.get("[data-read-ring]").attributes("data-read-ring")).toBe("none");
    expect(none.find(".message-meta-row__ring-fill").exists()).toBe(false);
    const allRead = setup(text, true, "pc", { status: "read", readSummary: { readCount: 5, unreadCount: 0, total: 5 } }, {}, { conversationKind: "group" });
    const ring = allRead.get("[data-read-ring]");
    expect(ring.element.tagName).toBe("SPAN");
    expect(ring.attributes("role")).toBe("img");
    expect(ring.attributes("aria-label")).toBe("全部已读");
    expect(ring.find(".message-meta-row__ring-check").exists()).toBe(true);
    const single = setup(text, true, "pc", { status: "sent", readSummary: { readCount: 2, unreadCount: 3, total: 5 } }, { onReadReceiptOpen }, { conversationKind: "single" });
    expect(single.find("[data-read-ring]").exists()).toBe(false);
  });

  it("shows one check, never a double check, on a group message without a valid summary", () => {
    const bubble = setup({ contentType: "text", text: { text: "Hello" } }, true, "pc", { status: "read" }, {}, { conversationKind: "group" });
    expect(bubble.find("[data-read-ring]").exists()).toBe(false);
    expect(bubble.find(".status-sent").exists()).toBe(true);
    expect(bubble.find(".status-read").exists()).toBe(false);
  });
});

describe("multi-select and the row's reading unit", () => {
  it.each(["h5", "pc"] as const)("keeps the %s sender visible, with one keyboard target for the row", async mode => {
    const bubble = setup({ contentType: "text", data: { text: "Hello" } }, false, mode, {}, {}, {
      multiSelectMode: true, selected: true, interactiveSenderAvatar: true,
      rowPresentation: { showSenderName: true, showAvatar: true, reserveAvatarSpace: true, avatarPlacement: "leading", tail: true },
    });
    expect(bubble.get(".message-meta__name").text()).toBe("Ivy");
    expect(bubble.get(".message-avatar").element.tagName).toBe("DIV");
    const control = bubble.get<HTMLButtonElement>('button[role="checkbox"]');
    expect(control.element.tabIndex).toBe(0);
    expect(control.attributes("aria-checked")).toBe("true");
    expect(control.attributes("aria-label")).toMatch(/Ivy.*Hello/);
    expect(control.getComponent(FlareIcon).props("name")).toBe("check");
    // Space on the native button generates a click with detail zero.
    await control.trigger("click", { detail: 0 });
    await bubble.get(".message-avatar").trigger("click");
    expect(bubble.emitted("toggle-select")).toEqual([["server-1"], ["server-1"]]);
    expect(bubble.emitted("senderOpen")).toBeUndefined();
  });

  it("makes a 22px mark a whole-row target and only animates the tint when allowed", () => {
    const css = readFileSync(resolve(__dirname, "../../design-system/styles/chat/message-bubble.css"), "utf8");
    expect(css).toMatch(/\.message-row--selectable\s*\{[^}]*min-height:\s*44px/);
    expect(css).toMatch(/\.message-select\s*\{[^}]*inset:\s*0;/);
    expect(css).toMatch(/\.message-select__mark\s*\{[^}]*width:\s*22px;[^}]*height:\s*22px;/);
    expect(css).toMatch(/\.message-row--selected[^{}]*\{[^}]*var\(--flare-batch-tint\)/);
    expect(css).toMatch(/@media \(prefers-reduced-motion: no-preference\)\s*\{\s*\.message-row--selectable[^{}]*\{[^}]*background-color var\(--flare-component-motion-fast\)/);
  });

  it("makes the content inert and toggles the selection from anywhere on the row", async () => {
    const bubble = setup({ contentType: "text", text: { text: "Hello" } }, false, "pc", {}, {}, { multiSelectMode: true, selected: false });
    const body = bubble.get(".message-bubble-body");
    expect(body.classes()).toContain("message-bubble-body--inert");
    expect(body.attributes("inert")).toBeDefined();
    await bubble.get(".message-bubble").trigger("click");
    expect(bubble.emitted("toggle-select")).toEqual([["server-1"]]);
    await bubble.get(".message-select").trigger("click");
    expect(bubble.emitted("toggle-select")).toHaveLength(2);
  });

  it("names the row by sender, content summary, time and status", () => {
    const bubble = setup({ contentType: "text", data: { text: "好的" } }, true, "pc", { senderDisplayName: "我" });
    const label = bubble.get(".message-bubble").attributes("aria-label") ?? "";
    expect(label.startsWith("我，")).toBe(true);
    expect(label.endsWith("，对方已读")).toBe(true);
    expect(label.split("，")).toHaveLength(4);
  });
});

it("only puts the role beside a visible group sender", () => {
  const render = (conversationKind: string, showSenderName: boolean) => setup(
    { contentType: "text", text: { text: "Hello" } }, false, "pc", { senderRole: "owner" }, {},
    { conversationKind, rowPresentation: { showSenderName, showAvatar: true, reserveAvatarSpace: true, avatarPlacement: "leading", tail: true } },
  );
  expect(render("group", true).get(".message-meta .flare-tag--brand").text()).toBe("群主");
  expect(render("group", false).find(".flare-tag").exists()).toBe(false);
  expect(render("single", true).find(".flare-tag").exists()).toBe(false);
});

it("prefers senderAvatarLocalPath on bubble avatars and falls back to senderAvatar on error", async () => {
  const bubble = setup(
    { contentType: "text", text: { text: "Hello" } }, false, "pc",
    { senderAvatar: "https://cdn.example/ivy.png", senderAvatarLocalPath: "asset://localhost/cache/ivy.png" },
    {},
    { rowPresentation: { showSenderName: false, showAvatar: true, reserveAvatarSpace: true, avatarPlacement: "leading", tail: true } },
  );
  expect(bubble.get(".message-avatar img").attributes("src")).toBe("asset://localhost/cache/ivy.png");
  await bubble.get(".message-avatar img").trigger("error");
  expect(bubble.get(".message-avatar img").attributes("src")).toBe("https://cdn.example/ivy.png");
});
