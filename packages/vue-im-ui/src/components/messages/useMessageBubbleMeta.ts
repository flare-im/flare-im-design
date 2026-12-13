// A message's meta line: time, edited / pinned / ephemeral marks and delivery state, where it sits and how it is
// toned, the group read summary, and the row's reading unit for assistive technology.
import { computed, type ComputedRef } from "vue";
import type { FlareConversationKind } from "../../shared/contracts/conversation";
import type { MessageStatusState } from "../../shared/contracts/message-lifecycle";
import type { MessageLike } from "../../shared/contracts/messageRow";
import {
  flareMessageMetaPlacement,
  flareMessageMetaTone,
  type FlareMessageSurface,
} from "../../shared/contracts/message-surface";
import {
  flareMessageAccessibilityLabel,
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
  const messageEphemeral = computed(() => {
    const value = props.message.attributes?.ephemeralState;
    return value === "readOnce" || value === "burnAfterRead" || value === "expired" ? value : "none";
  });
  const showMessageMeta = computed(() => Boolean(messageTimeText.value || isEdited.value || messagePinned.value || messageEphemeral.value !== "none" || showMessageStatus.value));
  // A failed delivery needs a visible recovery key on the original message.
  const metaPlacement = computed(() => isFailed.value && showMessageStatus.value ? "below" : flareMessageMetaPlacement(surface.value, contentType.value));
  const metaTone = computed(() => flareMessageMetaTone(metaPlacement.value, Boolean(props.self), deliveryStatus.value));
  // The SDK's read summary belongs to the viewer's own group messages only (C3).
  const readSummary = computed(() =>
    props.self && props.conversationKind === "group" ? props.message.readSummary : undefined,
  );

  function timeText(timestamp: number): string {
    return timestamp ? formatMessageTime(timestamp, locale.value) : "";
  }

  /** The row's reading unit (spec/message-receipt-vectors.json accessibility): sender, summary, time, status. */
  function bubbleA11yLabel(): string {
    let status = "";
    if (showMessageStatus.value) {
      const receipt = flareMessageReceiptPresentation({
        conversationKind: props.conversationKind,
        self: true,
        status: deliveryStatus.value,
        readSummary: readSummary.value,
      });
      if (receipt.summary) {
        status = receipt.summary.allRead
          ? t("message.readSummaryAllRead")
          : t("message.readSummaryUnread", { count: receipt.summary.count ?? 0 });
      } else {
        status = deliveryStatus.value === "failed" ? t("message.sendFailedRetry") : t(`message.${deliveryStatus.value}`);
      }
    }
    const summary = previewTextFromMessageContent(props.message.content, locale.value) || props.message.textPreview || "";
    return flareMessageAccessibilityLabel(
      [senderLabel.value, summary, timeText(props.message.createdAt || props.message.clientCreatedAt), status],
      locale.value,
    );
  }

  return {
    messageTimeText, showMessageStatus, messageEphemeral, showMessageMeta, metaPlacement, metaTone, readSummary,
    bubbleA11yLabel,
  };
}
