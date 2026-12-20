<script setup lang="ts">
import { computed, getCurrentInstance, h, provide, ref, type Directive, type FunctionalComponent } from "vue";
import type { FlareConversationKind } from "../../shared/contracts/conversation";
import type { MessageMediaDownloadUiState } from "../../shared/contracts/media";
import { EllipsisHorizontalOutline } from "../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import { messageContentTypeForUi } from "../../utils/messageContent";
import { messageRetryUnavailableReason } from "../../utils/messageActionAvailability";
import { useLongPress } from "../../composables/useLongPress";
import { flareAlbumPictureIndex } from "../../utils/messageMedia";
import { messageMenuSource } from "./message-menu-source";
import { useMessageMenuInteraction } from "../../composables/chat/useMessageMenuInteraction";
import FlareIcon from "../general/FlareIcon.vue";
import PlaceholderView from "./MessagesView/views/PlaceholderView.vue";
import FlareProjectedMessageCard from "./FlareProjectedMessageCard.vue";
import MessageContentView from "./MessageContentView.vue";
import type { FlareLocationValue } from "../../shared/contracts/location";
import MessageBubbleHoverToolbar from "./MessageBubbleHoverToolbar.vue";
import { vFlareLoop } from "../../composables/visible-loop";
import { vMessageChange } from "./message-motion";
import FlareTag from "../general/FlareTag.vue";
import { memberIdentity } from "../contacts/member-role";
import MessageMenu from "./MessageMenu.vue";
import MessageMeta from "./MessageMeta.vue";
import FlareEphemeralMessageCard from "./FlareEphemeralMessageCard.vue";
import { messageTakesFocus } from "./timelineFocus";
import { useMessageBubbleCardQuote } from "./useMessageBubbleCardQuote";
import { useMessageBubbleFocus } from "./useMessageBubbleFocus";
import { useMessageBubbleMediaAction } from "./useMessageBubbleMediaAction";
import { useMessageBubbleMeta } from "./useMessageBubbleMeta";
import { useMessageBubbleReactions } from "./useMessageBubbleReactions";
import { useMessageBubbleRow } from "./useMessageBubbleRow";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import { cancelMediaSaveKey, type MessageMenuConfig } from "../../shared/config/messageMenu";
import { buildMessageContextSheetModel, type MessageMenuExtension } from "../../utils/buildMessageMenuOptions";
import { messageSurfaceOf, projectedMessageCard } from "../../utils/messageSurface";
import { previewTextFromMessageContent } from "../../utils/messagePreview";
import { useFlareMessageRenderers } from "../../shared/message-renderers";
import MessageCardQuote from "./MessageCardQuote.vue";
import { quoteImagePreviewKey } from "./MessageQuoteThumbnail.vue";
import { resolveMessageStatus } from "../../utils/messageStatus";
import {
  flareMessageBubbleTone,
  type FlareMessageSurface,
} from "../../shared/contracts/message-surface";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareMessageRowPresentation } from "../../shared/contracts/message-grouping";

export type { MessageLike } from "../../shared/contracts/messageRow";

export type { MessageMediaDownloadUiState } from "../../shared/contracts/media";

const props = defineProps<{
  message: MessageLike;
  currentUserId: string;
  self?: boolean;
  multiSelectMode?: boolean;
  selected?: boolean;
  menuConfig?: MessageMenuConfig;
  /** Host actions (report, translate, ...) listed in the message menu; selecting one emits `action`. */
  actions?: readonly MessageMenuExtension[];
  conversationKind?: FlareConversationKind;
  rowPresentation?: FlareMessageRowPresentation;
  /**
   * The surface the content is drawn on (spec/message-surface-vectors.json). Absent: derived from the content, the
   * quote, the recall / delete state and the renderer registry. MessageList passes the one it grouped by.
   */
  surface?: FlareMessageSurface;
  mediaDownloadState?: MessageMediaDownloadUiState;
  /**
   * Will a tap on this message's quote reach the quoted message? False draws the quote as text
   * rather than a control. The list decides it (it knows its rows and whether the host listens);
   * a bubble used on its own assumes the host can act.
   */
  quoteLocatable?: boolean;
  interactiveSenderAvatar?: boolean;
  openEphemeral?: (message: MessageLike) => void;
}>();

