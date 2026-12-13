// The row around a message bubble: the sender's name and avatar, grouping, the avatar gutter and the select control.
import { computed, type ComputedRef } from "vue";
import { avatarTint } from "../../shared/avatar-tint";
import type { MessageLike } from "../../shared/contracts/messageRow";
import type { FlareMessageSurface } from "../../shared/contracts/message-surface";
import type {
  FlareMessageGroupPosition,
  FlareMessageRowPresentation,
} from "../../shared/contracts/message-grouping";
import type { useFlareI18n } from "../../shared/i18n/useFlareI18n";

export function useMessageBubbleRow(
  props: {
    readonly message: MessageLike;
    readonly self?: boolean;
    readonly multiSelectMode?: boolean;
    readonly groupPosition?: FlareMessageGroupPosition;
    readonly rowPresentation?: FlareMessageRowPresentation;
    readonly interactiveSenderAvatar?: boolean;
  },
  bubble: {
    t: ReturnType<typeof useFlareI18n>["t"];
    surface: ComputedRef<FlareMessageSurface>;
    isSystemLike: ComputedRef<boolean>;
    isRecalled: ComputedRef<boolean>;
  },
) {
  const { t, surface, isSystemLike, isRecalled } = bubble;
  const senderLabel = computed(
    () =>
      props.message.senderDisplayName?.trim() ||
      props.message.senderId ||
      t("composer.replyFallback"),
  );
  const senderAvatarUrl = computed(
    () => props.message.senderAvatar?.trim() || "",
  );
  const senderInitial = computed(() => {
    const source = senderLabel.value.trim() || props.message.senderId || "?";
    return Array.from(source)[0]?.toUpperCase() ?? "?";
  });
  // Same deterministic pastel FlareAvatar uses, seeded by the display name — so a
  // sender's bubble avatar matches their avatar in the list + chat header (was a
  // fixed blue-cyan gradient for everyone).
  const senderTint = computed(() =>
    avatarTint(props.message.senderDisplayName || props.message.senderId),
  );
  const groupPosition = computed(() => props.groupPosition ?? "single");
  const isGroupStart = computed(() => groupPosition.value === "single" || groupPosition.value === "first");
  const isGroupEnd = computed(() => groupPosition.value === "single" || groupPosition.value === "last");
  const rowPresentation = computed<FlareMessageRowPresentation>(() => props.rowPresentation ?? ({
    showAvatar: false,
    reserveAvatarSpace: false,
    showSenderName: false,
    avatarPlacement: props.self ? "trailing" : "leading",
    tail: surface.value === "bubble" && isGroupEnd.value,
  }));
  const showSenderMeta = computed(
    () =>
      !isSystemLike.value
      && !isRecalled.value
      && !props.multiSelectMode
      && rowPresentation.value.showSenderName,
  );
  const showSenderAvatar = computed(
    () =>
      !isSystemLike.value
      && !isRecalled.value
      && !props.multiSelectMode
      && rowPresentation.value.showAvatar,
  );
  const canOpenSender = computed(() => Boolean(props.interactiveSenderAvatar && props.message.senderId));
  const reserveAvatarSpace = computed(() =>
    !isSystemLike.value && !isRecalled.value && !props.multiSelectMode && rowPresentation.value.reserveAvatarSpace,
  );

  const showSelectControl = computed(
    () => Boolean(props.multiSelectMode) && !isSystemLike.value && !isRecalled.value,
  );

  return {
    senderLabel, senderAvatarUrl, senderInitial, senderTint, groupPosition, isGroupStart, isGroupEnd, rowPresentation,
    showSenderMeta, showSenderAvatar, canOpenSender, reserveAvatarSpace, showSelectControl,
  };
}
