import { onBeforeUnmount, onMounted, ref, watch, type Ref } from "vue";

export type ComposerFocusLine = "pointer" | "keyboard" | null;

/**
 * P6-2: how the bar's top line answers editor focus. Reached by pointer it only strengthens a little;
 * reached from the keyboard (Tab) it becomes the 2px brand line. Decided when focus arrives, so typing
 * afterwards does not turn a clicked editor into a keyboard one; a click inside a keyboard-focused editor
 * turns it back. The line is drawn over the existing hairline, so focus never changes the bar's size.
 */
export function useComposerFocusLine(root: Ref<HTMLElement | null>, inputFocused: Ref<boolean>) {
  const focusLine = ref<ComposerFocusLine>(null);
  let keyboard = false;
  function onKeydown(event: KeyboardEvent): void {
    if (!event.metaKey && !event.ctrlKey && !event.altKey) keyboard = true;
  }
  function onPointerdown(event: PointerEvent): void {
    keyboard = false;
    const row = root.value?.querySelector(".composer-input-row");
    if (focusLine.value === "keyboard" && row?.contains(event.target as Node)) focusLine.value = "pointer";
  }
  watch(inputFocused, (focused) => { focusLine.value = focused ? (keyboard ? "keyboard" : "pointer") : null; });
  onMounted(() => {
    document.addEventListener("keydown", onKeydown, true);
    document.addEventListener("pointerdown", onPointerdown, true);
  });
  onBeforeUnmount(() => {
    document.removeEventListener("keydown", onKeydown, true);
    document.removeEventListener("pointerdown", onPointerdown, true);
  });
  return { focusLine };
}
