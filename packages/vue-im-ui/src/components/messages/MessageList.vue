<script setup lang="ts">
import { watch } from "vue";
import type { FlareMessageAlignment } from "../../shared/contracts/message-grouping";
import type { FlareConversationKind } from "../../shared/contracts/conversation";
import MessageBubble from "./MessageBubble.vue";
import FlareDatePill from "./FlareDatePill.vue";
import FlareScrollToLatest from "./FlareScrollToLatest.vue";
import FlareUnreadDivider from "./FlareUnreadDivider.vue";
import TimelineGalleryPreview from "./TimelineGalleryPreview.vue";
import FlareIcon from "../general/FlareIcon.vue";
import type { MessageLike, MessageMediaDownloadUiState } from "./MessageBubble.vue";
import type { MessageMenuConfig } from "../../shared/config/messageMenu";
import { resolveMessageId } from "../../shared/contracts/messageRow";
import type { MessageMenuExtension } from "../../utils/buildMessageMenuOptions";
import type { FlareMessageIntent, FlareMessageIntentAction } from "../../shared/contracts/message-intent";
import { useMessageList } from "./useMessageList";
import { useOverlayMotion } from "../general/overlay-motion";

export interface MessageListProps {
  /** Keep the timeline rows in a shared readable column on wide panes. */
  readable?: boolean;
  /** Whether all messages share the leading edge. */
  alignment?: FlareMessageAlignment;
  conversationId?: string;
  conversationKind?: FlareConversationKind;
  messages: readonly MessageLike[];
  /** The host confirmed this single local send in the current projection. */
  entry?: { rowId: string; occurrence: object } | null;
  currentUserId: string;
  multiSelectMode?: boolean;
  selectedIds?: readonly string[];
  fileDropEnabled?: boolean;
  fileDropBlocked?: boolean;
  loadingOlder?: boolean;
  olderError?: string;
  loadOlderText?: string;
  hasOlder: boolean;
  /**
   * The window is detached from the latest messages (it was opened around a message): there is newer history
   * past its last row. The list then draws its newer end below the timeline, asks for newer pages as the reader
   * nears the bottom (`load-newer`) and offers the way back to the latest (`jump-to-latest`).
   */
  hasNewer?: boolean;
  /** An ordinary latest open follows a local cache gap until sync attaches or the reader navigates. */
  followInitialSync?: boolean;
  loadingNewer?: boolean;
  newerError?: string;
  /**
   * The host's name for the window it hands the list (the core timeline view's `viewId`). When it changes from one
   * name to another the window was replaced as a whole, even where the two share rows: the list opens it at its
   * newest row, keeps nothing of the reader's place in the old one, and asks for no page by itself until the reader
   * moves it (`spec/message-list-paging-vectors.json` `windows`). Without it a window is replaced when no row is left
   * in common.
   */
  windowId?: string;
  bottomInset?: number;
  menuConfig?: MessageMenuConfig;
  /**
   * Host actions (report, translate, ...) listed in every message menu, filtered per message by
   * `available`; selecting one emits an extension intent with the action id and the message id.
   */
  actions?: readonly MessageMenuExtension[];
  mediaDownloadStates?: Record<string, MessageMediaDownloadUiState>;
  showIncomingAvatar?: boolean;
  interactiveSenderAvatar?: boolean;
  /** Host capability projection for this timeline. Built-in row rules still apply. */
  availableIntents?: readonly FlareMessageIntentAction[];
  showSelfAvatar?: boolean;
  showGroupSenderName?: boolean;
  /**
   * Id (`resolveMessageId`) of the first unread message. The list draws the unread
   * divider above it; keep it fixed while the conversation stays open.
   */
  unreadFromId?: string;
}

const props = withDefaults(defineProps<MessageListProps>(), {
  alignment: "split",
  showIncomingAvatar: true,
  showSelfAvatar: true,
  showGroupSenderName: true,
});

