// MessageList's reading position: following the tail, paging at either end, anchors, windows and locate scrolls.
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from "vue";
import { TIMELINE_FOCUS_KEYS } from "./timelineFocus";
import type { MessageLike } from "./MessageBubble.vue";
import { findMessage, resolveMessageId } from "../../shared/contracts/messageRow";
import { countAppendedItems, countPrependedItems, restorePrependScrollTop } from "../../utils";
import type { ScrollAnchorSnapshot } from "../../utils";
import { FLARE_MESSAGE_LIST_BOTTOM_WITHIN_PX, FlareMessageListBottomReport, flareMessageListLatestEntry, flareMessageListFillsViewport, flareMessageListRequests, flareMessageListWindowReplaced } from "./messageListPaging";
import type { MessageListEmit, MessageListProps } from "./useMessageList";
import type { useMessageListIntents } from "./useMessageListIntents";
import type { useMessageListRows } from "./useMessageListRows";
import type { useMessageListLocate } from "./useMessageListLocate";

const BOTTOM_STICKY_PX = FLARE_MESSAGE_LIST_BOTTOM_WITHIN_PX;
const RESIZE_STICKY_PX = 420;
/** How long the start-of-history hint stays; it floats where the first date separator sits. */
const HISTORY_START_HINT_MS = 2400;

