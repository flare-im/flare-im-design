// MessageList's intents: the host capability projection, the menu it offers, file drop and the two ends.
import { computed, getCurrentInstance, provide, watch } from "vue";
import { mergeMessageMenuConfig, unhandledMessageMenuActions } from "../../shared/config/messageMenu";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFileDrop } from "../../composables/composer/useFileDrop";
import type { FlareMessageIntent, FlareMessageIntentAction } from "../../shared/contracts/message-intent";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import type { FlareLocationValue } from "../../shared/contracts/location";
import { flareMessageListEdge } from "./messageListPaging";
import type { FlareMessageListEnd } from "./messageListPaging";
import { messageCardActions } from "./message-card-actions";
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

  function canIntent(action: FlareMessageIntentAction): boolean {
    return props.availableIntents?.includes(action) === true;
  }

  function sendIntent(intent: FlareMessageIntent): void {
    if (canIntent(intent.action)) emit("intent", intent);
  }

  provide(messageCardActions, {
    available: action => !props.multiSelectMode && canIntent(action) && Boolean(instance?.vnode.props?.onIntent),
    invoke: (action, messageId) => {
      if (!props.multiSelectMode) sendIntent({ action, messageId });
    },
  });

  function onContentLink(event: MouseEvent): void {
    if (!canIntent("openLink") || props.multiSelectMode || !(event.target instanceof Element)) return;
    const anchor = event.target.closest<HTMLAnchorElement>("a[href]");
    if (!anchor || anchor.hasAttribute("download")) return;
    const url = anchor.getAttribute("href");
    const messageId = anchor.closest<HTMLElement>(".message-row[data-message-id]")?.dataset.messageId;
    if (!url || !messageId) return;
    event.preventDefault();
    event.stopPropagation();
    sendIntent({ action: "openLink", messageId, url });
  }

  const effectiveMenuConfig = computed(() => mergeMessageMenuConfig(props.menuConfig, {
    actions: unhandledMessageMenuActions(action => canIntent(action) || (action === "reply" && canIntent("swipeReply"))),
  }));
  function onReplyIntent(messageId: string): void {
    sendIntent({ action: canIntent("reply") ? "reply" : "swipeReply", messageId });
  }
  const effectiveActions = computed(() => canIntent("extension") ? props.actions ?? [] : []);
  function bodyIntentListeners(message: MessageLike) {
    const handlesIntent = Boolean(instance?.vnode.props?.onIntent);
    return {
      ...(handlesIntent && canIntent("vote") ? { vote: (messageId: string, optionIndex: number) => sendIntent({ action: "vote", messageId, optionIndex }) } : {}),
      ...(handlesIntent && canIntent("taskToggle") ? { taskToggle: (messageId: string, done: boolean) => sendIntent({ action: "taskToggle", messageId, done }) } : {}),
      ...(canIntent("cardOpen") ? { cardOpen: (messageId: string, userId: string) => sendIntent({ action: "cardOpen", messageId, userId }) } : {}),
      ...(canIntent("locationOpen") ? { locationOpen: (messageId: string, location: FlareLocationValue) => sendIntent({ action: "locationOpen", messageId, location }) } : {}),
      ...(canIntent("resend") ? { resend: (clientMsgId: string) => sendIntent({ action: "resend", messageId: resolveMessageId(message), clientMsgId }) } : {}),
      ...(canIntent("readReceiptOpen") ? { readReceiptOpen: (messageId: string) => sendIntent({ action: "readReceiptOpen", messageId }) } : {}),
      ...(handlesIntent && canIntent("resumeUpload") ? { resumeUpload: (messageId: string) => sendIntent({ action: "resumeUpload", messageId }) } : {}),
      ...(handlesIntent && canIntent("cancelUpload") ? { cancelUpload: (messageId: string) => sendIntent({ action: "cancelUpload", messageId }) } : {}),
      ...(canIntent("openFile") ? { openFile: (messageId: string) => sendIntent({ action: "openFile", messageId }) } : {}),
    };
  }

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
    fileDrop,
    fileDragging,
    onContentLink,
    effectiveMenuConfig,
    onReplyIntent,
    effectiveActions,
    bodyIntentListeners,
    canIntent,
    sendIntent,
    listens,
    olderEnd,
    newerEnd,
    olderEdge,
    newerEdge,
    newerBandShown,
  };
}