provide(quoteImagePreviewKey, computed(() => {
  const image = props.message.quotedImage;
  if (!props.multiSelectMode && image?.target.part === "quote") return { image, source: props.menuConfig?.imageCopy };
}));
provide(cancelMediaSaveKey, computed(() => props.mediaDownloadState === "downloading"
  ? props.menuConfig?.mediaSave?.(props.message)?.cancel : undefined));

const emit = defineEmits<{
  (event: "react", messageId: string, emoji: string): void;
  (event: "edit", messageId: string): void;
  (event: "delete", messageId: string): void;
  (event: "pin", messageId: string, pinned: boolean, scope: "conversation" | "self"): void;
  (event: "mark", messageId: string): void;
  (event: "preview", messageId: string): void;
  (event: "mediaAction", messageId: string, action: "download" | "openFolder", pictureIndex?: number): void;
  (event: "reply", messageId: string): void;
  (event: "forward", messageId: string): void;
  (event: "multiSelect", messageId: string): void;
  (event: "recall", messageId: string): void;
  (event: "resend", clientMsgId: string): void;
  (event: "toggle-select", messageId: string): void;
  (event: "locate-message", messageId: string): void;
  (event: "action", actionId: string, messageId: string): void;
  (event: "copy", messageId: string, copied: boolean): void;
  /** A tapped poll option, by its index. Without a listener, or while selecting, polls are read-only. */
  (event: "vote", messageId: string, optionIndex: number): void;
  /** A tapped task checkbox, with the done state asked for. Without a listener, or while selecting, tasks are read-only. */
  (event: "taskToggle", messageId: string, done: boolean): void;
  /** A tapped person's card, with its user id. Without a listener, or while selecting, cards only display. */
  (event: "cardOpen", messageId: string, userId: string): void;
  (event: "senderOpen", userId: string): void;
  /** A tapped location card. Without a listener the card links to the web map; while selecting it does nothing. */
  (event: "locationOpen", messageId: string, location: FlareLocationValue): void;
  /** The group read summary was tapped ("3 unread"); the host opens ReadReceiptSheet. Without a listener it is text. */
  (event: "readReceiptOpen", messageId: string): void;
  /** A file card's body was opened: the host opens the file. Without a listener, or while selecting, it only displays. */
  (event: "openFile", messageId: string): void;
  (event: "resumeUpload", messageId: string): void;
  (event: "cancelUpload", messageId: string): void;
}>();

const { profile } = useMessageMenuInteraction();
const { t, locale } = useFlareI18n();
const menuRef = ref<InstanceType<typeof MessageMenu> | null>(null);
const bubbleAnchorRef = ref<HTMLElement | null>(null);

function messageId(): string {
  return resolveMessageId(props.message);
}

// Selecting taps select the row: a poll or a task is not a control then.
const bubbleInstance = getCurrentInstance();
const bodyIntentListeners = computed(() => {
  const listeners = bubbleInstance?.vnode.props;
  if (props.multiSelectMode) return {};
  return {
    ...(listeners?.onVote ? { vote: (optionIndex: number) => emit("vote", messageId(), optionIndex) } : {}),
    ...(listeners?.onTaskToggle ? { taskToggle: (done: boolean) => emit("taskToggle", messageId(), done) } : {}),
    ...(listeners?.onCardOpen ? { cardOpen: (userId: string) => emit("cardOpen", messageId(), userId) } : {}),
    ...(listeners?.onLocationOpen
      ? { locationOpen: (location: FlareLocationValue) => emit("locationOpen", messageId(), location) }
      : {}),
    ...(listeners?.onOpenFile ? { openFile: () => emit("openFile", messageId()) } : {}),
  };
});

function isPinned(message: MessageLike): boolean {
  return message.pinned === true;
}

const ephemeral = computed(() => props.message.lifecycle?.ephemeral ?? "none");
const contentType = computed(() =>
  messageContentTypeForUi(ephemeral.value === "none" ? props.message.content?.contentType ?? "text" : "placeholder"),
);
const canSelectCode = computed(() => contentType.value === "rich_text" && !props.multiSelectMode &&
  buildMessageContextSheetModel(props.message, props.currentUserId, props.menuConfig).list.some(item => item.key === "selectText"));
