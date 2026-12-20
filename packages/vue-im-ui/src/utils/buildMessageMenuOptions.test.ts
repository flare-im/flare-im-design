import { describe, expect, it } from "vitest";
import type { MessageLike } from "../shared/contracts/messageRow";
import { buildMessageContextSheetModel, buildMessageMenuItems, resolveMessageMenuAction, type MessageMenuExtension } from "./buildMessageMenuOptions";
import { mergeMessageMenuConfig, narrowMessageActionAvailability } from "../shared/config/messageMenu";
import { messageActionAvailability } from "./messageActionAvailability";
import { actionMenuEntries } from "../shared/contracts/action-menu";

const message: MessageLike = {
  serverId: "server-1", clientMsgId: "client-1", senderId: "ivy", senderDisplayName: "Ivy",
  conversationSeq: 3, createdAt: 1_736_922_600_000, clientCreatedAt: 1_736_922_600_000, messageType: 1,
  content: { contentType: "text", data: { text: "Release notes are up" } }, status: "read",
  isRecalled: false, isRead: true, timelineKey: "server:server-1", timelineSortTs: 1, attributes: {},
};
const config = { actions: { reply: true, forward: true } };
const keys = (omit?: readonly string[]) =>
  buildMessageMenuItems(message, "me", config, undefined, omit).map((item) => item.id);

