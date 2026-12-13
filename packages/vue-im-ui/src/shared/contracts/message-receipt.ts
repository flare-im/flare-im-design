/**
 * The receipt the core SDK projects for a message (MessageReceiptView {status, readSummary?}): the mark after the
 * time, the group read ring, and the row's accessible name. Pure rules, tested against the `marks` and `labels` of
 * spec/message-receipt-vectors.json (rules in its `markRules`) by all four kits.
 */
import type { FlareConversationKind } from "./conversation";
import type { MessageStatusState } from "./message-lifecycle";

/** Group read summary of the viewer's own message; empty for conversations above the large-group threshold. */
export interface FlareMessageReadSummary {
  readCount: number;
  unreadCount: number;
  total: number;
}

/** pending three dots, sending a static clock, sent one check, read a double check, failed the red badge. */
export type FlareMessageReceiptMark = "dots" | "clock" | "check" | "doubleCheck" | "failed" | "ring";

export interface FlareMessageReadRing {
  /** none: an empty ring; partial: a sector of `fraction` from 12 o'clock; all: a solid circle with a check. */
  state: "none" | "partial" | "all";
  fraction: number;
  readCount: number;
  unreadCount: number;
}

export interface FlareMessageReceiptPresentation {
  /** The mark after the time, or null for incoming messages. */
  mark: FlareMessageReceiptMark | null;
  /** The group read ring when `mark` is "ring". */
  ring: FlareMessageReadRing | null;
}

const MARKS: Readonly<Record<MessageStatusState, FlareMessageReceiptMark>> = {
  pending: "dots",
  sending: "clock",
  sent: "check",
  read: "doubleCheck",
  failed: "failed",
};

function validSummary(summary: FlareMessageReadSummary | null | undefined): summary is FlareMessageReadSummary {
  if (!summary) return false;
  const { readCount, unreadCount, total } = summary;
  return [readCount, unreadCount, total].every((n) => Number.isInteger(n) && n >= 0)
    && total > 0 && readCount + unreadCount === total;
}

export function flareMessageReceiptPresentation(input: {
  conversationKind?: FlareConversationKind;
  self: boolean;
  status: MessageStatusState;
  readSummary?: FlareMessageReadSummary | null;
}): FlareMessageReceiptPresentation {
  if (!input.self) return { mark: null, ring: null };
  const settled = input.status === "sent" || input.status === "read";
  if (input.conversationKind !== "group" || !settled) return { mark: MARKS[input.status] ?? "check", ring: null };
  const summary = input.readSummary;
  // A group message without a valid summary shows one check, never a double check.
  if (!validSummary(summary)) return { mark: "check", ring: null };
  const state = summary.unreadCount === 0 ? "all" : summary.readCount === 0 ? "none" : "partial";
  return {
    mark: "ring",
    ring: { state, fraction: summary.readCount / summary.total, readCount: summary.readCount, unreadCount: summary.unreadCount },
  };
}

type Translate = (key: string, params?: Record<string, string | number>) => string;

/** The ring's label: "2 人已读，3 人未读", or "全部已读" when nobody is left. */
export function flareMessageReadRingLabel(ring: FlareMessageReadRing, t: Translate): string {
  return ring.unreadCount === 0
    ? t("message.readSummaryAllRead")
    : t("message.readRing", { read: ring.readCount, unread: ring.unreadCount });
}

/** The accessible name of the mark (or the ring label) for the viewer's own message; empty for none. */
export function flareMessageReceiptLabel(receipt: FlareMessageReceiptPresentation, t: Translate): string {
  if (receipt.ring) return flareMessageReadRingLabel(receipt.ring, t);
  switch (receipt.mark) {
    case "dots": return t("message.pending");
    case "clock": return t("message.sending");
    case "check": return t("message.sent");
    case "doubleCheck": return t("message.peerRead");
    case "failed": return t("message.sendFailedRetry");
    default: return "";
  }
}

/** The list separator of a locale: "，" in Chinese, ", " elsewhere. */
export function flareListSeparator(locale: string): string {
  return /^zh\b/i.test(locale) ? "，" : ", ";
}

/**
 * One reading unit per row: sender, content summary, time, then the mark's name or the ring label; empty parts
 * skipped, joined with the locale's list separator.
 */
export function flareMessageAccessibilityLabel(parts: ReadonlyArray<string | null | undefined>, locale: string): string {
  return parts.map((part) => (part ?? "").trim()).filter(Boolean).join(flareListSeparator(locale));
}
