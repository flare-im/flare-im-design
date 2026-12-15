// MessageList's swipe to reply (spec/swipe-reply-vectors.json).
import { ref, watch } from "vue";
import { FLARE_SWIPE_REPLY_ARM_DISTANCE, FLARE_SWIPE_REPLY_NONE, flareSwipeReplyGesture } from "../../shared/contracts/swipe-reply";
import type { FlareSwipeReplyGesture } from "../../shared/contracts/swipe-reply";
import type { MessageListEmit, MessageListProps } from "./useMessageList";
import type { useMessageListIntents } from "./useMessageListIntents";
import type { useMessageListLocate } from "./useMessageListLocate";
import type { useMessageListScroll } from "./useMessageListScroll";

export function useMessageListSwipeReply(props: MessageListProps, emit: MessageListEmit, prior: ReturnType<typeof useMessageListIntents> & ReturnType<typeof useMessageListLocate> & ReturnType<typeof useMessageListScroll>) {
  const {
    instance,
    scheduleTimer,
    scrollContainerRef,
    onReaderMoves,
  } = prior;
  // ── swipe to reply (spec/swipe-reply-vectors.json) ─────────────────────────────
  // Touch only, and only while the host takes `swipeReply`: the row follows the finger towards the trailing edge, the
  // reply glyph fades in up to the arming distance, and letting go past it raises the intent. The list's own vertical
  // scrolling keeps every drag that is not mostly sideways (`touch-action: pan-y` on the rows, and the shared rule).
  // Notices (system lines, recalled messages) are not messages to reply to.
  /** Vertical travel past which a drag that never went sideways belongs to the scroll for the rest of the touch. */
  const SWIPE_SCROLL_SLOP_PX = 10;
  /** How long a released row takes to settle back, after which its settling class is removed. */
  const SWIPE_SETTLE_MS = 240;
  /** Read at the time of the touch (not cached): a host may bind the listener after the first render. */
  function swipeReplyEnabled(): boolean {
    return Boolean(instance?.vnode.props?.onSwipeReply) && !props.multiSelectMode;
  }
  interface SwipeTrack {
    touchId: number;
    startX: number;
    startY: number;
    row: HTMLElement;
    messageId: string;
    rtl: boolean;
    gesture: FlareSwipeReplyGesture;
  }
  let swipeTrack: SwipeTrack | null = null;
  /** The reply glyph beside the dragged row: where it sits in the list root, and how strongly it is drawn (0 to 1). */
  const swipeAffordance = ref<{ top: number; height: number; progress: number } | null>(null);

  function swipeRowFor(target: EventTarget | null): HTMLElement | null {
    if (!(target instanceof Element)) return null;
    // A control that drags on its own (a slider, a text field) keeps its gesture.
    if (target.closest("input, textarea, select, [contenteditable='true'], [role='slider']")) return null;
    const row = target.closest<HTMLElement>(".message-row[data-message-id]");
    if (!row || row.dataset.ephemeral || row.dataset.surface === "centered" || row.classList.contains("message-row--system")
      || row.classList.contains("message-row--recalled")) return null;
    return row;
  }

  function onTimelineTouchStart(event: TouchEvent): void {
    onReaderMoves();
    releaseSwipe(false);
    if (!swipeReplyEnabled() || event.touches?.length !== 1) return;
    const touch = event.touches[0];
    const row = swipeRowFor(event.target);
    const messageId = row?.dataset.messageId;
    if (!touch || !row || !messageId) return;
    const rtl = typeof getComputedStyle === "function" && getComputedStyle(row).direction === "rtl";
    swipeTrack = { touchId: touch.identifier, startX: touch.clientX, startY: touch.clientY, row, messageId, rtl, gesture: FLARE_SWIPE_REPLY_NONE };
  }

  function onTimelineTouchMove(event: TouchEvent): void {
    const track = swipeTrack;
    if (!track) return;
    const touches = Array.from(event.touches ?? []);
    const touch = touches.find((item) => item.identifier === track.touchId);
    if (!touch || touches.length !== 1) {
      releaseSwipe(false);
      return;
    }
    const dx = touch.clientX - track.startX;
    const dy = touch.clientY - track.startY;
    const gesture = flareSwipeReplyGesture(dx, dy, { rtl: track.rtl });
    // The scroll took this touch: it never went sideways and has moved up or down.
    if (gesture.travel === 0 && track.gesture.travel === 0 && Math.abs(dy) > SWIPE_SCROLL_SLOP_PX) {
      swipeTrack = null;
      return;
    }
    track.gesture = gesture;
    drawSwipe(track);
  }

  function onTimelineTouchEnd(event: TouchEvent): void {
    const track = swipeTrack;
    if (!track) return;
    const ended = Array.from(event.changedTouches ?? []).some((item) => item.identifier === track.touchId);
    if (!ended) return;
    releaseSwipe(event.type === "touchend" && track.gesture.armed);
  }

  function drawSwipe(track: SwipeTrack): void {
    const travel = track.gesture.travel;
    track.row.classList.add("message-row--swiping");
    track.row.classList.remove("message-row--swipe-settling");
    track.row.style.transform = travel > 0 ? `translateX(${track.rtl ? -travel : travel}px)` : "";
    const root = scrollContainerRef.value?.parentElement;
    if (!root || travel <= 0) {
      swipeAffordance.value = null;
      return;
    }
    const rootRect = root.getBoundingClientRect();
    const rowRect = track.row.getBoundingClientRect();
    swipeAffordance.value = {
      top: rowRect.top - rootRect.top,
      height: rowRect.height,
      // Full strength exactly at the arming distance: the reader sees that letting go replies before doing it.
      progress: Math.min(1, travel / FLARE_SWIPE_REPLY_ARM_DISTANCE),
    };
  }

  /** Puts the dragged row back (animated unless the reader asked for less motion) and replies when `reply`. */
  function releaseSwipe(reply: boolean): void {
    const track = swipeTrack;
    swipeTrack = null;
    swipeAffordance.value = null;
    if (!track) return;
    const { row } = track;
    row.classList.remove("message-row--swiping");
    if (row.style.transform) {
      row.classList.add("message-row--swipe-settling");
      row.style.transform = "";
      scheduleTimer(() => row.classList.remove("message-row--swipe-settling"), SWIPE_SETTLE_MS);
    }
    if (reply && swipeReplyEnabled()) emit("swipeReply", track.messageId);
  }

  // Entering multi-select mid-drag puts the row back without replying.
  watch(() => props.multiSelectMode, (selecting) => { if (selecting) releaseSwipe(false); });
  return {
    SWIPE_SCROLL_SLOP_PX,
    SWIPE_SETTLE_MS,
    swipeReplyEnabled,
    swipeTrack,
    swipeAffordance,
    swipeRowFor,
    onTimelineTouchStart,
    onTimelineTouchMove,
    onTimelineTouchEnd,
    drawSwipe,
    releaseSwipe,
  };
}
