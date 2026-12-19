<script setup lang="ts">
import { computed, inject } from "vue";
import MessageQuoteThumbnail, { quoteImagePreviewKey } from '../../MessageQuoteThumbnail.vue';
import { ReturnUpBackOutline } from "../../../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import type { ContentElem } from "../../../../utils/contentElem";
import { messageImageBody, normalizeToContentElem, pickNestedPayload, quotePayload } from "../../../../utils/contentElem";
import { asRecord, readString } from "../../../../utils/contentData";
import PlainTextEmojiRich from "../../../shared/PlainTextEmojiRich.vue";
import { useFlareI18nOptional } from "../../../../shared/i18n/useFlareI18n";
import { flareQuoteSenderText } from "../../../../utils/displayName";
import ImageView from "./ImageView.vue";
import ImageGroupView from "./ImageGroupView.vue";
import type { MessageMediaDownloadUiState } from "../../MessageBubble.vue";

const props = withDefaults(
  defineProps<{
    content: ContentElem;
    isSelf: boolean;
    messageId?: string;
    messageExtra?: Record<string, unknown>;
    mediaAction?: "download" | "openFolder" | null;
    mediaState?: MessageMediaDownloadUiState | null;
    pictureMediaAction?: (index: number) => "download" | "openFolder" | null;
  }>(),
  {
    messageExtra: () => ({}),
  },
);

const emit = defineEmits<{
  (event: "locate-message", messageId: string): void;
  (event: "media-action", action: "download" | "openFolder", pictureIndex?: number): void;
}>();
const { t } = useFlareI18nOptional();

const payload = computed(() => quotePayload(props.content));
const currentContent = computed(() => asRecord(payload.value.currentContent));
const currentImage = computed(() => messageImageBody(props.content));

const quotedMessageId = computed(() => readString(payload.value, "quotedMessageId"));
/** The list says whether a tap would reach the quoted message; on its own, assume it would. */
const locatable = computed(() => readString(props.messageExtra, "quoteLocatable") !== "0");
// Never the id: the projected sender, a name the host wrote in, else the kit's unnamed person (spec quoteSender).
const quotedSender = computed(() =>
  flareQuoteSenderText(
    {
      sender: payload.value.quotedSender,
      senderName: readString(payload.value, "quotedSenderName"),
      senderId: readString(payload.value, "quotedSenderId"),
    },
    t,
  ),
);
const quotedPreview = computed(() =>
  readString(props.messageExtra, "quotePreview") || readString(payload.value, "quotedTextPreview", "preview"),
);
const currentText = computed(() => {
  const direct = readString(payload.value, "currentText", "text", "body");
  if (direct) return direct;
  const current = currentContent.value;
  const currentData = pickNestedPayload(current as ContentElem, "data");
  return (
    readString(normalizeToContentElem(current) ?? current, "text", "body") ||
    readString(currentData, "text", "body") ||
    // The outer preview can contain the original, including when that source was recalled.
    t("preview.message")
  );
});
const quoteImage = inject(quoteImagePreviewKey, undefined);
</script>

<template>
  <div class="im-quote" :class="{ 'im-quote--outgoing': isSelf }">
    <div class="im-quote__source-row" :class="{ 'has-image': quoteImage }">
    <button
      v-if="quotedMessageId && locatable"
      type="button"
      class="im-quote__source im-quote__source--clickable"
      @click.stop="emit('locate-message', quotedMessageId)"
    >
      <n-icon size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="ReturnUpBackOutline" />
      <span>{{ quotedSender }}</span>
      <strong>{{ quotedPreview || t("preview.message") }}</strong>
    </button>
    <div v-else class="im-quote__source">
      <n-icon size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="ReturnUpBackOutline" />
      <span>{{ quotedSender }}</span>
      <strong>{{ quotedPreview || t("preview.message") }}</strong>
    </div>
      <MessageQuoteThumbnail v-if="quoteImage"
        :locate="quotedMessageId && locatable ? () => emit('locate-message', quotedMessageId) : undefined" />
    </div>
  <ImageView v-if="currentImage?.contentType === 'image'" :content="currentImage" :is-self="isSelf"
    :message-id="messageId" :media-action="mediaAction" :media-state="mediaState"
    @media-action="emit('media-action', $event)" />
  <ImageGroupView v-else-if="currentImage?.contentType === 'image_group'" :content="currentImage" :is-self="isSelf"
    :message-id="messageId" :picture-media-action="pictureMediaAction"
    @media-action="(action, index) => emit('media-action', action, index)" />
  <PlainTextEmojiRich v-else class="im-quote__body" :text="currentText" />
  </div>
</template>

<style scoped>
.im-quote__source-row { display: contents; }
.im-quote__source-row.has-image { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); }
.im-quote__source-row.has-image > .im-quote__source { flex: 1; min-width: 0; }
.im-quote__source {
  --flare-component-quote-fill: var(--flare-color-message-reply-background);

  box-sizing: border-box;
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  gap: var(--flare-size-spacing-2xs) var(--flare-size-spacing-xs);
  align-items: center;
  width: 100%;
  margin-block-end: var(--flare-size-spacing-xs);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-2sm);
  border: 0;
  border-inline-start: 3px solid var(--flare-color-message-reply-border);
  border-start-end-radius: var(--flare-size-radius-md);
  border-end-end-radius: var(--flare-size-radius-md);
  background: var(--flare-component-quote-fill);
  color: inherit;
  font-size: var(--flare-size-font-size-sm);
  line-height: 1.4;
  text-align: start;
}

.im-quote--outgoing .im-quote__source {
  --flare-component-quote-fill: rgb(0 0 0 / 18%);
  border-inline-start-color: color-mix(in srgb, currentColor 58%, transparent);
}

.im-quote__source > span {
  overflow: hidden;
  color: color-mix(in srgb, currentColor 82%, transparent);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.im-quote__source strong {
  display: -webkit-box;
  grid-column: 1 / -1;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow-wrap: anywhere;
  font-size: var(--flare-size-font-size-md);
  font-weight: 400;
}

.im-quote__source--clickable {
  min-height: 44px;
  cursor: pointer;
  transition: background var(--flare-component-motion-fast);
}

.im-quote__source--clickable:hover {
  background: color-mix(in srgb, currentColor 8%, var(--flare-component-quote-fill));
}

.im-quote__source--clickable:focus-visible {
  outline: 2px solid currentColor;
  outline-offset: 2px;
}

.im-quote__body {
  font-size: 14px;
  line-height: 1.5;
}
</style>
