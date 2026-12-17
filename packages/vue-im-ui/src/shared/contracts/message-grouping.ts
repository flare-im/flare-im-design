/**
 * Row presentation and date labels (docs/message-surface-and-meta.md C4). Pure rules, tested against
 * spec/message-grouping-vectors.json by all four kits. Split draws each row with its own avatar. Leading alignment groups consecutive
 * messages from the same sender. Centered rows break a group.
 */
import type { FlareConversationKind } from "./conversation";
import type { FlareMessageSurface } from "./message-surface";

export type FlareMessageAlignment = "split" | "leading";

export interface FlareMessageRowPresentation {
  showAvatar: boolean;
  reserveAvatarSpace: boolean;
  showSenderName: boolean;
  avatarPlacement: "leading" | "trailing";
  /** Draw the bubble tail (the corner next to the avatar): every bubble surface. */
  tail: boolean;
}

export interface FlareMessageGroupingOptions {
  alignment?: FlareMessageAlignment;
  showIncomingAvatar?: boolean;
  showSelfAvatar?: boolean;
  showGroupSenderName?: boolean;
}

/** What the timeline reads of a message to lay out its row. */
export interface FlareMessageGroupingItem {
  id: string;
  senderId: string;
  atMs: number;
  surface: FlareMessageSurface;
}

export function messageRowPresentation(
  item: { senderId: string; surface?: FlareMessageSurface },
  currentUserId: string,
  conversationKind: FlareConversationKind | undefined,
  options: FlareMessageGroupingOptions = {},
  grouped = false,
): FlareMessageRowPresentation {
  const self = item.senderId === currentUserId;
  const avatarPlacement = self && options.alignment !== "leading" ? "trailing" : "leading";
  const surface = item.surface ?? "bubble";
  if (surface === "centered") {
    return { showAvatar: false, reserveAvatarSpace: false, showSenderName: false, avatarPlacement, tail: false };
  }
  const avatarOn = self ? (options.showSelfAvatar ?? true) : (options.showIncomingAvatar ?? true);
  return {
    showAvatar: avatarOn && !grouped,
    reserveAvatarSpace: avatarOn,
    showSenderName: avatarPlacement === "leading" && !grouped && conversationKind === "group" && (options.showGroupSenderName ?? true),
    avatarPlacement,
    tail: surface === "bubble",
  };
}

/** Which tier a date pill reads (vectors rules.datePill). */
export type FlareTimelineDateLabel = "today" | "yesterday" | "monthDay" | "yearMonthDay";

export type FlareTimelineRow =
  | { kind: "date"; atMs: number; label: FlareTimelineDateLabel }
  | { kind: "unread" }
  | { kind: "message"; index: number; presentation: FlareMessageRowPresentation };

interface LocalDay { year: number; month: number; day: number }

/** The local calendar day of an instant: the device zone, or a fixed offset (tests). */
function localDay(ms: number, utcOffsetMinutes?: number): LocalDay {
  if (utcOffsetMinutes === undefined) {
    const d = new Date(ms);
    return { year: d.getFullYear(), month: d.getMonth(), day: d.getDate() };
  }
  const d = new Date(ms + utcOffsetMinutes * 60_000);
  return { year: d.getUTCFullYear(), month: d.getUTCMonth(), day: d.getUTCDate() };
}

const sameDay = (a: LocalDay, b: LocalDay) => a.year === b.year && a.month === b.month && a.day === b.day;

/** The date pill tier of an instant relative to now. */
export function flareTimelineDateLabel(atMs: number, nowMs: number, utcOffsetMinutes?: number): FlareTimelineDateLabel {
  const at = localDay(atMs, utcOffsetMinutes);
  const now = localDay(nowMs, utcOffsetMinutes);
  if (sameDay(at, now)) return "today";
  const yesterday = localDay(nowMs - 86_400_000, utcOffsetMinutes);
  if (sameDay(at, yesterday)) return "yesterday";
  return at.year === now.year ? "monthDay" : "yearMonthDay";
}

/**
 * The timeline's rows: a date label before the first message and at each new local day, the unread divider right
 * before `unreadFromId`, and each message with its presentation.
 */
export function flareTimelineRows(
  items: readonly FlareMessageGroupingItem[],
  context: {
    currentUserId: string;
    conversationKind?: FlareConversationKind;
    unreadFromId?: string;
    options?: FlareMessageGroupingOptions;
    nowMs?: number;
    utcOffsetMinutes?: number;
  },
): FlareTimelineRow[] {
  const { currentUserId, conversationKind, options = {}, utcOffsetMinutes } = context;
  const nowMs = context.nowMs ?? Date.now();
  const rows: FlareTimelineRow[] = [];
  let previous: LocalDay | null = null;
  items.forEach((item, index) => {
    if (item.atMs) {
      const day = localDay(item.atMs, utcOffsetMinutes);
      if (!previous || !sameDay(previous, day)) {
        rows.push({ kind: "date", atMs: item.atMs, label: flareTimelineDateLabel(item.atMs, nowMs, utcOffsetMinutes) });
      }
      previous = day;
    }
    if (context.unreadFromId && item.id === context.unreadFromId) rows.push({ kind: "unread" });
    const previousRow = rows.at(-1);
    const prior = previousRow?.kind === "message" ? items[previousRow.index] : undefined;
    const grouped = options.alignment === "leading" && prior?.surface !== "centered" && prior?.senderId === item.senderId;
    rows.push({ kind: "message", index, presentation: messageRowPresentation(item, currentUserId, conversationKind, options, grouped) });
  });
  return rows;
}
