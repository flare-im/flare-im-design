// MessageList's located row: its highlight, focus and announcement; what a screen reader is told of new messages; and
// the list's timers.
import { nextTick, ref } from "vue";
import { animateFlare, stopMotion } from "../../composables/motion";
import { messageTakesFocus } from "./timelineFocus";
import type { MessageLike } from "./MessageBubble.vue";
import { findMessage, resolveMessageId } from "../../shared/contracts/messageRow";
import { normalizeToContentElem, pickNestedPayload } from "../../utils/contentElem";
import { readString } from "../../utils/contentData";
import { previewTextFromMessageContent } from "../../utils/messagePreview";
import type { useMessageListIntents } from "./useMessageListIntents";
import type { useMessageListRows } from "./useMessageListRows";

function quoteId(message: MessageLike): string {
  if (message.content?.contentType !== "quote") return message.replyTo?.trim() ?? "";
  const content = normalizeToContentElem(message.content);
  if (!content) return "";
  const quote = pickNestedPayload(content, "quote");
  return readString(Object.keys(quote).length ? quote : content, "quotedMessageId");
}

export function useMessageListLocate(prior: ReturnType<typeof useMessageListIntents> & ReturnType<typeof useMessageListRows>) {
  const {
    t,
    locale,
    focusedMessageId,
  } = prior;
  const pendingTimers = new Set<number>();
  // Off-window quotes can still ask the host. A known hidden row must never
  // become a focus target or have a stale body read aloud when tapped.
  function quoteLocatable(message: MessageLike): boolean {
    const id = quoteId(message);
    if (!id) return false;
    const source = findMessage(prior.displayMessages.value, id);
    if (!source) return Boolean(prior.instance?.vnode.props?.onLocateMessage);
    return !source.isRecalled && (source.lifecycle?.ephemeral ?? "none") === "none" && source.lifecycle?.mutation !== "recalled"
      && source.lifecycle?.mutation !== "deleted" && source.content?.contentType !== "placeholder";
  }
  /**
   * The mark a located row wears (`spec/locate-highlight-vectors.json`): one row at a time, for one
   * window. A second locate inside that window clears the first at once — two marked rows would say
   * the jump landed twice. The window is the table's; the ring itself is drawn by
   * `.message-row--locating` in `chat/message-bubble.css`, which holds the same three stops.
   */
  const LOCATE_HIGHLIGHT_MS = 1600;
  let locatedEl: HTMLElement | null = null;
  let markVersion = 0;
  let moving: HTMLElement | null = null;

  function stopCenter() {
    if (moving) stopMotion(moving);
    moving = null;
  }

  // Commit the reading position once. Paint only the final half viewport at
  // most, without native smooth scrolling through intervening page edges.
  function center(root: HTMLElement, el: HTMLElement, smooth: boolean) {
    const before = root.scrollTop;
    el.scrollIntoView({ block: "center", behavior: "instant" });
    if (!smooth) return;
    const delta = root.scrollTop - before;
    const travel = Math.sign(delta) * Math.min(Math.abs(delta), root.clientHeight / 2);
    if (!travel) return;
    moving = root.querySelector<HTMLElement>(".message-list-content");
    if (moving) animateFlare(moving, { translate: `0 ${travel}px` }, "slow");
  }

  function clearLocated(): void {
    markVersion++;
    locatedEl?.classList.remove("message-row--locating");
    locatedEl = null;
    locateAnnouncement.value = "";
  }

  /**
   * What a screen reader is told when a jump lands. The ring tells everyone else; a reader who cannot see
   * it gets the same fact in words — which row, and what it says — from the one summary a reply strip
   * would show, so the message reads the same wherever it is named.
   */
  const locateAnnouncement = ref("");

  function spoken(message: MessageLike): { sender: string; summary: string } {
    const sender = String(message.senderDisplayName ?? "").trim() || t("quote.originalMessage");
    const ephemeral = message.lifecycle?.ephemeral ?? "none";
    const summary = ephemeral === "readOnce" ? t("message.readOnce")
      : ephemeral === "burnAfterRead" ? t("message.burned")
      : ephemeral !== "none" ? t("message.expired")
      : previewTextFromMessageContent(message.content, locale.value).trim()
      || t("preview.message");
    return { sender, summary };
  }

  function announceLocated(message: MessageLike, current: () => boolean): void {
    const words = spoken(message);
    // Repeating the same string leaves a live region silent, so it is cleared first.
    void nextTick(() => {
      if (current()) locateAnnouncement.value = t("quote.jumpedTo", words);
    });
  }

  /**
   * The timeline is a log whose own live announcing is off: the rows it mounts while the reader scrolls or jumps, and
   * the pages a host reads in, are not news. Only messages that arrive from others are, and they are said here — the
   * one, or how many.
   */
  const arrivalAnnouncement = ref("");

  function announceArrived(arrived: readonly MessageLike[]): void {
    if (!arrived.length) return;
    const words = arrived.length === 1 ? t("timeline.arrived", spoken(arrived[0])) : t("timeline.unreadCount", { count: arrived.length });
    arrivalAnnouncement.value = "";
    void nextTick(() => { arrivalAnnouncement.value = words; });
  }

  /**
   * Takes the reading cursor to the row the jump landed on. The timeline already keeps one message in the
   * Tab sequence at a time (roving tabindex), so this moves within a model the list already has rather than
   * inventing one; a pointer-driven jump shows no focus ring, because a programmatic focus does not match
   * `:focus-visible`. A row that cannot take focus — a notice, a recalled message — keeps the cursor where
   * it was, and the announcement is then the whole answer.
   */
  function focusLocated(el: HTMLElement, message: MessageLike, current: () => boolean): void {
    if (!messageTakesFocus(message)) return;
    focusedMessageId.value = resolveMessageId(message);
    void nextTick(() => {
      if (current()) el.querySelector<HTMLElement>(".message-bubble--focusable")?.focus({ preventScroll: true });
    });
  }

  function markLocated(el: HTMLElement, message: MessageLike, current: () => boolean): void {
    clearLocated();
    const version = markVersion;
    announceLocated(message, current);
    focusLocated(el, message, current);
    locatedEl = el;
    // Restart the animation when the same row is located twice in a row.
    void el.offsetWidth;
    el.classList.add("message-row--locating");
    scheduleTimer(() => {
      if (version === markVersion) clearLocated();
    }, LOCATE_HIGHLIGHT_MS);
  }

  function scheduleTimer(fn: () => void, ms: number): void {
    const timer = window.setTimeout(() => {
      pendingTimers.delete(timer);
      fn();
    }, ms);
    pendingTimers.add(timer);
  }
  return {
    quoteLocatable,
    stopCenter,
    center,
    pendingTimers,
    LOCATE_HIGHLIGHT_MS,
    locatedEl,
    clearLocated,
    locateAnnouncement,
    announceLocated,
    arrivalAnnouncement,
    announceArrived,
    focusLocated,
    markLocated,
    scheduleTimer,
  };
}
