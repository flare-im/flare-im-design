<script setup lang="ts">
import { computed, getCurrentInstance } from "vue";
import type { MessageContentLike } from "../../utils/contentElem";
import { ContentView } from "./MessagesView";
import type { MessageMediaDownloadUiState } from "./MessageBubble.vue";
import type { FlareLocationValue } from "../../shared/contracts/location";

const props = defineProps<{
  content?: MessageContentLike;
  self?: boolean;
  previewMode?: boolean;
  messageId?: string;
  /** The id a custom renderer receives as `messageId` (server id, else client id). */
  rendererMessageId?: string;
  conversationId?: string;
  messageExtra?: Record<string, unknown>;
  senderName?: string;
  /** The sender's id, handed to a custom renderer as `senderId`. */
  senderId?: string;
  /** The display name the host gave the sender (no fallback), handed to a custom renderer as `senderName`. */
  senderDisplayName?: string;
  mediaAction?: "download" | "openFolder" | null;
  mediaState?: MessageMediaDownloadUiState | null;
  /** An album picture's save through the host (P6-8). */
  pictureMediaAction?: (index: number) => "download" | "openFolder" | null;
  /** The row is in multi-select: every control in the content is inert and a tap selects the row. */
  selectionMode?: boolean;
  canSelectCode?: boolean;
}>();

const emit = defineEmits<{
  (event: "locate-message", messageId: string): void;
  (event: "media-action", action: "download" | "openFolder", pictureIndex?: number): void;
  (event: "vote", optionIndex: number): void;
  (event: "taskToggle", done: boolean): void;
  (event: "cardOpen", userId: string): void;
  (event: "locationOpen", location: FlareLocationValue): void;
  /** A file card's body was opened. Without a listener, or while selecting, the card body is not a control. */
  (event: "openFile"): void;
}>();

// A poll's options and a task's checkbox are controls only while the host takes them.
const instance = getCurrentInstance();
const intentListeners = computed(() => (props.selectionMode ? {} : {
  ...(instance?.vnode.props?.onVote ? { vote: (optionIndex: number) => emit("vote", optionIndex) } : {}),
  ...(instance?.vnode.props?.onTaskToggle ? { taskToggle: (done: boolean) => emit("taskToggle", done) } : {}),
  ...(instance?.vnode.props?.onCardOpen ? { cardOpen: (userId: string) => emit("cardOpen", userId) } : {}),
  ...(instance?.vnode.props?.onLocationOpen
    ? { locationOpen: (location: FlareLocationValue) => emit("locationOpen", location) }
    : {}),
  ...(instance?.vnode.props?.onOpenFile ? { openFile: () => emit("openFile") } : {}),
}));
</script>

<template>
  <ContentView
    :content="content"
    :is-self="self"
    :preview-mode="previewMode"
    :message-id="messageId"
    :renderer-message-id="rendererMessageId"
    :conversation-id="conversationId"
    :message-extra="messageExtra"
    :sender-name="senderName"
    :sender-id="senderId"
    :sender-display-name="senderDisplayName"
    :media-action="mediaAction"
    :media-state="mediaState"
    :picture-media-action="pictureMediaAction"
    :selection-mode="selectionMode"
    :can-select-code="canSelectCode"
    v-on="intentListeners"
    @locate-message="emit('locate-message', $event)"
    @media-action="(action: 'download' | 'openFolder', picture?: number) => picture === undefined ? emit('media-action', action) : emit('media-action', action, picture)"
  />
</template>
