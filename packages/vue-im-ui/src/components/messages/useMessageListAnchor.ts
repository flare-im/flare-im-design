// Keep the visible row at the same offset while older history loads and layout settles.
import { nextTick } from "vue";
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

  function cancelAnchorRestore(): void {
    anchorGeneration += 1;
    pendingPrependAnchor = null;
    preservingPrependAnchor = false;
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
    capture: capturePrependAnchor,
    restore: preservePrependAnchor,
    cancel: cancelAnchorRestore,
  };
}