const isSystemLike = computed(() =>
  ["system", "notification"].includes(contentType.value),
);
// A deleted message is a centred notice in place of its content, like a recall.
const isDeleted = computed(() => props.message.lifecycle?.mutation === "deleted" && !props.message.isRecalled);
const systemText = computed(() => previewTextFromMessageContent(
  props.message.content, locale.value, props.message.textPreview,
));
const isRecalled = computed(() => props.message.isRecalled || isDeleted.value);
const deliveryStatus = computed(() => resolveMessageStatus(props.message));
const messageRenderers = useFlareMessageRenderers();
const projectedCard = computed(() => projectedMessageCard(props.message, messageRenderers));
// The surface (C1): bubble, bareMedia (the media is the surface), card (the content's own shell is the surface: no
// bubble background, border, padding or tail around it) or centered (a notice line).
const surface = computed<FlareMessageSurface>(() => props.surface ?? messageSurfaceOf(props.message, messageRenderers));
const isChromelessMedia = computed(() => surface.value === "bareMedia");
const isChromelessCard = computed(() => surface.value === "card");
const { cardQuoteClaimed, hasCardQuote, locateCardQuote } = useMessageBubbleCardQuote(props, {
  isChromelessCard,
  onLocate: (target) => emit("locate-message", target),
});
// The id a custom renderer is handed: the server id the SDK and plugins key by, else the client id.
const rendererMessageId = computed(() => props.message.serverId || props.message.clientMsgId);
// Failure is marked next to the timestamp on the viewer's own message.
const isFailed = computed(() => flareMessageBubbleTone(Boolean(props.self), deliveryStatus.value) === "failed");
const messagePinned = computed(() => isPinned(props.message));
const isEdited = computed(() =>
  Boolean(
    props.message.isEdited,
  ),
);
const messageExtraForContent = computed(() => ({
  ...(props.message.attributes ?? {}),
  textPreview: props.message.textPreview,
  quotePreview: props.message.quotePreview,
  // "0" when nothing would happen on a tap: the quote is then text, not a button.
  quoteLocatable: props.quoteLocatable === false ? "0" : "1",
  // Lets text bodies tell a mention of the reader from other mentions.
  currentUserId: props.currentUserId,
}));
const {
  senderLabel, senderAvatarUrl, onSenderAvatarError, senderInitial, senderTint, rowPresentation,
  showSenderMeta, showSenderAvatar, canOpenSender, reserveAvatarSpace, showSelectControl,
} = useMessageBubbleRow(props, { t, surface, isSystemLike, isRecalled });
const sender = computed(() => memberIdentity(
  t,
  props.self ? t("call.you") : senderLabel.value,
  showSenderMeta.value && props.conversationKind === "group" ? props.message.senderRole : undefined,
));
const recalledHint = computed(() => {
  if (isDeleted.value) return t("message.deleted");
  if (props.self) return t("message.recalledSelf");
  if (props.conversationKind === "group") {
    return t("message.recalledGroupOther", { name: senderLabel.value });
  }
  return t("message.recalledPeer");
});
const {
  messageTimeText, showMessageStatus, messageEphemeral, showMessageMeta, metaPlacement, readSummary,
  metaStatus, metaProps, metaUnderSurface, bubbleA11yLabel,
} = useMessageBubbleMeta(props, {
  t, locale, surface, contentType, deliveryStatus, isSystemLike, isRecalled, isEdited, messagePinned,
  senderLabel: computed(() => sender.value.name),
});
// The read ring and the failed badge are keys only while the host listens for them (listeners are read at render).
const metaListeners = computed(() => {
  const listeners = bubbleInstance?.vnode.props;
  return {
    ...(listeners?.onReadReceiptOpen ? { onReadReceiptOpen: () => emit("readReceiptOpen", messageId()) } : {}),
    ...(listeners?.onResend ? { onResend: () => emit("resend", props.message.clientMsgId) } : {}),
    retryUnavailableReason: isFailed.value
      ? messageRetryUnavailableReason(props.message, props.menuConfig?.retryUnavailableReason)
      : undefined,
  };
});
const uploadProgress = computed(() => {
  const n = Number(props.message.localState?.uploadProgress) || 0;
  return Math.max(0, Math.min(100, Math.round(n)));
});
const uploadLabel = computed(() => props.message.localState?.uploadPaused
  ? t("mediaMessage.uploadPaused")
  : "");