const emit = defineEmits<{
  (event: "intent", intent: FlareMessageIntent): void;
  (event: "files-drop", files: File[]): void;
  /**
   * Whether the reader is at the bottom of the window (`spec/message-list-paging-vectors.json` `atBottom`): the end of
   * the timeline at most 80 CSS px below the viewport. Emitted when the answer changes and once after the list's first
   * layout (and another conversation's). A window replaced without the reader asking for it and a locate answer false
   * until the reader moves the list, goes to the newest row (the new-messages key, a message of their own) or gets
   * the latest window they asked for. It is the bottom of the window shown, attached to the latest or not.
   */
  (event: "atBottomChange", atBottom: boolean): void;
  (event: "load-older"): void;
  /** The reader neared the bottom of a detached window, or tapped its load button: read the next newer page. */
  (event: "load-newer"): void;
  /** The back-to-latest key of a detached window: replace the window with the latest messages. */
  (event: "jump-to-latest"): void;
  /**
   * The conversation's gallery shows picture `index` of message `messageId`: raised when it opens and on every move to
   * another picture. The host asks the core to fetch that picture and its neighbours (`view.timeline.prefetch_gallery`);
   * the kit fetches nothing ahead itself.
   */
  (event: "galleryShow", messageId: string, index: number): void;
}>();

const ctx = useMessageList(props, emit);
const latestMotion = useOverlayMotion(() => "fade");
const {
  t,
  fileDrop,
  fileDragging,
  onContentLink,
  effectiveMenuConfig,
  onReplyIntent,
  effectiveActions,
  bodyIntentListeners,
  sendIntent,
  canIntent,
  olderEdge,
  newerEdge,
  newerBandShown,
  displayMessages,
  imageGallery,
  mountedRows,
  messageListBottomPadding,
  messageListTopPadding,
  locateAnnouncement,
  arrivalAnnouncement,
  scrollContainerRef,
  footerRef,
  timelineImageMetrics,
  onTimelineKeydown,
  batch,
  latestEntry,
  onLatestEntry,
  showHistoryStartHint,
  onScroll,
  requestOlder,
  requestNewer,
  onReaderMoves,
  onLocateMessage,
  quoteLocatable,
  swipeReplyEnabled,
  swipeAffordance,
  dismissPhoneKeyboard,
  onTimelineTouchStart,
  onTimelineTouchMove,
  onTimelineTouchEnd,
} = ctx;
watch(
  () => {
    const at = imageGallery.position.value;
    const item = at == null ? undefined : imageGallery.pictures.value[at];
    return item ? `${item.messageId}#${item.index}` : "";
  },
  (shown) => {
    if (!shown) return;
    const at = shown.lastIndexOf("#");
    emit("galleryShow", shown.slice(0, at), Number(shown.slice(at + 1)));
  },
);

defineExpose({
  scrollToBottom: ctx.scrollToBottom,
  scrollToMessage: ctx.scrollToMessage,
  readingPosition: ctx.readingPosition,
  isAtBottom: ctx.isAtBottom,
  followTail: ctx.followTail,
});
</script>

