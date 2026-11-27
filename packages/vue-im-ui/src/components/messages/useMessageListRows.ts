// MessageList's rows: stable row keys, the keyboard target, date pills and unread divider, and the virtual window.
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
import type { FlareMessageGroupPosition, FlareMessageRowPresentation } from "../../shared/contracts/message-grouping";
import type { FlareMessageSurface } from "../../shared/contracts/message-surface";
import { messageSurfaceOf } from "../../utils/messageSurface";
import type { MessageListProps } from "./useMessageList";
import type { useMessageListIntents } from "./useMessageListIntents";

const MESSAGE_LIST_TOP_PADDING = flareLayout.messageTimelinePaddingTop;
const MESSAGE_LIST_BOTTOM_SAFE_PADDING = flareLayout.messageTimelinePaddingBottom;
// The current virtual window uses fixed row-height estimates, while chat rows
// can contain rich text, media, and quoted content. Keep loaded timelines on
// native layout so paging changes the scrollbar from real DOM height.
const VIRTUALIZATION_THRESHOLD = 25_000;
const VIRTUAL_OVERSCAN_PX = 1400;
const ESTIMATED_MESSAGE_ROW_PX = 76;
const ESTIMATED_TIME_ROW_PX = 34;
const ESTIMATED_UNREAD_ROW_PX = 34;

export function useMessageListRows(props: MessageListProps, prior: ReturnType<typeof useMessageListIntents>) {
  const {
    t,
    locale,
  } = prior;
  const shortTimelineTopSpacerPx = ref(0);
  const virtualScrollTopPx = ref(0);
  const virtualViewportHeightPx = ref(0);
  type TimelineRow =
    | { kind: "time"; key: string; label: string }
    | { kind: "unread"; key: string; count: number }
    | {
        kind: "message";
        key: string;
        message: MessageLike;
        surface: FlareMessageSurface;
        groupPosition: FlareMessageGroupPosition;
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

  // One message takes Tab: the one focus was last in while it is still listed, else the newest.
  const focusedMessageId = ref("");
  const keyboardTargetId = computed(() => {
    if (props.multiSelectMode) return "";
    const rows = displayMessages.value;
    const wanted = focusedMessageId.value;
    let newest = "";
    for (let index = rows.length - 1; index >= 0; index -= 1) {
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
  // The rows (spec/message-grouping-vectors.json): date pills at each local day, the unread divider, and every message
  // with its surface (C1), run position and presentation. The surface is decided here once so grouping and the bubble
  // agree on it.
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
        rows.push({ kind: "unread", key: `unread-${timelineKey(messages[next])}`, count: row.count });
      } else {
        const message = messages[row.index];
        next = row.index + 1;
        rows.push({
          kind: "message",
          key: timelineKey(message),
          message,
          surface: surfaces[row.index],
          groupPosition: row.position,
          presentation: row.presentation,
        });
      }
    }
    return rows;
  });

  function estimatedRowHeight(row: TimelineRow): number {
    if (row.kind === "time") return ESTIMATED_TIME_ROW_PX;
    return row.kind === "unread" ? ESTIMATED_UNREAD_ROW_PX : ESTIMATED_MESSAGE_ROW_PX;
  }

  const virtualOffsets = computed(() => {
    const rows = timelineRows.value;
    const offsets = new Array<number>(rows.length + 1);
    let cursor = 0;
    offsets[0] = 0;
    for (let index = 0; index < rows.length; index += 1) {
      cursor += estimatedRowHeight(rows[index]);
      offsets[index + 1] = cursor;
    }
    return offsets;
  });

  const estimatedTimelineHeight = computed(() => {
    const offsets = virtualOffsets.value;
    return offsets[offsets.length - 1] ?? 0;
  });

  const virtualEnabled = computed(
    () => timelineRows.value.length > VIRTUALIZATION_THRESHOLD,
  );

  function lowerBoundOffset(offsets: readonly number[], value: number): number {
    let low = 0;
    let high = Math.max(0, offsets.length - 1);
    while (low < high) {
      const mid = Math.floor((low + high) / 2);
      if ((offsets[mid] ?? 0) < value) low = mid + 1;
      else high = mid;
    }
    return low;
  }

  const virtualWindow = computed(() => {
    const rows = timelineRows.value;
    if (!virtualEnabled.value || rows.length === 0) {
      return {
        start: 0,
        end: rows.length,
        top: 0,
        bottom: 0,
      };
    }

    const offsets = virtualOffsets.value;
    const viewport = Math.max(virtualViewportHeightPx.value, 1);
    const windowTop = Math.max(0, virtualScrollTopPx.value - VIRTUAL_OVERSCAN_PX);
    const windowBottom = virtualScrollTopPx.value + viewport + VIRTUAL_OVERSCAN_PX;
    const start = Math.max(0, lowerBoundOffset(offsets, windowTop) - 1);
    const end = Math.min(
      rows.length,
      lowerBoundOffset(offsets, windowBottom) + 1,
    );
    const top = offsets[start] ?? 0;
    const bottom = Math.max(0, estimatedTimelineHeight.value - (offsets[end] ?? 0));
    return { start, end, top, bottom };
  });

  const virtualItems = computed<TimelineRow[]>(() => {
    const rows = timelineRows.value;
    const window = virtualWindow.value;
    return rows.slice(window.start, window.end);
  });

  const virtualTopSpacerPx = computed(() =>
    virtualEnabled.value ? virtualWindow.value.top : 0,
  );

  const virtualBottomSpacerPx = computed(() =>
    virtualEnabled.value ? virtualWindow.value.bottom : 0,
  );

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
    virtualScrollTopPx,
    virtualViewportHeightPx,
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
    estimatedRowHeight,
    virtualOffsets,
    estimatedTimelineHeight,
    virtualEnabled,
    lowerBoundOffset,
    virtualWindow,
    virtualItems,
    virtualTopSpacerPx,
    virtualBottomSpacerPx,
    messageListBottomPadding,
    messageListTopPadding,
    timeLabel,
  };
}
