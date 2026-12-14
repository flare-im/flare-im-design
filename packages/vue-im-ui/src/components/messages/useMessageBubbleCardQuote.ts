// A card that replies keeps its surface and draws the quote inside its shell, at the top: a shell that knows how
// (PluginView) claims it; for the others the row draws the same strip on top of the card.
import { computed, ref, type ComputedRef } from "vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { provideFlareMessageQuote } from "../../shared/message-renderers";

export function useMessageBubbleCardQuote(
  props: {
    readonly message: MessageLike;
    readonly quoteLocatable?: boolean;
    readonly multiSelectMode?: boolean;
  },
  bubble: {
    isChromelessCard: ComputedRef<boolean>;
    onLocate: (messageId: string) => void;
  },
) {
  const cardQuoteClaimed = ref(false);
  // A quote body draws its own source. Other bodies use the row's summary,
  // either above the body or in a card shell that claims the slot.
  const hasCardQuote = computed(() => props.message.content?.contentType !== "quote"
    && Boolean(props.message.replyTo?.trim() || props.message.quotePreview?.trim()));
  function locateCardQuote(): (() => void) | undefined {
    const target = props.message.replyTo?.trim();
    if (!target || props.quoteLocatable === false || props.multiSelectMode) return undefined;
    return () => bubble.onLocate(target);
  }
  provideFlareMessageQuote({
    active: () => bubble.isChromelessCard.value && hasCardQuote.value,
    preview: () => props.message.quotePreview?.trim() ?? "",
    locate: locateCardQuote,
    claim: () => { cardQuoteClaimed.value = true; },
  });
  return { cardQuoteClaimed, hasCardQuote, locateCardQuote };
}
