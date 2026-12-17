// MessageList's rows: stable row keys, the keyboard target, date pills and unread divider, and the rows it mounts.
import { computed, ref } from "vue";
import { flareLayout } from "../../design-system/theme/layout-tokens";
import { provideTimelineImageGallery } from "./timelineImageGallery";
import { messageTakesFocus, provideTimelineFocus } from "./timelineFocus";
import { provideFlareRenderConversation, useFlareMessageRenderers } from "../../shared/message-renderers";
import type { MessageLike } from "./MessageBubble.vue";
import { resolveMessageId } from "../../shared/contracts/messageRow";
import { normalizeMessageRowsForVirtualList, localRow } from "../../utils/messageRows";
import { timelineDateLabel } from "../../shared/timeline-label";
import { flareTimelineRows } from "../../shared/contracts/message-grouping";
import type { FlareMessageRowPresentation } from "../../shared/contracts/message-grouping";
import type { FlareMessageSurface } from "../../shared/contracts/message-surface";
import { messageSurfaceOf } from "../../utils/messageSurface";
import type { MessageListProps } from "./useMessageList";
import type { useMessageListIntents } from "./useMessageListIntents";
import { useMessageListMounted } from "./useMessageListMounted";

const MESSAGE_LIST_TOP_PADDING = flareLayout.messageTimelinePaddingTop;
const MESSAGE_LIST_BOTTOM_SAFE_PADDING = flareLayout.messageTimelinePaddingBottom;

export function useMessageListRows(props: MessageListProps, prior: ReturnType<typeof useMessageListIntents>) {
  const {
    t,
    locale,
  } = prior;
  const shortTimelineTopSpacerPx = ref(0);
  type TimelineRow =
    | { kind: "time"; key: string; label: string }
    | { kind: "unread"; key: string }
    | {
        kind: "message";
        key: string;
        message: MessageLike;
        surface: FlareMessageSurface;
        presentation: FlareMessageRowPresentation;
      };

  let rowKeys = new Map<string, string>();
  let localKeys = new Map<string, string>();
  const sendKey = (message: MessageLike) => JSON.stringify([message.conversationId ?? props.conversationId, message.senderId, message.clientMsgId]);
  const canonicalRowKey = (message: MessageLike) => message.timelineKey || resolveMessageId(message);

  function timelineKey(message: MessageLike): string {
    return rowKeys.get(canonicalRowKey(message)) ?? canonicalRowKey(message);
  }

  const displayMessages = computed(() => {
    const messages = normalizeMessageRowsForVirtualList(props.messages);
    const nextKeys = new Map<string, string>();
    const nextLocal = new Map<string, string>();
    for (const message of messages) {
      const canonical = canonicalRowKey(message);
      const local = sendKey(message);
      // Preserve the live bubble/menu across ACK; retain keys only for rows still drawn.
      const key = rowKeys.get(canonical) ?? localKeys.get(local) ?? canonical;
      localKeys.delete(local);
      nextKeys.set(canonical, key);
      if (localRow(message)) nextLocal.set(local, key);
    }
    rowKeys = nextKeys;
    localKeys = nextLocal;
    return messages;
  });

  const mounted = useMessageListMounted(displayMessages, timelineKey);

  // One message takes Tab: the one focus was last in while it is still mounted, else the newest mounted one.
  const focusedMessageId = ref("");
  const keyboardTargetId = computed(() => {
    if (props.multiSelectMode) return "";
    const rows = displayMessages.value;
    const { start, end } = mounted.mountedRange.value;
    const wanted = focusedMessageId.value;
    let newest = "";
    for (let index = end - 1; index >= start; index -= 1) {
      if (!messageTakesFocus(rows[index])) continue;
      const id = resolveMessageId(rows[index]);
      if (!wanted || id === wanted) return id;
      newest ||= id;
    }
    return newest;
  });
  // A picture tapped in the timeline opens the conversation's gallery (spec/image-gallery-vectors.json).
  const imageGallery = provideTimelineImageGallery(() => props.messages);
  // Custom content renderers learn which conversation they draw in without each row carrying it.
  provideFlareRenderConversation(() => props.conversationId);

  provideTimelineFocus({
    target: keyboardTargetId,
    activate: (id) => {
      focusedMessageId.value = id;
    },
  });
  const messageRenderers = useFlareMessageRenderers();
  // The rows (spec/message-grouping-vectors.json): a date label at each local day, the unread divider, and every
  // message with its surface (C1) and presentation. The surface is decided here once so the row and the bubble agree.
  const timelineRows = computed<TimelineRow[]>(() => {
    const messages = displayMessages.value;
    const surfaces = messages.map((message) => messageSurfaceOf(message, messageRenderers));
    const layout = flareTimelineRows(
      messages.map((message, index) => ({
        id: resolveMessageId(message),
        senderId: message.senderId,
        atMs: Number(message.createdAt || message.clientCreatedAt || 0),
        surface: surfaces[index],
      })),
      {
        currentUserId: props.currentUserId,
        conversationKind: props.conversationKind,
        unreadFromId: props.unreadFromId,
        options: {
          alignment: props.alignment,
          showIncomingAvatar: props.showIncomingAvatar,
          showSelfAvatar: props.showSelfAvatar,
          showGroupSenderName: props.showGroupSenderName,
        },
      },
    );
    const rows: TimelineRow[] = [];
    let next = 0;
    for (const row of layout) {
      if (row.kind === "date") {
        const message = messages[next];
        rows.push({ kind: "time", key: `time-${timelineKey(message)}`, label: timeLabel(row.atMs) });
      } else if (row.kind === "unread") {
        rows.push({ kind: "unread", key: `unread-${timelineKey(messages[next])}` });
      } else {
        const message = messages[row.index];
        next = row.index + 1;
        rows.push({
          kind: "message",
          key: timelineKey(message),
          message,
          surface: surfaces[row.index],
          presentation: row.presentation,
        });
      }
    }
    return rows;
  });

  // Where each message is among the timeline rows, and the rows of the mounted messages with the date pill and unread
  // divider above the first of them.
  const messageRowIndex = computed(() => timelineRows.value.flatMap((row, index) => (row.kind === "message" ? [index] : [])));
  const mountedRows = computed<TimelineRow[]>(() => {
    const rows = timelineRows.value;
    const { start, end } = mounted.mountedRange.value;
    if (start >= end) return [];
    let from = messageRowIndex.value[start];
    while (from > 0 && rows[from - 1].kind !== "message") from -= 1;
    return rows.slice(from, messageRowIndex.value[end - 1] + 1);
  });

  const messageListBottomPadding = computed(() =>
    Math.max(
      MESSAGE_LIST_BOTTOM_SAFE_PADDING,
      Math.ceil(props.bottomInset ?? MESSAGE_LIST_BOTTOM_SAFE_PADDING),
    ),
  );

  const messageListTopPadding = computed(
    () => MESSAGE_LIST_TOP_PADDING + shortTimelineTopSpacerPx.value,
  );

  function timeLabel(timestamp: number): string {
    return timelineDateLabel(timestamp, locale.value, { today: t("common.today"), yesterday: t("common.yesterday") });
  }
  return {
    shortTimelineTopSpacerPx,
    rowKeys,
    localKeys,
    sendKey,
    canonicalRowKey,
    timelineKey,
    displayMessages,
    focusedMessageId,
    keyboardTargetId,
    imageGallery,
    messageRenderers,
    timelineRows,
    ...mounted,
    mountedRows,
    messageListBottomPadding,
    messageListTopPadding,
    timeLabel,
  };
}