const showUploadProgress = computed(() =>
  !isSystemLike.value &&
  !isRecalled.value &&
  Boolean(props.message.localState?.uploading || (uploadProgress.value > 0 && uploadProgress.value < 100)),
);
// Over the picture for images and video; under the body for a file or a voice note, whose name and size are what
// the sender checks while it uploads — a pill over them hid the size line.
const uploadProgressOnMedia = computed(() =>
  showUploadProgress.value && !uploadLabel.value &&
  ["image", "image_group", "video"].includes(contentType.value),
);

const showMenuChrome = computed(
  () => !props.multiSelectMode && messageTakesFocus(props.message),
);

const bubbleKeyboardEnabled = computed(() => showMenuChrome.value);

const { bubbleBodyId, bubbleTabindex, hoverControlsTabbable, onRowFocusin, onRowFocusout, onBubbleKeydown } =
  useMessageBubbleFocus({ messageId, keyboardEnabled: bubbleKeyboardEnabled, openMenu: openTouchMenu });

const { showReactionFooter, ReactionFooter, reactionPickerOptions, onReactionSelect } = useMessageBubbleReactions(props, {
  isSystemLike, isRecalled, isChromelessCard, showMenuChrome, showMessageMeta, messageTimeText, isEdited, messagePinned,
  messageEphemeral, showMessageStatus, deliveryStatus: metaStatus, metaPlacement, readSummary, metaListeners,
  onReact: (emoji) => emit("react", messageId(), emoji),
});

const { mediaHoverAction, mediaActionClassNames, fileInlineMediaAction, mediaIssue, pictureMediaAction } = useMessageBubbleMediaAction(props, {
  contentType,
  showMenuChrome,
  t,
});

// The hover toolbar shares a row with the bubble; without it the bubble sits in the host directly (a fragment).
const trailing = computed(() => rowPresentation.value.avatarPlacement === "trailing");
const ToolbarRow: FunctionalComponent<{ on: boolean; trailing: boolean }> = (row, { slots }) =>
  row.on
    ? h("div", { class: ["message-bubble-toolbar-row", { "message-bubble-toolbar-row--trailing": row.trailing }] }, slots.default?.())
    : slots.default?.();
ToolbarRow.props = ["on", "trailing"];

/**
 * 时间戳与状态跟在最后一行右侧，而不是自己另起一行。
 *
 * `.message-bubble-body` 是块级的，而 `MessageMeta` 就在它里面，所以每条消息的
 * 时间戳都会独占一行：一条两行的中文消息实测 42px 文本 + 13px 时间戳 = 78px 气泡，
 * 约四分之一的高度花在一行只有「21:15」的行上。时间线是这个产品看得最多的一屏。
 *
 * kit 里本来就有这套机制（`.message-bubble-body--trailing-status` +
 * `.bubble-inline-status`），但没有任何组件加过这两个类 —— 是写完没接上的死样式。
 *
 * 只对纯文本开：媒体、卡片、富文本各有自己的排版，把 meta 塞进它们的行尾会挤坏。
 */
const inlineMeta = computed(() => showMessageMeta.value && !showReactionFooter.value && metaPlacement.value === "inline");

// Inspect the rendered Markdown on mount and after edits, without parsing every message twice.
const vBlockEnding: Directive<HTMLElement, boolean> = (bubble, { value }) => {
  bubble.toggleAttribute("data-block-ending", value && !!bubble.querySelector(".fm-text > div > :last-child:not(p)"));
};

const bubbleClassNames = computed(() => [
  `message-bubble--${contentType.value}`,
  {
    "message-bubble--inline-meta": inlineMeta.value,
    "message-bubble-self": props.self,
    "message-bubble--pinned": isPinned(props.message),
    "message-bubble--chromeless-media": isChromelessMedia.value,
    "message-bubble--paused-media": isChromelessMedia.value && showUploadProgress.value && Boolean(uploadLabel.value),
    "message-bubble--chromeless-card": isChromelessCard.value,
  },
]);

const bubbleHostClassNames = computed(() => ({
  "message-bubble-host--trailing": trailing.value,
  "message-bubble-host--toolbar-beside":
    showMenuChrome.value && profile.value.showHoverToolbar,
  "message-bubble-host--chromeless-card": isChromelessCard.value,
}));

