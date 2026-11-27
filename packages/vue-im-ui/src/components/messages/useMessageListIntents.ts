// MessageList's intents: which ones the host takes (listeners), the menu it offers, file drop and the two ends.
import { computed, getCurrentInstance, watch } from "vue";
import { mergeMessageMenuConfig, unhandledMessageMenuActions } from "../../shared/config/messageMenu";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFileDrop } from "../../composables/composer/useFileDrop";
import type { FlareLocationValue } from "../../shared/contracts/location";
import { flareMessageListEdge } from "./messageListPaging";
import type { FlareMessageListEnd } from "./messageListPaging";
import type { MessageListEmit, MessageListProps } from "./useMessageList";

export function useMessageListIntents(props: MessageListProps, emit: MessageListEmit) {
  const { t, locale } = useFlareI18n();
  const instance = getCurrentInstance();
  const fileDrop = useFileDrop({
    enabled: () => props.fileDropEnabled === true,
    accepts: () => !props.fileDropBlocked && !props.multiSelectMode,
    onFiles: (files) => emit("files-drop", files),
  });
  const fileDragging = fileDrop.active;
  watch([() => props.conversationId, () => props.fileDropEnabled, () => props.fileDropBlocked, () => props.multiSelectMode], fileDrop.reset);

  function onContentLink(event: MouseEvent): void {
    if (!instance?.vnode.props?.onOpenLink || props.multiSelectMode || !(event.target instanceof Element)) return;
    const anchor = event.target.closest<HTMLAnchorElement>("a[href]");
    if (!anchor || anchor.hasAttribute("download")) return;
    const raw = anchor.getAttribute("href");
    if (!raw) return;
    event.preventDefault();
    event.stopPropagation();
    emit("openLink", raw);
  }

  // Host policy first, then the handled-intent mask: an entry with no listener is never offered. A host that takes only
  // the swipe has Reply in the menu as well (Flutter's onReply defaults to onSwipeReply): one intent, two gestures.
  const effectiveMenuConfig = computed(() => {
    const listeners = instance?.vnode.props;
    const handled = listeners?.onSwipeReply && !listeners?.onReply ? { ...listeners, onReply: listeners.onSwipeReply } : listeners;
    return mergeMessageMenuConfig(props.menuConfig, { actions: unhandledMessageMenuActions(handled) });
  });
  /** Reply from the menu, the hover toolbar or a key: `reply`, else the swipe's intent when only that is taken. */
  function onReplyIntent(messageId: string): void {
    const listeners = instance?.vnode.props;
    if (!listeners?.onReply && listeners?.onSwipeReply) emit("swipeReply", messageId);
    else emit("reply", messageId);
  }
  const effectiveActions = computed(() => (instance?.vnode.props?.onAction ? props.actions ?? [] : []));
  // A poll or a task is a control only while the host takes its intent.
  const bodyIntentListeners = computed(() => ({
    ...(instance?.vnode.props?.onVote
      ? { vote: (id: string, optionIndex: number) => emit("vote", id, optionIndex) }
      : {}),
    ...(instance?.vnode.props?.onTaskToggle
      ? { taskToggle: (id: string, done: boolean) => emit("taskToggle", id, done) }
      : {}),
    ...(instance?.vnode.props?.onCardOpen
      ? { cardOpen: (id: string, userId: string) => emit("cardOpen", id, userId) }
      : {}),
    ...(instance?.vnode.props?.onLocationOpen
      ? { locationOpen: (id: string, location: FlareLocationValue) => emit("locationOpen", id, location) }
      : {}),
    // Retry and the read summary are keys only while the host takes them.
    ...(instance?.vnode.props?.onResend ? { resend: (clientMsgId: string) => emit("resend", clientMsgId) } : {}),
    ...(instance?.vnode.props?.onReadReceiptOpen
      ? { readReceiptOpen: (id: string) => emit("readReceiptOpen", id) }
      : {}),
    // A file card's body is a key only while the host opens files.
    ...(instance?.vnode.props?.onOpenFile ? { openFile: (id: string) => emit("openFile", id) } : {}),
  }));

  /** Whether the host takes an intent: an end or a key with no listener is never offered and never asks. */
  function listens(handler: "onLoadOlder" | "onLoadNewer" | "onJumpToLatest"): boolean {
    return Boolean(instance?.vnode.props?.[handler]);
  }
  // The two ends of the window (spec/message-list-paging-vectors.json): the same rule above and below the timeline.
  const olderEnd = computed<FlareMessageListEnd>(() => ({
    has: props.hasOlder, loading: Boolean(props.loadingOlder), error: props.olderError, handled: listens("onLoadOlder"),
  }));
  const newerEnd = computed<FlareMessageListEnd>(() => ({
    has: Boolean(props.hasNewer), loading: Boolean(props.loadingNewer), error: props.newerError, handled: listens("onLoadNewer"),
  }));
  const olderEdge = computed(() => flareMessageListEdge(olderEnd.value));
  const newerEdge = computed(() => flareMessageListEdge(newerEnd.value));
  const newerBandShown = computed(() => newerEdge.value.spinner || newerEdge.value.error || newerEdge.value.button);
  return {
    t,
    locale,
    instance,
    fileDrop,
    fileDragging,
    onContentLink,
    effectiveMenuConfig,
    onReplyIntent,
    effectiveActions,
    bodyIntentListeners,
    listens,
    olderEnd,
    newerEnd,
    olderEdge,
    newerEdge,
    newerBandShown,
  };
}