<template>
  <div class="message-list-root" :class="{ 'message-list-root--readable': readable }" :style="{ '--flare-timeline-image-max-height': `${timelineImageMetrics.maxHeight}px` }" role="log" aria-live="off" @click.capture="onContentLink"
    @dragenter="fileDrop.onDragEnter" @dragleave="fileDrop.onDragLeave"
    @dragover="fileDrop.onDragOver" @drop="fileDrop.onDrop">
    <div v-if="olderEdge.spinner" class="message-list-load-older" aria-live="polite">
      <span class="runtime-status-dot runtime-status-dot--busy" />
      {{ t("chat.loadingOlder") }}
    </div>
    <div v-else-if="olderEdge.error || olderEdge.button" class="message-list-pagination">
      <span v-if="olderEdge.error" role="status">{{ olderError }}</span>
      <button v-if="olderEdge.button" type="button" @click="requestOlder(true)">
        {{ olderEdge.error ? t("common.retry") : loadOlderText || t("chat.loadOlder") }}
      </button>
    </div>
    <div
      v-else-if="showHistoryStartHint"
      class="message-list-history-end"
      aria-live="polite"
    >
      {{ t("chat.noMoreMessages") }}
    </div>
    <span class="message-list__locate-announcement" role="status" aria-live="polite">{{ locateAnnouncement }}</span>
    <span class="message-list__locate-announcement" role="status" aria-live="polite" data-arrival-announcement>{{ arrivalAnnouncement }}</span>
    <div
      ref="scrollContainerRef"
      class="message-list message-list-virtual"
      :class="{ 'message-list--swipe-reply': swipeReplyEnabled(), 'message-list--batch': batch }"
      @scroll="onScroll"
      @keydown="onTimelineKeydown"
      @wheel.passive="onReaderMoves"
      @click.capture="dismissPhoneKeyboard"
      @touchstart.passive="onTimelineTouchStart"
      @touchmove.passive="onTimelineTouchMove"
      @touchend.passive="onTimelineTouchEnd"
      @touchcancel.passive="onTimelineTouchEnd"
      @pointerdown="onReaderMoves"
    >
      <div class="message-list-clip">
      <div
        class="message-list-content"
        :class="{ 'message-list-content--empty': !displayMessages.length && $slots.empty }"
        :style="{
          paddingTop: `${messageListTopPadding}px`,
          paddingBottom: `${messageListBottomPadding}px`,
        }"
      >
        <slot name="header" />
        <div v-if="!displayMessages.length && $slots.empty" class="message-list-empty">
          <slot name="empty" />
        </div>
        <template v-for="item in mountedRows" :key="item.key">
          <FlareDatePill v-if="item.kind === 'time'" :label="item.label" />
          <slot v-else-if="item.kind === 'unread'" name="unread-divider">
            <FlareUnreadDivider />
          </slot>
          <MessageBubble
            v-else
            :message="item.message"
            :current-user-id="currentUserId"
            :self="item.message.senderId === currentUserId"
            :multi-select-mode="multiSelectMode"
            :selected="selectedIds?.includes(resolveMessageId(item.message))"
            :menu-config="effectiveMenuConfig"
            :actions="effectiveActions"
            :media-download-state="mediaDownloadStates?.[resolveMessageId(item.message)] ?? 'idle'"
            :conversation-kind="conversationKind"
            :row-presentation="item.presentation"
            :surface="item.surface"
            :quote-locatable="quoteLocatable(item.message)"
            :interactive-sender-avatar="interactiveSenderAvatar && canIntent('senderOpen')"
            :open-ephemeral="canIntent('openEphemeral') ? message => sendIntent({ action: 'openEphemeral', messageId: resolveMessageId(message), message }) : undefined"
            @sender-open="userId => sendIntent({ action: 'senderOpen', messageId: resolveMessageId(item.message), userId })"
            @react="(messageId, emoji) => sendIntent({ action: 'react', messageId, emoji })"
            @edit="messageId => sendIntent({ action: 'edit', messageId })"
            @delete="messageId => sendIntent({ action: 'delete', messageId })"
            @pin="(messageId, pinned, scope) => sendIntent({ action: 'pin', messageId, pinned, scope })"
            @mark="messageId => sendIntent({ action: 'mark', messageId })"
            @preview="messageId => sendIntent({ action: 'preview', messageId })"
            @media-action="(messageId, mediaAction, pictureIndex) => sendIntent({ action: 'mediaAction', messageId, mediaAction, ...(pictureIndex === undefined ? {} : { pictureIndex }) })"
            @reply="onReplyIntent"
            @forward="messageId => sendIntent({ action: 'forward', messageId })"
            @recall="messageId => sendIntent({ action: 'recall', messageId })"
            @multi-select="messageId => sendIntent({ action: 'multiSelect', messageId })"
            @toggle-select="messageId => sendIntent({ action: 'toggleSelect', messageId })"
            @locate-message="target => onLocateMessage(target, resolveMessageId(item.message))"
            @action="(actionId, messageId) => sendIntent({ action: 'extension', messageId, actionId })"
            @copy="(messageId, copied) => sendIntent({ action: 'copy', messageId, copied })"
            v-on="bodyIntentListeners(item.message)"
          />
        </template>
        <div v-if="$slots.footer" ref="footerRef" class="message-list-footer">
          <slot name="footer" />
        </div>
      </div>
      </div>
    </div>
    <div v-if="newerEdge.spinner" class="message-list-load-newer" aria-live="polite">
      <span class="runtime-status-dot runtime-status-dot--busy" />
      {{ t("chat.loadingNewer") }}
    </div>
    <div v-else-if="newerEdge.error || newerEdge.button" class="message-list-pagination message-list-pagination--newer">
      <span v-if="newerEdge.error" role="status">{{ newerError }}</span>
      <button v-if="newerEdge.button" type="button" @click="requestNewer(true)">{{ t("chat.loadNewer") }}</button>
    </div>
    <Transition :css="false" @enter="latestMotion.enter" @leave="latestMotion.leave">
      <div
        v-if="latestEntry.shown"
        class="message-list-scroll-latest"
        :class="{ 'message-list-scroll-latest--above-newer': newerBandShown }"
      >
        <FlareScrollToLatest :count="latestEntry.count" @click="onLatestEntry" />
      </div>
    </Transition>
    <span
      v-if="swipeAffordance"
      class="message-list__swipe-reply"
      :class="{ 'message-list__swipe-reply--trailing': swipeAffordance.trailing }"
      aria-hidden="true"
      data-swipe-reply-affordance="true"
      :style="{ top: `${swipeAffordance.top}px`, height: `${swipeAffordance.height}px`, opacity: swipeAffordance.progress }"
    >
      <FlareIcon name="reply" :size="20" />
    </span>
    <div v-if="fileDragging" class="message-list__drop-hint" role="status">{{ t('composer.dropFiles') }}</div>
    <TimelineGalleryPreview :gallery="imageGallery" :menu-config="menuConfig" :current-user-id="currentUserId" />
  </div>
