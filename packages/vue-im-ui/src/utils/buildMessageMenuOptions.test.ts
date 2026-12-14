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

  it("disables retry with the host's reason while it cannot send", () => {
    const failed = { ...message, senderId: "me", status: "failed" } as MessageLike;
    const sheet = buildMessageContextSheetModel(failed, "me", { actions: { resend: true }, retryUnavailableReason: "离线，暂不可发送" });
    expect(sheet.quick[0]).toMatchObject({ key: "resend", disabled: true, disabledReason: "离线，暂不可发送" });
    const item = buildMessageMenuItems(failed, "me", { actions: { resend: true }, retryUnavailableReason: "离线，暂不可发送" })[0];
    expect(item).toMatchObject({ id: "resend", enabled: false, disabledReason: "离线，暂不可发送" });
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
