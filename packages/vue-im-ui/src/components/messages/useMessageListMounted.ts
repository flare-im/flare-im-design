// MessageList's mounted rows: the run of the window's messages it keeps in the DOM. A long history mounts (and resolves
// the pictures of) the rows around the reader rather than every row: the run grows at an edge as the reader nears it
// and drops rows far past the viewport. Mounted rows keep their real heights; nothing is estimated, so the scrollbar
// and the anchors work on laid-out rows exactly as they do for a short window.
import { computed, nextTick, ref, type Ref } from "vue";
import type { MessageLike } from "./MessageBubble.vue";

/** Messages mounted when the list opens at its newest row or around a message outside the run. */
export const MESSAGE_LIST_OPEN_ROWS = 30;
/** An edge grows while less laid-out content than this lies beyond the viewport there, in CSS px. */
export const MESSAGE_LIST_GROW_WITHIN_PX = 1000;
/** Rows lying wholly further than this beyond the viewport are dropped: well past the growth distance, so the two never chase each other. */
export const MESSAGE_LIST_DROP_BEYOND_PX = 2500;
/** At most this many messages join at one edge per step, also when the host adds rows at an edge the run is at. */
const STEP_ROWS = 10;
/** Steps one fit takes before it waits for the next scroll or layout. */
const FIT_STEPS = 8;
const ROW_SELECTOR = ".message-list-content > .message-row[data-message-id]";
const FOCUSABLE_SELECTOR = ".message-bubble--focusable, .message-select";

/** The mounted messages: indices `[start, end)` of the window's rows. */
export interface MessageListMountedRange {
  start: number;
  end: number;
}

