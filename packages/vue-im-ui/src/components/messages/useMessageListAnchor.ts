// Keep the visible row at the same offset while older history loads and layout settles.
import { nextTick } from "vue";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import { restorePrependScrollTop, type ScrollAnchorSnapshot } from "../../utils/scrollAnchor";

interface AnchorEffects {
  getScrollContainer(): HTMLElement | null;
  enterBrowseMode(): void;
  updateShortTimelineSpacer(): void;
  syncAtBottomState(root: HTMLElement): void;
  scheduleTimer(fn: () => void, delay: number): void;
}

export function escapeSelectorValue(value: string): string {
  if (typeof CSS !== "undefined" && CSS.escape) return CSS.escape(value);
  return value.replace(/["\\]/g, "\\$&");
}

export function useMessageListAnchor(effects: AnchorEffects) {
  const { getScrollContainer, enterBrowseMode, updateShortTimelineSpacer, syncAtBottomState, scheduleTimer } = effects;
  type ReadingAnchor = ScrollAnchorSnapshot & { messageId?: string; offset?: number; generation: number };
  let anchorGeneration = 0;
  let pendingPrependAnchor: ReadingAnchor | null = null;
  let preservingPrependAnchor = false;
  let correctedTop: number | undefined;

  function cancelAnchorRestore(): void {
    anchorGeneration += 1;
    correctedTop = undefined;
    pendingPrependAnchor = null;
    preservingPrependAnchor = false;
  }

  // In-place reflows get one correction after Vue patches. Unlike a history prepend, they
  // must not start paging or change the reader's follow mode.
  function beforeReflow(previous: readonly MessageLike[], next: readonly MessageLike[]) {
    const root = getScrollContainer();
    if (!root || !next.length || pendingPrependAnchor || preservingPrependAnchor) return;
    if (!previous.some((row, i) => {
      const after = next[i];
      return !after || resolveMessageId(row) !== resolveMessageId(after) ||
        row.reactions?.length !== after.reactions?.length || row.isRecalled !== after.isRecalled ||
        row.lifecycle?.mutation !== after.lifecycle?.mutation || row.lifecycle?.ephemeral !== after.lifecycle?.ephemeral;
    })) return;
    const top = root.getBoundingClientRect().top;
    const rows = root.querySelectorAll<HTMLElement>(".message-list-content > .message-row[data-message-id]");
    // Rows are in timeline order. Locate the first visible one without measuring all history.
    let low = 0, high = rows.length;
    while (low < high) {
      const mid = Math.floor((low + high) / 2);
      if (rows[mid].getBoundingClientRect().bottom <= top) low = mid + 1;
      else high = mid;
    }
    if (low === rows.length) return;
    const kept = new Set(next.map(resolveMessageId));
    let index = low;
    while (index < rows.length && !kept.has(rows[index].dataset.messageId!)) index++;
    if (index === rows.length) {
      index = low - 1;
      while (index >= 0 && !kept.has(rows[index].dataset.messageId!)) index--;
    }
    const row = rows[index];
    if (!row) return;
    const offset = row.getBoundingClientRect().top - top;
    const before = root.scrollTop;
    const generation = anchorGeneration;
    return () => {
      if (generation !== anchorGeneration || !root.contains(row)) return;
      // Native scroll anchoring may already have kept the row in place.
      const shift = row.getBoundingClientRect().top - root.getBoundingClientRect().top - offset;
      if (shift) root.scrollTop += shift;
      if (root.scrollTop !== before) correctedTop = root.scrollTop;
    };
  }

  function consumeCorrection(top: number) {
    const corrected = top === correctedTop;
    correctedTop = undefined;
    return corrected;
  }

  function readingPosition() {
    const el = getScrollContainer();
    if (!el) return;
    const bounds = el.getBoundingClientRect();
    const row = Array.from(el.querySelectorAll<HTMLElement>('[data-message-id]'))
      .find(row => row.getBoundingClientRect().bottom > bounds.top && row.getBoundingClientRect().top < bounds.bottom);
    return row?.dataset.messageId ? { messageId: row.dataset.messageId, offset: row.getBoundingClientRect().top - bounds.top } : undefined;
  }

  function capturePrependAnchor(locatedRowId: string | null): void {
    const el = getScrollContainer();
    if (!el) return;
    enterBrowseMode();
    // Under a locate the located row is the anchor, at the place the locate puts it (the middle), even while the scroll
    // that takes it there is still running: the row on screen at this instant is only on the way.
    const located = locatedRowId
      ? el.querySelector<HTMLElement>(`[data-message-id="${escapeSelectorValue(locatedRowId)}"]`)
      : null;
    if (located) {
      pendingPrependAnchor = {
        messageId: locatedRowId!,
        offset: (el.clientHeight - located.getBoundingClientRect().height) / 2,
        generation: ++anchorGeneration,
        scrollTop: el.scrollTop,
        scrollHeight: el.scrollHeight,
      };
      return;
    }
    pendingPrependAnchor = {
      ...readingPosition(),
      generation: ++anchorGeneration,
      scrollTop: el.scrollTop,
      scrollHeight: el.scrollHeight,
    };
  }

  function restorePrependAnchorPosition(snapshot: ReadingAnchor): void {
    if (snapshot.generation !== anchorGeneration) return;
    const root = getScrollContainer();
    if (!root) return;
    const row = snapshot.messageId ? root.querySelector<HTMLElement>(`[data-message-id="${escapeSelectorValue(snapshot.messageId)}"]`) : null;
    root.scrollTop = row && snapshot.offset !== undefined
      ? root.scrollTop + row.getBoundingClientRect().top - root.getBoundingClientRect().top - snapshot.offset
      : restorePrependScrollTop(snapshot, root.scrollHeight);
    syncAtBottomState(root);
  }

  async function preservePrependAnchor(): Promise<void> {
    const snapshot = pendingPrependAnchor;
    pendingPrependAnchor = null;
    if (!snapshot) return;
    preservingPrependAnchor = true;
    await nextTick();
    await nextTick();
    updateShortTimelineSpacer();
    restorePrependAnchorPosition(snapshot);
    await new Promise<void>((resolve) => {
      requestAnimationFrame(() => {
        updateShortTimelineSpacer();
        restorePrependAnchorPosition(snapshot);
        requestAnimationFrame(() => {
          updateShortTimelineSpacer();
          restorePrependAnchorPosition(snapshot);
          resolve();
        });
      });
    });
    scheduleTimer(() => {
      updateShortTimelineSpacer();
      restorePrependAnchorPosition(snapshot);
    }, 90);
    scheduleTimer(() => {
      updateShortTimelineSpacer();
      restorePrependAnchorPosition(snapshot);
      if (snapshot.generation === anchorGeneration) preservingPrependAnchor = false;
    }, 260);
  }

  return {
    get pending() { return Boolean(pendingPrependAnchor); },
    get restoring() { return preservingPrependAnchor; },
    readingPosition,
    beforeReflow,
    consumeCorrection,
    capture: capturePrependAnchor,
    restore: preservePrependAnchor,
    cancel: cancelAnchorRestore,
  };
}
