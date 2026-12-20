// The row around a message bubble: the sender's name and avatar, the avatar gutter and the select control.
import { computed, type ComputedRef } from "vue";
import { useAvatarSource } from "../../composables/useAvatarSource";
import { avatarTint } from "../../shared/avatar-tint";
import type { MessageLike } from "../../shared/contracts/messageRow";
import type { FlareMessageSurface } from "../../shared/contracts/message-surface";
import type { FlareMessageRowPresentation } from "../../shared/contracts/message-grouping";
import type { useFlareI18n } from "../../shared/i18n/useFlareI18n";

export function useMessageBubbleRow(
  props: {
    readonly message: MessageLike;
    readonly self?: boolean;
    readonly multiSelectMode?: boolean;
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
  const { displaySrc: senderAvatarUrl, onImageError: onSenderAvatarError } = useAvatarSource(
    computed(() => props.message.senderAvatar?.trim() || ""),
    computed(() => props.message.senderAvatarLocalPath?.trim() || ""),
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
  const rowPresentation = computed<FlareMessageRowPresentation>(() => props.rowPresentation ?? ({
    showAvatar: false,
    reserveAvatarSpace: false,
    showSenderName: false,
    avatarPlacement: props.self ? "trailing" : "leading",
    tail: surface.value === "bubble",
  }));
  const showSenderMeta = computed(
    () =>
      !isSystemLike.value
      && !isRecalled.value
      && rowPresentation.value.showSenderName,
  );
  const showSenderAvatar = computed(
    () =>
      !isSystemLike.value
      && !isRecalled.value
      && rowPresentation.value.showAvatar,
  );
  const canOpenSender = computed(() => Boolean(!props.multiSelectMode && props.interactiveSenderAvatar && props.message.senderId));
  const reserveAvatarSpace = computed(() =>
    !isSystemLike.value && !isRecalled.value && rowPresentation.value.reserveAvatarSpace,
  );

  const showSelectControl = computed(
    () => Boolean(props.multiSelectMode) && !isSystemLike.value && !isRecalled.value
      && (props.message.lifecycle?.ephemeral ?? "none") === "none",
  );

  return {
    senderLabel, senderAvatarUrl, onSenderAvatarError, senderInitial, senderTint, rowPresentation,
    showSenderMeta, showSenderAvatar, canOpenSender, reserveAvatarSpace, showSelectControl,
  };
}