export function useMessageListMounted(messages: Readonly<Ref<readonly MessageLike[]>>, keyOf: (message: MessageLike) => string) {
  // The run is held by the keys of its first and last rows, so a page or a message added elsewhere leaves it on the
  // same rows. A run at the oldest or the newest row takes in what the host adds there (a page the reader asked for,
  // a message that arrived), a step at a time.
  const changed = ref(0);
  let first = "";
  let last = "";
  let oldest = true;
  let newest = true;
  let resolved: MessageListMountedRange = { start: 0, end: 0 };

  const range = computed<MessageListMountedRange>(() => {
    void changed.value;
    const rows = messages.value;
    const count = rows.length;
    const at = (key: string) => (key ? rows.findIndex((row) => keyOf(row) === key) : -1);
    let start = at(first);
    let lastAt = at(last);
    let end = count;
    if (start < 0 && lastAt < 0) {
      // Nothing of the run is left (the first rows, another window or conversation): the newest rows.
      start = Math.max(0, count - MESSAGE_LIST_OPEN_ROWS);
    } else {
      // A row at one end was removed: the row now in its place.
      if (start < 0) start = Math.min(resolved.start, lastAt);
      if (lastAt < 0) lastAt = Math.min(Math.max(resolved.end - 1, start), count - 1);
      if (oldest) start = Math.max(0, start - STEP_ROWS);
      end = newest ? Math.min(count, lastAt + 1 + STEP_ROWS) : lastAt + 1;
      if (end <= start) {
        start = Math.max(0, count - MESSAGE_LIST_OPEN_ROWS);
        end = count;
      }
    }
    resolved = { start, end };
    first = count ? keyOf(rows[start]) : "";
    last = count ? keyOf(rows[end - 1]) : "";
    oldest = start === 0;
    newest = end === count;
    return resolved;
  });

  function mount(start: number, end: number): void {
    const rows = messages.value;
    if (!rows.length || end <= start) return;
    first = keyOf(rows[start]);
    last = keyOf(rows[end - 1]);
    oldest = start === 0;
    newest = end === rows.length;
    changed.value += 1;
  }

  const oldestMounted = () => range.value.start === 0;
  const newestMounted = () => range.value.end === messages.value.length;

  /** The newest rows; a run that already ends there stays as it is. */
  function mountNewest(): void {
    const count = messages.value.length;
    if (!newestMounted()) mount(Math.max(0, count - MESSAGE_LIST_OPEN_ROWS), count);
  }

  /** The rows around message `index`, unless it is mounted already. */
  function mountAround(index: number): void {
    const count = messages.value.length;
    const { start, end } = range.value;
    if (index < 0 || index >= count || (index >= start && index < end)) return;
    const from = Math.max(0, Math.min(index - MESSAGE_LIST_OPEN_ROWS / 2, count - MESSAGE_LIST_OPEN_ROWS));
    mount(from, Math.min(count, from + MESSAGE_LIST_OPEN_ROWS));
  }

  /** `rows` more messages at one edge, for a key that moves past the last mounted message. */
  function grow(edge: "start" | "end", rows = STEP_ROWS): void {
    const { start, end } = range.value;
    if (edge === "start") mount(Math.max(0, start - rows), end);
    else mount(start, Math.min(messages.value.length, end + rows));
  }

  /** One step towards the run the viewport needs, from the laid-out rows; null when it has it. */
  function nextStep(root: HTMLElement): { edge: "start" | "end"; start: number; end: number } | null {
    const rows = Array.from(root.querySelectorAll<HTMLElement>(ROW_SELECTOR));
    const { start, end } = range.value;
    // Until the DOM has caught up with the run there is nothing to measure.
    if (!rows.length || rows.length !== end - start) return null;
    const view = root.getBoundingClientRect();
    const top = rows[0].getBoundingClientRect().top;
    const bottom = rows[rows.length - 1].getBoundingClientRect().bottom;
    const average = Math.max(1, (bottom - top) / rows.length);
    const wanted = (beyond: number) =>
      Math.min(STEP_ROWS, Math.max(1, Math.ceil((MESSAGE_LIST_GROW_WITHIN_PX - beyond) / average)));
    if (start > 0 && view.top - top < MESSAGE_LIST_GROW_WITHIN_PX) {
      return { edge: "start", start: Math.max(0, start - wanted(view.top - top)), end };
    }
    if (end < messages.value.length && bottom - view.bottom < MESSAGE_LIST_GROW_WITHIN_PX) {
      return { edge: "end", start, end: Math.min(messages.value.length, end + wanted(bottom - view.bottom)) };
    }
    let above = 0;
    while (above < rows.length - 1 && rows[above].getBoundingClientRect().bottom < view.top - MESSAGE_LIST_DROP_BEYOND_PX) above++;
    if (above && keepFocus(root, rows.slice(0, above), rows.slice(above))) return { edge: "start", start: start + above, end };
    let below = 0;
    while (below < rows.length - 1 && rows[rows.length - 1 - below].getBoundingClientRect().top > view.bottom + MESSAGE_LIST_DROP_BEYOND_PX) below++;
    if (below && keepFocus(root, rows.slice(rows.length - below), rows.slice(0, rows.length - below))) {
      return { edge: "end", start, end: end - below };
    }
    return null;
  }

  /**
   * Focus inside a row about to be dropped moves to a kept row on screen first (as FlareActivityList does for a removed
   * row), so the keyboard and screen reader cursor stay in the timeline. False when no kept row can take it: the row stays.
   */
  function keepFocus(root: HTMLElement, dropped: HTMLElement[], kept: HTMLElement[]): boolean {
    const document = root.ownerDocument;
    const focused = document.activeElement;
    if (!focused || !dropped.some((row) => row.contains(focused))) return true;
    const view = root.getBoundingClientRect();
    const onScreen = (row: HTMLElement) => {
      const box = row.getBoundingClientRect();
      return box.bottom > view.top && box.top < view.bottom;
    };
    for (const row of [...kept.filter(onScreen), ...kept.filter((row) => !onScreen(row))]) {
      const control = row.querySelector<HTMLElement>(FOCUSABLE_SELECTOR);
      control?.focus({ preventScroll: true });
      if (control && document.activeElement === control) return true;
    }
    return false;
  }

  /** Keeps the first row on screen where it is while rows change above it (browsers without scroll anchoring). */
  function holdReadingRow(root: HTMLElement): () => void {
    const top = root.getBoundingClientRect().top;
    const row = Array.from(root.querySelectorAll<HTMLElement>(ROW_SELECTOR)).find((item) => item.getBoundingClientRect().bottom > top);
    if (!row) return () => {};
    const offset = row.getBoundingClientRect().top - top;
    return () => {
      if (!row.isConnected) return;
      const shift = row.getBoundingClientRect().top - root.getBoundingClientRect().top - offset;
      if (shift) root.scrollTop += shift;
    };
  }

  let fitting = false;
  /** Grows and drops rows at the edges until the run covers the viewport and its overscan, and no more. */
  async function fit(root: HTMLElement | null): Promise<void> {
    if (fitting || !root) return;
    fitting = true;
    try {
      for (let step = 0; step < FIT_STEPS; step += 1) {
        // A list that is not laid out (hidden, or not yet measured) has no viewport to cover.
        if (!root.isConnected || root.clientHeight <= 0) return;
        const next = nextStep(root);
        if (!next) return;
        const hold = next.edge === "start" ? holdReadingRow(root) : undefined;
        mount(next.start, next.end);
        await nextTick();
        hold?.();
      }
    } finally {
      fitting = false;
    }
  }

  return { mountedRange: range, oldestMounted, newestMounted, mountNewest, mountAround, growMounted: grow, fitMounted: fit };
}