</template>

<style scoped>
.message-list__drop-hint {
  position: absolute;
  inset: var(--flare-size-spacing-sm);
  z-index: 4;
  display: grid;
  place-items: center;
  padding: var(--flare-size-spacing-md);
  border: 2px dashed var(--flare-color-border-selected);
  border-radius: var(--flare-size-radius-lg);
  color: var(--flare-color-text-primary);
  background: color-mix(in srgb, var(--flare-color-bg-selected) 95%, transparent);
  font-weight: 600;
  pointer-events: none;
}

/* Heard, never seen: the ring is the sighted half of the same fact. Clipped rather than hidden, because
   `display: none` and `visibility: hidden` take a live region out of the accessibility tree with it. */
.message-list__locate-announcement {
  position: absolute;
  width: 1px;
  height: 1px;
  margin: -1px;
  padding: 0;
  overflow: hidden;
  clip-path: inset(50%);
  white-space: nowrap;
  border: 0;
}

/* Swipe to reply: the browser keeps vertical panning (and zoom) and hands sideways drags to the list. */
.message-list--swipe-reply :deep(.message-row) { touch-action: pan-y pinch-zoom; }
.message-list :deep(.message-row--swiping) { transition: none; will-change: transform; }
@media (prefers-reduced-motion: no-preference) {
  .message-list :deep(.message-row--swipe-settling) { transition: transform var(--flare-component-motion-fast); }
}
/* The reply glyph behind the dragged row, at its resting edge; it is drawn in full exactly at the arming distance. */
.message-list__swipe-reply {
  position: absolute;
  inset-inline-start: var(--flare-size-spacing-md);
  display: flex;
  align-items: center;
  color: var(--flare-color-text-tertiary);
  pointer-events: none;
}
.message-list__swipe-reply--trailing {
  inset-inline-start: auto;
  inset-inline-end: var(--flare-size-spacing-md);
}
/* Keep a locate's temporary translation out of scrollHeight and paging geometry. */
.message-list-clip { display: grid; grid-template-columns: minmax(0, 1fr); min-height: 100%; overflow: clip; }
.message-list-content--empty { display: flex; flex-direction: column; box-sizing: border-box; min-height: 100%; }
.message-list-empty { display: grid; flex: 1; place-items: center; }
/* 版面在 design-system/styles/message-workspace.css 上，与另外两个顶部状态同一条带子。
   这里只留这一态独有的部分：它是三态中唯一可点的。 */
.message-list-pagination { flex-wrap: wrap; }
/* 往新的那一端在时间线下方：浮动键抬到它上面，不压住按钮。 */
.message-list-scroll-latest--above-newer { bottom: calc(12px + var(--flare-size-layout-touch-target)); }
/* 文字按钮而不是描边盒子：描边圆角盒子与消息气泡是同一套表面语言，
   放在时间线顶部会被读成一条消息。触达区靠带子的 min-height 给满。 */
.message-list-pagination button { align-self: stretch; min-width: var(--flare-size-layout-touch-target); padding-inline: var(--flare-size-spacing-sm); color: var(--flare-color-primary-text); background: transparent; border: 0; font-size: inherit; font-weight: 600; cursor: pointer; }
/* 悬停只加下划线,不换色:--flare-color-primary 是「填充」色,暗色主题下它是深紫 #7047D6,
   而静息态用的 --flare-color-primary-text 在暗色下是浅紫 #A78BFA —— 拿填充色去画文字,
   一悬停就把可读的浅紫换成压在深底上的深紫。 */
.message-list-pagination button:hover { text-decoration: underline; }
.message-list-pagination button:focus-visible { outline: 2px solid var(--flare-color-border-selected); }
</style>