const dropdownPlacement = computed(() =>
  profile.value.mode === "tablet"
    ? (trailing.value ? "left-start" : "right-start")
    : (trailing.value ? "bottom-end" : "bottom-start"),
);

useLongPress(bubbleAnchorRef, {
  enabled: () => showMenuChrome.value && profile.value.enableLongPress,
  source: event => messageMenuSource(props, flareAlbumPictureIndex(event.target)),
  delayMs: () => profile.value.longPressMs,
  onLongPress: (event) => {
    if (!(event.target instanceof Element && event.target.closest("[data-quote-image]"))) {
      menuRef.value?.openMenu(undefined, event.target);
    }
  },
});

function openTouchMenu(): void {
  menuRef.value?.openMenu();
}

function emitMediaHoverAction(): void {
  const model = mediaHoverAction.value;
  if (!model?.action) return;
  emit("mediaAction", messageId(), model.action);
}

</script>

<template>
  <article
    v-message-change="message"
    class="message-row"
    :class="{
      'message-row--trailing': trailing,
      'message-row--self': self,
      'message-row--selected': showSelectControl && selected,
      'message-row--system': isSystemLike,
      'message-row--recalled': isRecalled,
      'message-row--selectable': showSelectControl,
      'message-row--failed': isFailed,
      'message-row--with-meta': showSenderMeta,
      'message-row--with-avatar': showSenderAvatar,
      'message-row--avatar-gutter': reserveAvatarSpace,
      'message-row--avatar-trailing': reserveAvatarSpace && trailing,
    }"
    :data-menu-surface="profile.mode"
    :data-message-id="messageId()"
    :data-ephemeral="ephemeral === 'none' ? undefined : ephemeral"
    :data-surface="surface"
    @focusin="onRowFocusin"
    @focusout="onRowFocusout"
    @click="showSelectControl && emit('toggle-select', messageId())"
  >
    <button
      v-if="showSelectControl"
      type="button"
      role="checkbox"
      class="message-select"
      :aria-checked="Boolean(selected)"
      :aria-label="t('message.selectMessage', { label: bubbleA11yLabel() })"
    >
      <span class="message-select__mark" aria-hidden="true">
        <FlareIcon v-if="selected" name="check" :size="16" />
      </span>
    </button>

    <component
      :is="canOpenSender ? 'button' : 'div'"
      v-if="showSenderAvatar"
      :type="canOpenSender ? 'button' : undefined"
      class="message-avatar"
      :class="{ 'message-avatar--trailing': trailing }"
      :style="senderAvatarUrl ? undefined : { background: senderTint.bg, color: senderTint.fg }"
      :aria-hidden="canOpenSender ? undefined : true"
      :aria-label="canOpenSender ? senderLabel : undefined"
      @click="canOpenSender && emit('senderOpen', message.senderId)"
    >
      <img
        v-if="senderAvatarUrl"
        :src="senderAvatarUrl"
        :alt="senderLabel"
        loading="lazy"
        @error="onSenderAvatarError"
      />
      <span v-else>{{ senderInitial }}</span>
    </component>

    <div v-if="showSenderMeta" class="message-meta" :aria-hidden="showSelectControl || undefined">
      <span class="message-meta__name">{{ senderLabel }}</span>
      <FlareTag v-if="sender.tag" v-bind="sender.tag" />
    </div>

    <div v-if="isSystemLike" class="message-recalled-hint">
      {{ systemText }}
    </div>

    <div v-else-if="isRecalled" class="message-recalled-hint" :data-deleted="isDeleted || undefined">
      {{ recalledHint }}
    </div>

    <FlareEphemeralMessageCard v-else-if="ephemeral === 'readOnce' || ephemeral === 'burnAfterRead'"
      :photo="ephemeral === 'readOnce'" :self="self" :selecting="multiSelectMode" :available="!!openEphemeral"
      @open="openEphemeral?.(message)">
      <MessageMeta :timestamp="messageTimeText" :status="self ? metaStatus : undefined" placement="below" />
    </FlareEphemeralMessageCard>
    <div v-else-if="ephemeral === 'expired'" class="message-bubble" :class="{ 'message-bubble-self': self }">
      <PlaceholderView :is-self="Boolean(self)" expired />
      <MessageMeta :timestamp="messageTimeText" :tone="self ? 'onOutgoing' : 'default'" />
    </div>

    <div
      v-else
      class="message-bubble-host"
      :class="bubbleHostClassNames"
      :inert="multiSelectMode || undefined"
    >
      <!-- With the hover toolbar the menu and the toolbar share a row; otherwise the menu sits in the host itself. -->
      <ToolbarRow :on="showMenuChrome && profile.showHoverToolbar" :trailing="trailing">
        <MessageMenu
          ref="menuRef"
          :message="message"
          :current-user-id="currentUserId"
          :presentation="profile.menuPresentation"
          :enable-context-menu="profile.enableContextMenu"
          :suppress-menu="!showMenuChrome"
          :has-reactions="showReactionFooter"
          :menu-config="menuConfig"
          :actions="actions"
          :dropdown-placement="dropdownPlacement"
          @reply="emit('reply', $event)"
          @forward="emit('forward', $event)"
          @multi-select="emit('multiSelect', $event)"
          @edit="emit('edit', $event)"
          @recall="emit('recall', $event)"
          @resend="emit('resend', $event)"
          @pin="(id: string, pinned: boolean, scope: 'conversation' | 'self') => emit('pin', id, pinned, scope)"
          @mark="emit('mark', $event)"
          @preview="emit('preview', $event)"
          @media-action="(id: string, action: 'download' | 'openFolder', picture?: number) => picture === undefined ? emit('mediaAction', id, action) : emit('mediaAction', id, action, picture)"
          @delete="emit('delete', $event)"
          @action="(actionId: string, id: string) => emit('action', actionId, id)"
          @copy="(id: string, copied: boolean) => emit('copy', id, copied)"
          @react="(emoji: string) => emit('react', messageId(), emoji)"
        >
          <div
            ref="bubbleAnchorRef"
            v-block-ending="inlineMeta"
            class="message-bubble"
            :class="[
              ...bubbleClassNames,
              { 'message-bubble--focusable': bubbleKeyboardEnabled },
            ]"
            :tabindex="bubbleTabindex"
            :role="bubbleKeyboardEnabled ? 'group' : undefined"
            :aria-label="bubbleKeyboardEnabled ? bubbleA11yLabel() : undefined"
            :aria-describedby="bubbleKeyboardEnabled ? bubbleBodyId : undefined"
            @dblclick="!multiSelectMode && emit('preview', messageId())"
            @keydown="onBubbleKeydown"
          >
            <div
              :id="bubbleBodyId"
              class="message-bubble-body"
              :class="{ 'message-bubble-body--inert': multiSelectMode }"
              :inert="multiSelectMode ? true : undefined"
            >
              <MessageCardQuote
                v-if="hasCardQuote && !cardQuoteClaimed"
                class="message-bubble-card-quote"
                :preview="message.quotePreview ?? ''"
                :plain="!isChromelessCard" :sender-name="message.quoteSenderName"
                :locate="locateCardQuote()"
              />
              <FlareProjectedMessageCard
                v-if="isChromelessCard && projectedCard"
                :card="projectedCard"
                :message-id="messageId()"
              />
              <MessageContentView
                v-else
                :content="message.content"
                :self="self"
                :message-id="messageId()"
                :renderer-message-id="rendererMessageId"
                :conversation-id="message.conversationId"
                :message-extra="messageExtraForContent"
                :sender-name="senderLabel"
                :sender-id="message.senderId"
                :sender-display-name="message.senderDisplayName ?? ''"
                :media-action="fileInlineMediaAction?.action"
                :media-state="contentType === 'file' && mediaDownloadState !== 'idle' ? mediaDownloadState : fileInlineMediaAction?.state"
                :picture-media-action="pictureMediaAction"
                :selection-mode="Boolean(multiSelectMode)"
                :can-select-code="canSelectCode"
                @locate-message="emit('locate-message', $event)"
                v-on="bodyIntentListeners"
                @media-action="(action: 'download' | 'openFolder', picture?: number) => picture === undefined ? emit('mediaAction', messageId(), action) : emit('mediaAction', messageId(), action, picture)"
              />
            </div>
            <button
              v-if="mediaIssue && contentType !== 'file'"
              type="button"
              class="message-media-issue"
              :class="`message-media-issue--${mediaIssue.state}`"
              :tabindex="hoverControlsTabbable ? undefined : -1"
              @click.stop="emit('mediaAction', messageId(), 'download')"
            >
              {{ mediaIssue.label }} · <span class="message-media-issue__action">{{ mediaIssue.action }}</span>
            </button>
            <button
              v-if="mediaHoverAction"
              v-flare-loop="mediaHoverAction.state === 'downloading'"
              type="button"
              :class="mediaActionClassNames"
              :aria-label="mediaHoverAction.label"
              :title="mediaHoverAction.label"
              :tabindex="hoverControlsTabbable ? undefined : -1"
              :disabled="!mediaHoverAction.action"
              @click.stop="emitMediaHoverAction"
            >
              <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="mediaHoverAction.icon" />
            </button>
            <MessageMeta v-if="showMessageMeta && !showReactionFooter && !metaUnderSurface" v-bind="{ ...metaProps, ...metaListeners }" />
            <div
              v-if="showUploadProgress"
              class="message-upload-progress"
              :class="{
                'message-upload-progress--media': uploadProgressOnMedia,
                'message-upload-progress--paused': uploadLabel,
              }"
              :aria-label="`${uploadLabel || t('mediaMessage.uploadProgress')} ${uploadProgress}%`"
            >
              <div class="message-upload-progress__meter">
                <span v-if="uploadLabel">{{ uploadLabel }}</span>
                <span class="message-upload-progress__text">{{ uploadProgress }}%</span>
                <span class="message-upload-progress__bar">
                  <span class="message-upload-progress__value" :style="{ width: `${Math.max(4, uploadProgress)}%` }" />
                </span>
              </div>
              <div v-if="uploadLabel && (bubbleInstance?.vnode.props?.onResumeUpload || bubbleInstance?.vnode.props?.onCancelUpload)"
                class="message-upload-progress__controls">
                <button v-if="bubbleInstance?.vnode.props?.onResumeUpload" type="button" @click.stop="emit('resumeUpload', messageId())">
                  <FlareIcon name="play" size="sm" />{{ t("mediaMessage.resumeUpload") }}
                </button>
                <button v-if="bubbleInstance?.vnode.props?.onCancelUpload" type="button"
                  :aria-label="t('mediaMessage.cancelUpload')" @click.stop="emit('cancelUpload', messageId())"><FlareIcon name="close" size="sm" /></button>
              </div>
            </div>
          </div>
          <MessageMeta
            v-if="showMessageMeta && !showReactionFooter && metaUnderSurface"
            class="message-meta-row--under-surface"
            v-bind="{ ...metaProps, ...metaListeners }"
          />
          <ReactionFooter v-if="showReactionFooter" />
        </MessageMenu>
        <MessageBubbleHoverToolbar
          v-if="showMenuChrome && profile.showHoverToolbar"
          beside
          :message="message"
          :current-user-id="currentUserId"
          :reaction-options="reactionPickerOptions"
          :menu-config="menuConfig"
          :actions="actions"
          :focusable="hoverControlsTabbable"
          :compact="profile.compactHoverToolbar"
          @quick-reply="emit('reply', messageId())"
          @reaction-select="onReactionSelect"
          @reply="emit('reply', $event)"
          @forward="emit('forward', $event)"
          @multi-select="emit('multiSelect', $event)"
          @edit="emit('edit', $event)"
          @recall="emit('recall', $event)"
          @resend="emit('resend', $event)"
          @action="(actionId: string, id: string) => emit('action', actionId, id)"
          @copy="(id: string, copied: boolean) => emit('copy', id, copied)"
          @pin="(id: string, pinned: boolean, scope: 'conversation' | 'self') => emit('pin', id, pinned, scope)"
          @mark="emit('mark', $event)"
          @preview="emit('preview', $event)"
          @media-action="(id: string, action: 'download' | 'openFolder') => emit('mediaAction', id, action)"
          @delete="emit('delete', $event)"
        />
        <button
          v-else-if="
            showMenuChrome &&
            profile.showBubbleMoreButton &&
            !profile.enableLongPress
          "
          type="button"
          class="message-bubble-more"
          :aria-label="t('message.menuAria')"
          :tabindex="hoverControlsTabbable ? undefined : -1"
          @click.stop="openTouchMenu"
        >
          <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="EllipsisHorizontalOutline" />
        </button>
      </ToolbarRow>
    </div>
  </article>
</template>