describe("buildMessageMenuItems", () => {
  it("offers only original card titles and requires explicit permission for selecting body text", () => {
    const copy = (data: Record<string, unknown>, contentType = "card", canCopy = true) =>
      buildMessageMenuItems({ ...message, content: { contentType, data } }, "me",
        { availability: () => ({ canCopy }) }, key => key).find(item => item.id === "copy");
    expect(copy({ title: "  ", description: "hidden" })).toBeUndefined();
    expect(copy({ title: "user", id: "user" })).toBeUndefined();
    expect(copy({ title: "https://example.org", url: "https://example.org" }, "link_card")).toBeUndefined();
    expect(copy({ title: "card" }, "card", false)).toBeUndefined();
    expect(copy({ title: "Ada" })?.label).toMatch(/复制标题|Copy title/);
    const selection = (canCopy?: boolean, enabled = true) => buildMessageMenuItems(message, "me",
      { actions: { copy: enabled }, availability: () => ({ canCopy }) }).some(item => item.id === "selectText");
    expect(selection()).toBe(false);
    expect(selection(false)).toBe(false);
    expect(selection(true, false)).toBe(false);
    expect(selection(true)).toBe(true);
  });
  it("replaces audio save with cancellation and offers locate only after completion", () => {
    const voice = { ...message, messageType: 3, content: { contentType: "audio", data: { audioId: "clip" } } };
    const actions = (saving: boolean, allowed: boolean) => buildMessageMenuItems(voice, "me", {
      availability: () => ({ canSave: allowed }),
      resolveMediaAction: () => saving ? "save" : "locate",
      mediaSave: () => ({ downloading: saving, saved: !saving, cancel: saving ? () => undefined : undefined, run: () => undefined }),
    }).map(item => item.id);
    expect(actions(true, true)).toContain("cancelSave");
    expect(actions(true, true)).not.toContain("save");
    expect(actions(true, false)).not.toContain("cancelSave");
    expect(actions(false, true)).toContain("locate");
    expect(actions(false, false)).not.toContain("locate");
  });

  it("offers rich editing only with an unambiguous original source and a permitted edit", () => {
    const rich = (data: Record<string, unknown>, allowed = true) =>
      buildMessageMenuItems({ ...message, messageType: 15, content: { contentType: "rich_text", data } }, "ivy",
        { availability: () => ({ canEdit: allowed }) }).some(item => item.id === "edit");
    const sourcePayload = { markdown: "**team**", html: "<p>team</p>" };
    expect(rich({ plainText: "team", docJson: "{}" })).toBe(false);
    expect(rich({ sourcePayload })).toBe(false);
    expect(rich({ sourcePayload, inputFormat: "html" })).toBe(true);
    expect(rich({ sourcePayload, inputFormat: "markdown" }, false)).toBe(false);
    expect(rich({ sourcePayload: { markdown: "  " } })).toBe(false);
    expect(rich({ sourcePayload: { markdown: "**team**" } })).toBe(true);
    expect(rich({ sourcePayload, inputFormat: "doc_json" })).toBe(false);
    expect(rich({ sourcePayload, inputFormat: "html", inputFormatVersion: "1" })).toBe(false);
  });

  it("offers copy and selectText for quoted text/rich replies and never copies missing currentContent", () => {
    const quotedText: MessageLike = {
      ...message,
      messageType: 11,
      content: {
        contentType: "quote",
        data: {
          quotedTextPreview: "original quoted text",
          currentContent: { contentType: "text", data: { text: "sdfsa" } },
        },
      },
    };
    const items = buildMessageMenuItems(quotedText, "me", {
      actions: { copy: true, reply: true, forward: true },
      availability: () => ({ canCopy: true }),
    });
    expect(items.map((item) => item.id)).toEqual(expect.arrayContaining(["copy", "selectText"]));

    const quotedCard: MessageLike = {
      ...message,
      messageType: 11,
      content: {
        contentType: "quote",
        data: {
          quotedTextPreview: "original quoted text",
          currentContent: { contentType: "card", data: { title: "Ada" } },
        },
      },
    };
    const cardCopy = buildMessageMenuItems(quotedCard, "me", {
      actions: { copy: true },
      availability: () => ({ canCopy: true }),
    }).find((item) => item.id === "copy");
    expect(cardCopy?.label).toMatch(/复制标题|Copy title/);

    const missingCurrent: MessageLike = {
      ...message,
      messageType: 11,
      content: { contentType: "quote", data: { quotedTextPreview: "must not copy" } },
    };
    expect(buildMessageMenuItems(missingCurrent, "me", { actions: { copy: true } }).map((item) => item.id))
      .not.toContain("copy");
  });

  it("offers reply and forward where no other control does (right-click, tablet long-press)", () => {
    expect(keys()).toEqual(expect.arrayContaining(["reply", "forward"]));
  });

  it("lays out the quick, list and danger sections of the layout vectors, with 表情回应 › after the first", () => {
    const all = { actions: { reply: true, forward: true, copy: true, recall: true, deleteSelf: true, multiSelect: true, react: true } };
    const own = { ...message, senderId: "me" };
    const drawn = actionMenuEntries(buildMessageMenuItems(own, "me", all))
      .map((entry) => (entry.kind === "item" ? entry.item.id : "|"));
    expect(drawn.slice(0, 5)).toEqual(["reply", "forward", "copy", "multiSelect", "reactions"]);
    expect(drawn.slice(drawn.lastIndexOf("|"))).toEqual(["|", "recall", "deleteSelf"]);
    const sheet = buildMessageContextSheetModel(own, "me", all);
    expect(sheet.quick.map((item) => item.key)).toEqual(["reply", "forward", "copy", "multiSelect"]);
    expect(sheet.danger.map((item) => [item.key, item.danger])).toEqual([["recall", true], ["deleteSelf", true]]);
  });

  it("names the kit's legal ids and resolves them to the bubble's intents", () => {
    expect(resolveMessageMenuAction(message, "deleteSelf")).toEqual({ type: "emit", event: "delete", payload: "server-1" });
    expect(resolveMessageMenuAction(message, "multiSelect")).toEqual({ type: "emit", event: "multiSelect", payload: "server-1" });
    expect(resolveMessageMenuAction(message, "save")).toEqual({ type: "emit", event: "mediaAction", payload: { id: "server-1", action: "download" } });
    expect(resolveMessageMenuAction(message, "locate")).toEqual({ type: "emit", event: "mediaAction", payload: { id: "server-1", action: "openFolder" } });
    expect(resolveMessageMenuAction(message, "delete")).toEqual({ type: "noop" });
  });

  it("disables retry with the host's reason only on a message that cannot wait in the outbox", () => {
    const offline = { actions: { resend: true }, retryUnavailableReason: "离线，暂不可发送" };
    const custom = { ...message, senderId: "me", status: "failed", messageType: 19 } as MessageLike;
    const sheet = buildMessageContextSheetModel(custom, "me", offline);
    expect(sheet.quick[0]).toMatchObject({ key: "resend", disabled: true, disabledReason: "离线，暂不可发送" });
    const item = buildMessageMenuItems(custom, "me", offline)[0];
    expect(item).toMatchObject({ id: "resend", enabled: false, disabledReason: "离线，暂不可发送" });
    // A text goes back to the outbox offline and leaves once connected, as the engine resends it.
    const text = { ...message, senderId: "me", status: "failed" } as MessageLike;
    expect(buildMessageContextSheetModel(text, "me", offline).quick[0]).toEqual(expect.objectContaining({ key: "resend" }));
    expect(buildMessageContextSheetModel(text, "me", offline).quick[0].disabled).toBeUndefined();
  });

  it("leaves out only what the hosting surface already shows", () => {
    const hoverMore = keys(["reply"]);
    expect(hoverMore).not.toContain("reply");
    expect(hoverMore).toContain("forward");
  });

  it("places host actions by their id: deleteForMembers in the danger section, report and scan in the list", () => {
    const actions: MessageMenuExtension[] = [
      { id: "report", label: "Report", icon: "warning", available: (ctx) => !ctx.isSelf },
      { id: "deleteForMembers", label: "Delete for members", icon: "delete" },
      { id: "translate", label: "Translate", icon: "language" },
      { id: "copy", label: "Host copy" },
      { id: "hidden", label: "Hidden", visible: false },
    ];
    const withDelete = { actions: { reply: true, copy: true, deleteSelf: true } };
    const drawn = actionMenuEntries(buildMessageMenuItems(message, "me", withDelete, undefined, [], actions));
    const incoming = drawn.map((entry) => (entry.kind === "item" ? entry.item.id : "|"));
    expect(incoming.slice(incoming.lastIndexOf("|"))).toEqual(["|", "deleteSelf", "action:deleteForMembers"]);
    expect(incoming.indexOf("action:report")).toBeLessThan(incoming.indexOf("action:translate"));
    expect(incoming).toContain("copy");
    expect(incoming).not.toContain("action:copy");
    expect(incoming).not.toContain("action:hidden");
    const own = buildMessageMenuItems(message, "ivy", withDelete, undefined, [], actions).map((item) => item.id);
    expect(own).not.toContain("action:report");
    expect(resolveMessageMenuAction(message, "action:translate")).toEqual({ type: "emit", event: "action", payload: { id: "server-1", actionId: "translate" } });
  });
});

