// A message's meta line: time, edited / pinned / ephemeral marks and delivery state, where it sits and how it is
// toned, the group read summary, and the row's reading unit for assistive technology.
import { computed, type ComputedRef } from "vue";
import type { FlareConversationKind } from "../../shared/contracts/conversation";
import type { MessageEphemeralState, MessageStatusState } from "../../shared/contracts/message-lifecycle";
import type { MessageLike } from "../../shared/contracts/messageRow";
import {
  flareMessageMetaPlacement,
  flareMessageMetaTone,
  flareMessageShowsFailedBadge,
  type FlareMessageSurface,
} from "../../shared/contracts/message-surface";
import {
  flareMessageAccessibilityLabel,
  flareMessageReceiptLabel,
  flareMessageReceiptPresentation,
} from "../../shared/contracts/message-receipt";
import { formatMessageTime } from "../../shared/timeline-label";
import type { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { previewTextFromMessageContent } from "../../utils/messagePreview";

export function useMessageBubbleMeta(
  props: {
    readonly message: MessageLike;
    readonly self?: boolean;
    readonly conversationKind?: FlareConversationKind;
  },
  bubble: {
    t: ReturnType<typeof useFlareI18n>["t"];
    locale: ReturnType<typeof useFlareI18n>["locale"];
    surface: ComputedRef<FlareMessageSurface>;
    contentType: ComputedRef<string>;
    deliveryStatus: ComputedRef<MessageStatusState>;
    isFailed: ComputedRef<boolean>;
    isSystemLike: ComputedRef<boolean>;
    isRecalled: ComputedRef<boolean>;
    isEdited: ComputedRef<boolean>;
    messagePinned: ComputedRef<boolean>;
    senderLabel: ComputedRef<string>;
  },
) {
  const { t, locale, surface, contentType, deliveryStatus, isFailed, isSystemLike, isRecalled, isEdited, messagePinned, senderLabel } = bubble;
  const messageTimeText = computed(() =>
    timeText(props.message.createdAt || props.message.clientCreatedAt),
  );
  const showMessageStatus = computed(() => {
    if (!props.self || isSystemLike.value || isRecalled.value) return false;
    return true;
  });
  const messageEphemeral = computed<MessageEphemeralState>(() => {
    const value = props.message.attributes?.ephemeralState;
    return value === "readOnce" || value === "burnAfterRead" || value === "expired" ? value : "none";
  });
  const showMessageMeta = computed(() => Boolean(messageTimeText.value || isEdited.value || messagePinned.value || messageEphemeral.value !== "none" || showMessageStatus.value));
  const metaPlacement = computed(() => flareMessageMetaPlacement(surface.value, contentType.value));
  const metaTone = computed(() => flareMessageMetaTone(metaPlacement.value, Boolean(props.self), deliveryStatus.value));
  // A painted bubble whose meta goes below (a voice note) draws the row after the surface, not inside it.
  const metaUnderSurface = computed(() => metaPlacement.value === "below" && surface.value === "bubble");
  // A failed delivery's recovery key is the red badge outside the surface (P5-5), not part of the meta.
  const showFailedBadge = computed(() =>
    showMessageStatus.value && isFailed.value && flareMessageShowsFailedBadge(metaPlacement.value, Boolean(props.self), deliveryStatus.value),
  );
  // The SDK's read summary belongs to the viewer's own group messages only (C3).
  const readSummary = computed(() =>
    props.self && props.conversationKind === "group" ? props.message.readSummary : undefined,
  );

  const receipt = computed(() => flareMessageReceiptPresentation({
    conversationKind: props.conversationKind,
    self: true,
    status: deliveryStatus.value,
    readSummary: readSummary.value,
  }));
  // The status the meta draws: a group message without a valid summary shows one check, never a double check.
  const metaStatus = computed<MessageStatusState>(() => (receipt.value.mark === "check" ? "sent" : deliveryStatus.value));
  const metaProps = computed(() => ({
    timestamp: messageTimeText.value,
    edited: isEdited.value,
    pinned: messagePinned.value,
    ephemeral: messageEphemeral.value,
    status: showMessageStatus.value ? metaStatus.value : undefined,
    tone: metaTone.value,
    placement: metaPlacement.value,
    readSummary: readSummary.value,
  }));

  function timeText(timestamp: number): string {
    return timestamp ? formatMessageTime(timestamp, locale.value) : "";
  }

  /** The row's reading unit (spec/message-receipt-vectors.json labels): sender, summary, time, mark or ring label. */
  function bubbleA11yLabel(): string {
    const status = showMessageStatus.value ? flareMessageReceiptLabel(receipt.value, t) : "";
    const summary = props.message.content?.contentType === "rich_text" ? t("preview.richText") : previewTextFromMessageContent(props.message.content, locale.value) || props.message.textPreview || "";
    return flareMessageAccessibilityLabel(
      [props.self ? t("call.you") : senderLabel.value, summary, timeText(props.message.createdAt || props.message.clientCreatedAt), status],
      locale.value,
    );
  }

  return {
    messageTimeText, showMessageStatus, messageEphemeral, showMessageMeta, metaPlacement, readSummary,
    metaStatus, metaProps, metaUnderSurface, showFailedBadge, bubbleA11yLabel,
  };
}
