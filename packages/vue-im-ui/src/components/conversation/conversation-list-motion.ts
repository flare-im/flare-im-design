import type { FlareConversationListSection, FlareConversationRowModel } from "../../shared/contracts/conversation";
import { conversationUnreadCount } from "../../shared/contracts/conversation-presentation";

export type ConversationListEntry =
  | { key: string; kind: "section"; section: FlareConversationListSection }
  | { key: string; kind: "item"; item: FlareConversationRowModel };

// Keep the first surviving row at its own screen Y, even if the old anchor
// vanished. If the whole tail disappeared, use the nearest preceding row.
export function preservedTop(
  top: number, previous: ConversationListEntry[], before: number[], next: ConversationListEntry[], after: number[],
) {
  const indexes = new Map(next.map((entry, index) => [entry.key, index]));
  let target = top;
  for (let i = 0; i < previous.length; i++) {
    const entry = previous[i];
    if (entry.kind !== "item") continue;
    const index = indexes.get(entry.key);
    if (index === undefined) continue;
    target = top + after[index] - before[i];
    if (before[i + 1] > top) break;
  }
  return target;
}

// A batch or reorder is already legible in its final layout. One new row
// gets a cue as a whole, a new counter only on the badge itself.
export function conversationCue(previous: ConversationListEntry[], next: ConversationListEntry[]) {
  if (!previous.length || next.length < previous.length || next.length > previous.length + 1) return;
  let badge = -1;
  const added = next.length - previous.length;
  for (let i = 0; i < previous.length; i++) {
    const before = previous[i];
    const after = next[i + added];
    if (before.key !== after.key) return;
    if (before.kind !== "item" || after.kind !== "item" || before.item.unreadCount === after.item.unreadCount) continue;
    if (added || badge >= 0 || conversationUnreadCount(before.item.unreadCount) || !conversationUnreadCount(after.item.unreadCount)) return;
    badge = i;
  }
  const index = added ? 0 : badge;
  const entry = next[index];
  if (entry?.kind === "item") return { index, id: entry.item.id, badge: !added };
}