// The host's snapshot of the core's availability (what FlareMessageMenuSource.availability reads on the native kits)
// narrows the kit's own rule: a plugin card the core will not forward has no single "forward", in the menu or the sheet.
describe("the core's availability snapshot", () => {
  const card: MessageLike = {
    ...message,
    serverId: "server-card",
    clientMsgId: "client-card",
    messageType: 0,
    content: { contentType: "custom", data: { subtype: "flare.plugin.message.v1", text: "红包" } },
  };
  const snapshot = (m: MessageLike) => (m.serverId === "server-card" ? { canForward: false } : undefined);

  it("switches forward off for the message the core says cannot be forwarded, and nothing else", () => {
    const withSnapshot = { actions: { reply: true, forward: true }, availability: snapshot };
    expect(buildMessageMenuItems(card, "me", config).map((item) => item.id)).toContain("forward");
    const items = buildMessageMenuItems(card, "me", withSnapshot).map((item) => item.id);
    expect(items).not.toContain("forward");
    expect(items).toContain("reply");
    expect(buildMessageMenuItems(message, "me", withSnapshot).map((item) => item.id)).toContain("forward");
    expect(buildMessageContextSheetModel(card, "me", withSnapshot).quick.map((item) => item.key)).not.toContain("forward");
  });

  it("can only switch an action off, never on", () => {
    const pending = { ...message, status: "sending" } as MessageLike;
    const items = buildMessageMenuItems(pending, "me", { actions: { forward: true }, availability: () => ({ canForward: true }) });
    expect(items.map((item) => item.id)).not.toContain("forward");
    const own = messageActionAvailability(message, {
      currentUserId: "me", isConnected: true, isPending: false, isPinned: false, isFailed: false, multiSelectMode: false,
    });
    expect(narrowMessageActionAvailability(own, { canForward: false, canCopy: true })).toEqual({ ...own, canForward: false });
    expect(narrowMessageActionAvailability(own, null)).toBe(own);
  });

  it("narrows across config layers", () => {
    const merged = mergeMessageMenuConfig({ availability: () => ({ canForward: true, canPin: false }) }, { availability: snapshot });
    expect(merged.availability?.(card)).toEqual({ canForward: false, canPin: false });
    expect(merged.availability?.(message)).toEqual({ canForward: true, canPin: false });
  });
});
