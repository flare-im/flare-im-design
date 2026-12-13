// A message's reactions: the pills under the bubble, whether a tap toggles them, and the hover quick-set.
import { computed, h, type ComputedRef } from "vue";
import type { DropdownOption } from "naive-ui";
import {
  isMessageMenuActionEnabled,
  mergeMessageMenuConfig,
  type MessageMenuConfig,
} from "../../shared/config/messageMenu";
import { MESSAGE_QUICK_REACTIONS } from "../../shared/constants/messageReactions";
import type { MessageStatusState } from "../../shared/contracts/message-lifecycle";
import type { FlareMessageMetaPlacement } from "../../shared/contracts/message-surface";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { buildMessageMenuContext } from "../../utils/buildMessageMenuOptions";
import FlareReactionSummary from "./FlareReactionSummary.vue";
import MessageMeta from "./MessageMeta.vue";

export function useMessageBubbleReactions(
  props: {
    readonly message: MessageLike;
    readonly currentUserId: string;
    readonly menuConfig?: MessageMenuConfig;
  },
  bubble: {
    isSystemLike: ComputedRef<boolean>;
    isRecalled: ComputedRef<boolean>;
    isChromelessCard: ComputedRef<boolean>;
    showMenuChrome: ComputedRef<boolean>;
    // The meta the footer carries after the pills.
    showMessageMeta: ComputedRef<boolean>;
    messageTimeText: ComputedRef<string>;
    isEdited: ComputedRef<boolean>;
    messagePinned: ComputedRef<boolean>;
    messageEphemeral: ComputedRef<"readOnce" | "burnAfterRead" | "expired" | "none">;
    showMessageStatus: ComputedRef<boolean>;
    deliveryStatus: ComputedRef<MessageStatusState>;
    metaPlacement: ComputedRef<FlareMessageMetaPlacement>;
    readSummary: ComputedRef<MessageLike["readSummary"]>;
    metaListeners: ComputedRef<{ onResend?: () => void; onReadReceiptOpen?: () => void }>;
    onReact: (emoji: string) => void;
  },
) {
  const {
    isSystemLike, isRecalled, isChromelessCard, showMenuChrome, showMessageMeta, messageTimeText, isEdited, messagePinned,
    messageEphemeral, showMessageStatus, deliveryStatus, metaPlacement, readSummary, metaListeners,
  } = bubble;
  const reactions = computed(() =>
    (isRecalled.value ? [] : props.message.reactions ?? []).map((reaction) => ({
      ...reaction,
      reactedBySelf: reaction.selected,
    })),
  );
  const showReactionFooter = computed(() => !isSystemLike.value && reactions.value.length > 0);

  // A reaction pill toggles the viewer's reaction when reacting is on for this message (same
  // gate as the reaction picker, so a host that does not handle `react` gets display-only pills).
  const canToggleReaction = computed(
    () =>
      showMenuChrome.value &&
      isMessageMenuActionEnabled(
        mergeMessageMenuConfig(props.menuConfig),
        "react",
        buildMessageMenuContext(props.message, props.currentUserId),
      ),
  );

  // Both menu layouts use the same footer, so reaction and metadata actions
  // stay in the same order on desktop and touch.
  const ReactionFooter = () => h(
    FlareReactionSummary,
    {
      class: {
        "message-reactions": true,
        "message-reactions--two-chips": !isChromelessCard.value && reactions.value.length > 1,
      },
      reactions: reactions.value,
      readOnly: !canToggleReaction.value,
      hideAdd: true,
      onToggle: (emoji: string) => bubble.onReact(emoji),
    },
    {
      trailing: () => showMessageMeta.value ? h(MessageMeta, {
        timestamp: messageTimeText.value,
        edited: isEdited.value,
        pinned: messagePinned.value,
        ephemeral: messageEphemeral.value,
        status: showMessageStatus.value ? deliveryStatus.value : undefined,
        tone: "default",
        placement: metaPlacement.value === "inline" ? "bubbleFooter" : metaPlacement.value,
        readSummary: readSummary.value,
        ...metaListeners.value,
      }) : null,
    },
  );

  // Reaction quick-set — shared with the mobile long-press sheet so PC hover and
  // mobile show the exact same emoji (single source: MESSAGE_QUICK_REACTIONS).
  const reactionPickerOptions: DropdownOption[] = MESSAGE_QUICK_REACTIONS.map((emoji) => ({
    label: emoji,
    key: emoji,
    icon: () => h("span", { style: "font-size:16px" }, emoji),
  }));

  function onReactionSelect(emoji: string): void {
    bubble.onReact(emoji);
  }

  return { showReactionFooter, ReactionFooter, reactionPickerOptions, onReactionSelect };
}
