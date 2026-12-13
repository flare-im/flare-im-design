// A message bubble's keyboard focus: its place in the timeline's single Tab stop and the menu key.
import { computed, ref, useId, type ComputedRef } from "vue";
import { injectTimelineFocus } from "./timelineFocus";

export function useMessageBubbleFocus(bubble: {
  messageId: () => string;
  keyboardEnabled: ComputedRef<boolean>;
  openMenu: () => void;
}) {
  const { messageId, keyboardEnabled: bubbleKeyboardEnabled } = bubble;
  // In a message list only one bubble takes Tab (see timelineFocus.ts); the hover controls repeat
  // what the menu offers, so there they join the Tab sequence only while focus is inside this message.
  const timelineFocus = injectTimelineFocus();
  const rowFocused = ref(false);
  const bubbleBodyId = `flare-message-body-${useId()}`;
  const bubbleTabindex = computed(() => {
    if (!bubbleKeyboardEnabled.value) return undefined;
    return !timelineFocus || timelineFocus.target.value === messageId() ? 0 : -1;
  });
  const hoverControlsTabbable = computed(() => !timelineFocus || rowFocused.value);

  function onRowFocusin(): void {
    rowFocused.value = true;
    if (bubbleKeyboardEnabled.value) timelineFocus?.activate(messageId());
  }

  function onRowFocusout(event: FocusEvent): void {
    const next = event.relatedTarget as Node | null;
    if (next && (event.currentTarget as HTMLElement).contains(next)) return;
    rowFocused.value = false;
  }

  function onBubbleKeydown(event: KeyboardEvent): void {
    if (!bubbleKeyboardEnabled.value || event.target !== event.currentTarget) return;
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault();
      bubble.openMenu();
    }
  }

  return { bubbleBodyId, bubbleTabindex, hoverControlsTabbable, onRowFocusin, onRowFocusout, onBubbleKeydown };
}