export function useMessageListScroll(props: MessageListProps, emit: MessageListEmit, prior: ReturnType<typeof useMessageListIntents> & ReturnType<typeof useMessageListRows> & ReturnType<typeof useMessageListLocate>) {
  const {
    instance,
    listens,
    olderEnd,
    newerEnd,
    shortTimelineTopSpacerPx,
    virtualScrollTopPx,
    virtualViewportHeightPx,
    timelineKey,
    displayMessages,
    timelineRows,
    virtualOffsets,
    virtualItems,
    pendingTimers,
    clearLocated,
    markLocated,
    scheduleTimer,
  } = prior;
  const scrollContainerRef = ref<HTMLElement | null>(null);
  const footerRef = ref<HTMLElement | null>(null);
  const isAtBottom = ref(true);
  const followTail = ref(true);
  const historyStartHintVisible = ref(false);
  let historyStartHintTimer = 0;
  /** Set once the hint has been shown for this visit to the top; cleared when the reader scrolls away. */
  let historyStartHintShown = false;
  /** 离开底部时的最后一条消息 id，用于统计下方新增条数 */
  const anchorTailId = ref<string | null>(null);
  let loadOlderRequested = false;
  let loadNewerRequested = false;
  /** The reader asked for the latest messages: the window the host replaces this one with opens at its bottom. */
  let jumpToLatestRequested = false;
  /**
   * Whether the window has been detached since each watcher last saw the rows change: rows appended then are a newer
   * page. Sticky, so a host that clears `hasNewer` a tick before it hands over the page that attached the window still
   * has that page kept in place.
   */
  let rowsDetached = false;
  let tailDetached = false;
  /** The rows the tail watcher last saw, to tell a newer page from a message that arrived. */
  let tailSeenMessages: readonly MessageLike[] = [];
  let listResizeObserver: ResizeObserver | null = null;
  let footerResizeObserver: ResizeObserver | null = null;
  type ReadingAnchor = ScrollAnchorSnapshot & { messageId?: string; offset?: number; generation: number };
  let anchorGeneration = 0;
  let pendingPrependAnchor: ReadingAnchor | null = null;
  let preservingPrependAnchor = false;
  let bottomScrollGeneration = 0;
  /**
   * The window was replaced and the reader has not moved since: the list asks for no page by itself. The scroll the
   * swap itself causes is not the reader's — a browser may leave the offset at 0 (Chromium does when the tapped quote
   * leaves with the old rows: focus fixup recalculates style, and inside the timeline's size container that lays it out
   * while it is empty) or at the new end — and neither is the list placing the window or a locate landing near an end.
   */
  let requestsHeld = false;
  /**
   * The row a locate took the reader to, until the reader moves: the list's own moves keep it where the locate put it —
   * a page that lands is anchored on it, and a resize does not pull the reader to the bottom.
   */
  let locatedRowId: string | null = null;
  /** What the list tells the host about the reader being at the bottom (`atBottom`), for the conversation it last saw. */
  const bottomReport = new FlareMessageListBottomReport();
  let bottomConversationId = props.conversationId;
  /** Keys that move a focused scroller or the reading cursor: the reader moving the list as much as a wheel is. */
  const READER_SCROLL_KEYS: ReadonlySet<string> = new Set([...TIMELINE_FOCUS_KEYS, "PageUp", "PageDown", " "]);

  function onTimelineKeydown(event: KeyboardEvent): void {
    if (READER_SCROLL_KEYS.has(event.key)) onReaderMoves();
    if (!TIMELINE_FOCUS_KEYS.has(event.key) || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
    const current = event.target as HTMLElement | null;
    const container = scrollContainerRef.value;
    if (!container || !current?.classList.contains("message-bubble--focusable")) return;
    const bubbles = Array.from(container.querySelectorAll<HTMLElement>(".message-bubble--focusable"));
    const index = bubbles.indexOf(current);
    if (index < 0) return;
    event.preventDefault();
    const nextIndex = event.key === "Home" ? 0
      : event.key === "End" ? bubbles.length - 1
        : index + (event.key === "ArrowUp" ? -1 : 1);
    const next = bubbles[nextIndex];
    if (!next || next === current) return;
    next.focus({ preventScroll: true });
    next.scrollIntoView({ block: "nearest" });
  }

  // One-shot entrance for messages that arrive at the tail (just sent/received) —
  // NOT history prepends and NOT the initial mount, so the virtualized list never
  // re-animates a bubble that merely scrolls back into view. Ids clear after the
  // animation window.
  const freshIds = ref<Set<string>>(new Set());
  watch(
    () => props.messages,
    (next, prev) => {
      if (!prev || prev.length === 0 || next.length <= prev.length) return;
      const prevIds = new Set(prev.map((m) => resolveMessageId(m)));
      const appended: string[] = [];
      for (let index = next.length - 1; index >= 0; index -= 1) {
        const id = resolveMessageId(next[index]);
        if (prevIds.has(id)) break; // reached the pre-existing tail → stop
        appended.push(id);
      }
      if (!appended.length) return; // new ids were prepended (history) → skip
      if (appended.length === next.length) return; // a window replaced as a whole is not news → skip
      freshIds.value = new Set([...freshIds.value, ...appended]);
      const timer = window.setTimeout(() => {
        const cleared = new Set(freshIds.value);
        appended.forEach((id) => cleared.delete(id));
        freshIds.value = cleared;
        pendingTimers.delete(timer);
      }, 460);
      pendingTimers.add(timer);
    },
  );
  function getScrollContainer(): HTMLElement | null {
    return scrollContainerRef.value;
  }

  function updateVirtualViewport(root?: HTMLElement | null): void {
    const el = root ?? getScrollContainer();
    if (!el) return;
    virtualScrollTopPx.value = el.scrollTop;
    virtualViewportHeightPx.value = el.clientHeight;
  }

  function updateShortTimelineSpacer(): void {
    // Sparse timelines stay top anchored. Artificial bottom alignment made a
    // short conversation look detached from its header and changed on resize.
    shortTimelineTopSpacerPx.value = 0;
  }

  function scheduleShortTimelineMeasure(): void {
    const measure = () => updateShortTimelineSpacer();
    scheduleTimer(measure, 80);
    scheduleTimer(measure, 220);
    scheduleTimer(measure, 520);
  }

  function forceScrollContainerToBottom(): void {
    updateShortTimelineSpacer();
    const root = getScrollContainer();
    if (!root) return;
    root.scrollTop = Math.max(0, root.scrollHeight - root.clientHeight);
  }

  function isNearBottom(el: HTMLElement): boolean {
    return el.scrollHeight - el.scrollTop - el.clientHeight <= BOTTOM_STICKY_PX;
  }

  function isResizeNearBottom(el: HTMLElement): boolean {
    return el.scrollHeight - el.scrollTop - el.clientHeight <= RESIZE_STICKY_PX;
  }

  function clearBrowseAnchor(): void {
    anchorTailId.value = null;
  }

  function cancelPendingBottomScroll(): void {
    bottomScrollGeneration += 1;
  }

  function enableTailFollow(): void {
    followTail.value = true;
    clearBrowseAnchor();
  }

  function captureBrowseAnchor(): void {
    const list = displayMessages.value;
    const last = list[list.length - 1];
    anchorTailId.value = last ? timelineKey(last) : null;
  }

  function enterBrowseMode(): void {
    followTail.value = false;
    cancelPendingBottomScroll();
    if (!anchorTailId.value) {
      captureBrowseAnchor();
    }
  }

  const pendingBelowCount = computed(() => {
    if (isAtBottom.value || !anchorTailId.value) return 0;
    const list = displayMessages.value;
    let anchorIndex = -1;
    for (let i = list.length - 1; i >= 0; i -= 1) {
      if (timelineKey(list[i]) === anchorTailId.value) {
        anchorIndex = i;
        break;
      }
    }
    if (anchorIndex === -1) return 0;
    return list.length - 1 - anchorIndex;
  });

  // The floating key: back to the latest messages for a detached window, else the count of new ones below.
  const latestEntry = computed(() =>
    flareMessageListLatestEntry({
      hasNewer: Boolean(props.hasNewer),
      handled: listens("onJumpToLatest"),
      belowCount: pendingBelowCount.value,
    }),
  );

  function onLatestEntry(): void {
    if (latestEntry.value.action === "jumpToLatest") requestJumpToLatest();
    else {
      tellBottom(bottomReport.wentToLatest());
      void scrollToBottom();
    }
  }

  function requestJumpToLatest(): void {
    jumpToLatestRequested = true;
    emit("jump-to-latest");
  }

  const showHistoryStartHint = computed(
    () =>
      historyStartHintVisible.value &&
      !props.loadingOlder &&
      !props.hasOlder &&
      displayMessages.value.length > 0,
  );

  function syncAtBottomState(el?: HTMLElement | null): void {
    const root = el ?? getScrollContainer();
    if (!root) return;
    const next = isNearBottom(root);
    isAtBottom.value = next;
    // The bottom of a detached window is not the latest message: nothing arrives there to follow.
    if (next && !props.hasNewer) {
      enableTailFollow();
    } else {
      enterBrowseMode();
    }
    measureBottom(root);
  }

  /** Tells the host what one step of the reading position changed about the reader being at the bottom, if anything. */
  function tellBottom(answer: boolean | null): void {
    if (answer !== null) emit("atBottomChange", answer);
  }

  /** One layout or scroll, as the bottom report reads it: how far the end of the timeline is below the viewport. */
  function measureBottom(root: HTMLElement): void {
    tellBottom(bottomReport.layout(Math.max(0, root.scrollHeight - root.scrollTop - root.clientHeight)));
    fillViewport(root);
  }

  /** The window a fill asked for last: its first and last rows and how far it overflowed. */
  let fillAskedFor = "";

  /**
   * A window that fits the viewport or barely overflows it cannot be scrolled far enough to ask for a page, and one that
   * fits sends no scroll at all, so it asks by itself until it overflows or there is nothing more (`fill`). Asked once per
   * window: a page that brings no rows does not ask again. A replaced window waits for the reader, as a scroll does.
   */
  function fillViewport(root: HTMLElement): void {
    const rows = displayMessages.value;
    // A list that is not laid out (hidden, or not yet measured) has no viewport to fill.
    if (requestsHeld || rows.length === 0 || root.clientHeight <= 0) return;
    // Within the scroll range: an offset kept for the reader while rows land can run past the end until it is laid out.
    const overflow = Math.max(0, root.scrollHeight - root.clientHeight);
    const fromTop = Math.min(Math.max(0, root.scrollTop), overflow);
    const viewport = { fromTop, fromBottom: overflow - fromTop };
    if (!flareMessageListFillsViewport(viewport)) return;
    const wanted = flareMessageListRequests(viewport, olderEnd.value, newerEnd.value);
    if (!wanted.older && !wanted.newer) return;
    const shown = `${timelineKeyOrEmpty(rows[0])}|${timelineKeyOrEmpty(rows[rows.length - 1])}|${overflow}`;
    if (shown === fillAskedFor) return;
    fillAskedFor = shown;
    if (wanted.older) requestOlder(false);
    if (wanted.newer) requestNewer(false);
  }

  /** Another conversation starts the bottom report over: it answers once more after the first layout. */
  function bottomForConversation(): boolean {
    if (props.conversationId === bottomConversationId) return false;
    bottomConversationId = props.conversationId;
    bottomReport.anotherConversation();
    return true;
  }

  function hideHistoryStartHint(): void {
    window.clearTimeout(historyStartHintTimer);
    historyStartHintVisible.value = false;
    historyStartHintShown = false;
  }

  /**
   * Tells a reader who scrolled back to the start of a long history that nothing older
   * exists, once per visit to the top, then leaves so it does not keep covering the first
   * date separator. A timeline that fits on screen gets no hint: its first message is in view.
   */
  function revealHistoryStartHint(root: HTMLElement): void {
    if (historyStartHintShown || root.scrollHeight <= root.clientHeight + 1) return;
    historyStartHintShown = true;
    historyStartHintVisible.value = true;
    window.clearTimeout(historyStartHintTimer);
    historyStartHintTimer = window.setTimeout(() => {
      historyStartHintVisible.value = false;
    }, HISTORY_START_HINT_MS);
  }

  function onScroll(event: Event): void {
    const root = event.target as HTMLElement;
    updateVirtualViewport(root);
    syncAtBottomState(root);
    if (root.scrollTop > 120) {
      hideHistoryStartHint();
    } else if (root.scrollTop <= 72 && !props.loadingOlder && !props.hasOlder && displayMessages.value.length > 0) {
      revealHistoryStartHint(root);
    }
    // Pages are asked for within the shared distance of either edge (spec/message-list-paging-vectors.json), once the
    // reader has moved a replaced window.
    if (requestsHeld) return;
    const wanted = flareMessageListRequests(
      { fromTop: root.scrollTop, fromBottom: Math.max(0, root.scrollHeight - root.scrollTop - root.clientHeight) },
      olderEnd.value,
      newerEnd.value,
    );
    if (wanted.older) requestOlder(false);
    if (wanted.newer) requestNewer(false);
  }

  function requestOlder(retry = false): void {
    if (loadOlderRequested || props.loadingOlder || !props.hasOlder || (!retry && props.olderError)) return;
    loadOlderRequested = true;
    capturePrependAnchor();
    emit("load-older");
  }

  /** Rows read in below the window grow under the reader, so nothing has to be anchored first. */
  function requestNewer(retry = false): void {
    if (loadNewerRequested || props.loadingNewer || !props.hasNewer || (!retry && props.newerError)) return;
    loadNewerRequested = true;
    emit("load-newer");
  }

  function cancelAnchorRestore(): void {
    anchorGeneration += 1;
    pendingPrependAnchor = null;
    preservingPrependAnchor = false;
  }

  /** The reader moves the list (wheel, touch, pointer, key): their place is theirs again, and so is paging. */
  function onReaderMoves(): void {
    requestsHeld = false;
    locatedRowId = null;
    cancelAnchorRestore();
    tellBottom(bottomReport.readerMoved());
  }

  function shouldAutoScrollForBatch(batch: readonly MessageLike[]): boolean {
    if (!batch.length) return false;
    return batch.some((message) => message.senderId === props.currentUserId);
  }

  function shouldFollowAppendedBatch(batch: readonly MessageLike[]): boolean {
    // A message of the reader's own, added at the end, takes them to the newest row: that is the reader arriving there.
    // The newest row of a window the host replaced is not, even when it is theirs.
    if (shouldAutoScrollForBatch(batch)) tellBottom(bottomReport.wentToLatest());
    return followTail.value || isAtBottom.value || shouldAutoScrollForBatch(batch);
  }

  function capturePrependAnchor(root?: HTMLElement | null): void {
    const el = root ?? getScrollContainer();
    if (!el) return;
    enterBrowseMode();
    const bounds = el.getBoundingClientRect();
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
    const row = Array.from(el.querySelectorAll<HTMLElement>('[data-message-id]'))
      .find(row => row.getBoundingClientRect().bottom > bounds.top && row.getBoundingClientRect().top < bounds.bottom);
    pendingPrependAnchor = {
      messageId: row?.dataset.messageId,
      offset: row ? row.getBoundingClientRect().top - bounds.top : undefined,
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
      preservingPrependAnchor = false;
    }, 260);
  }

  function countAppendedMessages(
    prev: readonly MessageLike[],
    next: readonly MessageLike[],
  ): number {
    return countAppendedItems(prev, next, timelineKey);
  }

  function countPrependedMessages(
    prev: readonly MessageLike[],
    next: readonly MessageLike[],
  ): number {
    return countPrependedItems(prev, next, timelineKey);
  }

  /**
   * Rows appended to a window that was detached are a newer page read in, not messages that arrived: the core appends
   * nothing to a detached window, and a message sent from one comes back as a new latest window.
   */
  function isNewerPage(prev: readonly MessageLike[], next: readonly MessageLike[], hadNewer: boolean): boolean {
    return hadNewer && countPrependedMessages(prev, next) === 0 && countAppendedMessages(prev, next) > 0;
  }

  function messageTailSignature(message: MessageLike | undefined): string {
    if (!message) return "";
    return [
      timelineKey(message),
      message.senderId,
      message.conversationSeq || "",
      message.createdAt || message.clientCreatedAt || 0,
      message.localState?.sending ? "sending" : "settled",
      JSON.stringify(message.content ?? {}),
    ].join(":");
  }

  async function scrollToBottom(): Promise<void> {
    const generation = ++bottomScrollGeneration;
    // Going to the newest message leaves the located row: a page that lands later keeps the reader's own place.
    locatedRowId = null;
    const scrollLast = () => {
      if (generation !== bottomScrollGeneration) return;
      updateShortTimelineSpacer();
      forceScrollContainerToBottom();
    };

    await nextTick();
    await nextTick();
    updateShortTimelineSpacer();
    scrollLast();
    await new Promise<void>((resolve) => {
      requestAnimationFrame(() => {
        scrollLast();
        requestAnimationFrame(() => {
          scrollLast();
          resolve();
        });
      });
    });
    if (generation !== bottomScrollGeneration) return;
    scheduleTimer(scrollLast, 80);
    scheduleTimer(() => {
      if (generation !== bottomScrollGeneration) return;
      scrollLast();
      syncAtBottomState(getScrollContainer() ?? null);
    }, 200);
    scheduleTimer(scrollLast, 420);
    scheduleTimer(scrollLast, 760);
    scheduleShortTimelineMeasure();
    if (generation !== bottomScrollGeneration) return;
    enableTailFollow();
    isAtBottom.value = true;
    const root = getScrollContainer();
    if (root) measureBottom(root);
  }

  function escapeSelectorValue(value: string): string {
    if (typeof CSS !== "undefined" && CSS.escape) return CSS.escape(value);
    return value.replace(/["\\]/g, "\\$&");
  }

  /**
   * A tap on a quote. The list shows the message itself when it is drawing it — the same jump a host
   * would ask for — and only asks the host (`locate-message`) for one it does not have, which is the
   * case that needs history read. The three native kits split it the same way.
   */
  function onLocateMessage(messageId: string): void {
    const id = String(messageId ?? "").trim();
    if (!id) return;
    if (locatableRow(id)) void scrollToMessage(id);
    else emit("locate-message", id);
  }

  /**
   * Will tapping this message's quote do anything? Either the list is drawing the quoted message, or
   * the host listens for the ones it is not. A quote that can reach neither is text, not a control.
   */
  function quoteLocatable(message: MessageLike): boolean {
    const quoted = String((message.content as { quote?: { quotedMessageId?: unknown } } | undefined)?.quote?.quotedMessageId
      ?? (message.content as { quotedMessageId?: unknown } | undefined)?.quotedMessageId ?? "").trim();
    if (!quoted) return false;
    return locatableRow(quoted) || Boolean(instance?.vnode.props?.onLocateMessage);
  }

  /** Is `id` a row this list is drawing (by the row's own id or the core's id for it)? */
  function locatableRow(id: string): boolean {
    return Boolean(findMessage(displayMessages.value, id));
  }

  async function scrollToMessage(
    targetMessageId: string,
    smooth = true,
  ): Promise<boolean> {
    const askedId = String(targetMessageId ?? "").trim();
    if (!askedId) return false;
    // A locate intent may name the row's own id or the core's id for it (a quote carries the latter),
    // so the row is found by either and then addressed by the id it is drawn with.
    const message = findMessage(displayMessages.value, askedId);
    if (!message) return false;
    const targetId = resolveMessageId(message);
    // Locating a message is reading history: stop following the tail and cancel the re-scrolls a
    // just-opened conversation scheduled, or they pull the view back to the bottom within 760 ms.
    enterBrowseMode();
    // And it takes the reading position (`locateAfterReplace`): a restore anchored before it would pull the reader back
    // to rows they have left, so it is cancelled, and until the reader moves the located row is what the list keeps.
    cancelAnchorRestore();
    locatedRowId = targetId;
    tellBottom(bottomReport.located());
    await nextTick();
    const targetIndex = virtualItems.value.findIndex(
      (item) => item.kind === "message" && resolveMessageId(item.message) === targetId,
    );
    if (targetIndex < 0) {
      const fullIndex = timelineRows.value.findIndex(
        (item) => item.kind === "message" && resolveMessageId(item.message) === targetId,
      );
      const root = getScrollContainer();
      if (fullIndex < 0 || !root) return false;
      const offsets = virtualOffsets.value;
      root.scrollTop = Math.max(
        0,
        (offsets[fullIndex] ?? 0) - Math.floor(root.clientHeight / 2),
      );
      updateVirtualViewport(root);
      await nextTick();
    }
    await nextTick();
    const root = getScrollContainer();
    const el = root?.querySelector<HTMLElement>(
      `[data-message-id="${escapeSelectorValue(targetId)}"]`,
    );
    if (!el) return false;
    el.scrollIntoView({ block: "center", behavior: smooth ? "smooth" : "auto" });
    markLocated(el, message);
    return true;
  }

  async function handleMessagesGrowth(
    prev: readonly MessageLike[],
    next: readonly MessageLike[],
    newerPage = false,
  ): Promise<void> {
    const prepended = countPrependedMessages(prev, next);
    const appended = countAppendedMessages(prev, next);
    if (newerPage) {
      // A newer page read into a detached window keeps the reader on the rows they are reading, even when it ends in
      // one of their own messages; what arrives later is counted from its last row.
      enterBrowseMode();
      captureBrowseAnchor();
      await nextTick();
      syncAtBottomState(getScrollContainer() ?? null);
      return;
    }
    if (prepended > 0) {
      const hasPrependAnchor = Boolean(pendingPrependAnchor);
      await preservePrependAnchor();
      if (!hasPrependAnchor && (followTail.value || isAtBottom.value)) {
        await scrollToBottom();
        return;
      }
      if (appended > 0) {
        syncAtBottomState(getScrollContainer() ?? null);
      }
      return;
    }

    if (appended <= 0) return;

    await nextTick();
    const batch = next.slice(-appended);
    if (shouldFollowAppendedBatch(batch)) {
      await scrollToBottom();
      return;
    }
    enterBrowseMode();
    syncAtBottomState(getScrollContainer() ?? null);
  }

  watch(
    () => props.conversationId,
    async (conversationId, previousConversationId) => {
      if (conversationId === previousConversationId) return;
      bottomForConversation();
      cancelAnchorRestore();
      locatedRowId = null;
      loadOlderRequested = false;
      loadNewerRequested = false;
      jumpToLatestRequested = false;
      cancelPendingBottomScroll();
      enableTailFollow();
      hideHistoryStartHint();
      isAtBottom.value = true;
      await nextTick();
      await scrollToBottom();
    },
    { flush: "post" },
  );

  function timelineKeyOrEmpty(message: MessageLike | undefined): string { return message?.timelineKey ?? ""; }
  watch([() => props.loadingOlder, () => props.olderError], ([loading, error], [wasLoading, oldError]) => {
    if ((wasLoading && !loading) || error !== oldError) loadOlderRequested = false;
  });
  watch([() => props.loadingNewer, () => props.newerError], ([loading, error], [wasLoading, oldError]) => {
    if ((wasLoading && !loading) || error !== oldError) loadNewerRequested = false;
  });

  rowsDetached = Boolean(props.hasNewer);
  tailDetached = rowsDetached;
  watch(
    () => Boolean(props.hasNewer),
    (hasNewer) => {
      if (!hasNewer) return;
      rowsDetached = true;
      tailDetached = true;
    },
    { flush: "sync" },
  );
  watch(
    () => [displayMessages.value, Boolean(props.hasNewer), props.windowId] as const,
    async ([next, hasNewer, windowId], previousState) => {
      const [prev, , previousWindowId] = previousState ?? [[], false, undefined];
      const previous = prev ?? [];
      const anotherConversation = bottomForConversation();
      if (flareMessageListWindowReplaced(previous.map(timelineKey), next.map(timelineKey), {
        jumpRequested: jumpToLatestRequested, hasNewer, previousWindowId, windowId,
      })) {
        // A new window (spec/message-list-paging-vectors.json `windows`), and the latest one the reader asked for is
        // one: nothing of the reader's place in the old window applies. Decided before the swap is drawn, so the scroll
        // the swap causes already finds the requests held.
        // The reader is not at the bottom of a window they did not ask for (`atBottom`) until they move it. The scroll
        // the swap causes cannot reach the report first: the window is placed in the microtasks that follow the patch.
        if (!anotherConversation) {
          tellBottom(jumpToLatestRequested && !hasNewer ? bottomReport.jumpedToLatest() : bottomReport.replaced());
        }
        jumpToLatestRequested = false;
        cancelAnchorRestore();
        locatedRowId = null;
        requestsHeld = true;
        loadOlderRequested = false;
        loadNewerRequested = false;
        rowsDetached = hasNewer;
        enableTailFollow();
        // The bottom of a detached window is not the latest message: nothing arrives there to follow.
        if (hasNewer) followTail.value = false;
        await nextTick();
        // It opens at its newest row; a locate that follows takes the reader on from there.
        await scrollToBottom();
        return;
      }
      if (next === previous) return;
      const newerPage = isNewerPage(previous, next, rowsDetached);
      rowsDetached = hasNewer;
      if (countPrependedMessages(previous, next) > 0 && !pendingPrependAnchor) capturePrependAnchor();
      if (timelineKeyOrEmpty(previous[0]) !== timelineKeyOrEmpty(next[0])) loadOlderRequested = false;
      if (timelineKeyOrEmpty(previous[previous.length - 1]) !== timelineKeyOrEmpty(next[next.length - 1])) loadNewerRequested = false;
      await nextTick();
      updateShortTimelineSpacer();
      if (previous.length === 0 && next.length > 0) {
        await scrollToBottom();
        return;
      }
      await handleMessagesGrowth(previous, next, newerPage);
    },
    { deep: false },
  );

  watch(
    () => displayMessages.value.length,
    async (length, prevLength) => {
      if (length === 0) {
        clearBrowseAnchor();
        shortTimelineTopSpacerPx.value = 0;
        // An empty list is at its bottom.
        bottomForConversation();
        tellBottom(bottomReport.emptied());
        return;
      }
      if (length > 0 && (prevLength ?? 0) === 0) {
        await scrollToBottom();
      }
    },
  );

  tailSeenMessages = displayMessages.value;
  watch(
    () => {
      const list = displayMessages.value;
      return messageTailSignature(list[list.length - 1]);
    },
    async (nextKey, prevKey) => {
      const seen = tailSeenMessages;
      const hadNewer = tailDetached;
      tailSeenMessages = displayMessages.value;
      tailDetached = Boolean(props.hasNewer);
      if (!nextKey || nextKey === prevKey) return;
      // Nothing arrives at the end of a detached window, and a newer page read into one keeps the reader in place.
      if (props.hasNewer || isNewerPage(seen, displayMessages.value, hadNewer)) return;
      const list = displayMessages.value;
      const last = list[list.length - 1];
      if (followTail.value || isAtBottom.value || last?.senderId === props.currentUserId) {
        await scrollToBottom();
      }
    },
  );

  watch(
    [() => props.hasOlder, () => props.loadingOlder],
    () => {
      if (props.hasOlder) {
        hideHistoryStartHint();
        return;
      }
      const root = getScrollContainer();
      if (
        root &&
        root.scrollTop <= 72 &&
        !props.loadingOlder &&
        displayMessages.value.length > 0
      ) {
        revealHistoryStartHint(root);
      }
    },
  );

  onMounted(() => {
    updateVirtualViewport();
    if (displayMessages.value.length > 0) {
      void scrollToBottom();
    } else {
      // An empty list is at its bottom: the first layout answers that.
      tellBottom(bottomReport.emptied());
    }
    const root = getScrollContainer();
    if (root && typeof ResizeObserver !== "undefined") {
      listResizeObserver = new ResizeObserver(() => {
        updateVirtualViewport(root);
        updateShortTimelineSpacer();
        // A located row stays where the locate put it: a band or a banner that changes the list's height is not the
        // reader asking for the bottom.
        if (preservingPrependAnchor || locatedRowId) return;
        if (followTail.value || isAtBottom.value || isResizeNearBottom(root)) {
          void scrollToBottom();
        }
      });
      listResizeObserver.observe(root);
      // A footer (typing row) that appears or grows keeps a reader at the latest message.
      footerResizeObserver = new ResizeObserver(() => {
        if (!preservingPrependAnchor && !locatedRowId && (followTail.value || isAtBottom.value)) void scrollToBottom();
      });
      if (footerRef.value) footerResizeObserver.observe(footerRef.value);
    }
  });
  watch(footerRef, (next, previous) => {
    if (previous) footerResizeObserver?.unobserve(previous);
    if (next) footerResizeObserver?.observe(next);
  });

  onBeforeUnmount(() => {
    cancelAnchorRestore();
    cancelPendingBottomScroll();
    listResizeObserver?.disconnect();
    listResizeObserver = null;
    footerResizeObserver?.disconnect();
    footerResizeObserver = null;
    pendingTimers.forEach((timer) => window.clearTimeout(timer));
    pendingTimers.clear();
    window.clearTimeout(historyStartHintTimer);
    clearLocated();
  });
  return {
    scrollContainerRef,
    footerRef,
    isAtBottom,
    followTail,
    historyStartHintVisible,
    historyStartHintTimer,
    historyStartHintShown,
    anchorTailId,
    loadOlderRequested,
    loadNewerRequested,
    jumpToLatestRequested,
    rowsDetached,
    tailDetached,
    tailSeenMessages,
    listResizeObserver,
    footerResizeObserver,
    anchorGeneration,
    pendingPrependAnchor,
    preservingPrependAnchor,
    bottomScrollGeneration,
    requestsHeld,
    locatedRowId,
    bottomReport,
    bottomConversationId,
    READER_SCROLL_KEYS,
    onTimelineKeydown,
    freshIds,
    getScrollContainer,
    updateVirtualViewport,
    updateShortTimelineSpacer,
    scheduleShortTimelineMeasure,
    forceScrollContainerToBottom,
    isNearBottom,
    isResizeNearBottom,
    clearBrowseAnchor,
    cancelPendingBottomScroll,
    enableTailFollow,
    captureBrowseAnchor,
    enterBrowseMode,
    pendingBelowCount,
    latestEntry,
    onLatestEntry,
    requestJumpToLatest,
    showHistoryStartHint,
    syncAtBottomState,
    tellBottom,
    measureBottom,
    fillAskedFor,
    fillViewport,
    bottomForConversation,
    hideHistoryStartHint,
    revealHistoryStartHint,
    onScroll,
    requestOlder,
    requestNewer,
    cancelAnchorRestore,
    onReaderMoves,
    shouldAutoScrollForBatch,
    shouldFollowAppendedBatch,
    capturePrependAnchor,
    restorePrependAnchorPosition,
    preservePrependAnchor,
    countAppendedMessages,
    countPrependedMessages,
    isNewerPage,
    messageTailSignature,
    scrollToBottom,
    escapeSelectorValue,
    onLocateMessage,
    quoteLocatable,
    locatableRow,
    scrollToMessage,
    handleMessagesGrowth,
    timelineKeyOrEmpty,
  };
}
