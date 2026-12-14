import type { FlareConversationRowModel } from "./conversation";

/** Cross-platform precedence, also exercised by spec/conversation-state-vectors.json. */
export function conversationPreviewKind(item: Pick<FlareConversationRowModel, "failed" | "draft" | "typing" | "mentioned">) {
  if (item.failed) return "failed";
  if (item.draft?.trim()) return "draft";
  if (item.typing) return "typing";
  if (item.mentioned) return "mention";
  return "normal";
}

export function conversationUnreadCount(count = 0): number {
  return Number.isFinite(count) ? Math.max(0, Math.floor(count)) : 0;
}

export function conversationUnreadLabel(count = 0): string {
  const value = conversationUnreadCount(count);
  return value > 999 ? "999+" : String(value);
}
