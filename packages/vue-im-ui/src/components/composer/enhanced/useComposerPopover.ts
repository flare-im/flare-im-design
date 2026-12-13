import { computed, onBeforeUnmount, onMounted, ref, watch, type ComputedRef, type Ref } from "vue";
import type { ComposerPanel } from "./useComposerPanels";

/** The toolbar key that opens each desktop popover (P6-4); focus goes back to it when the popover closes. */
export function composerPanelTrigger(root: HTMLElement | null, panel: ComposerPanel): HTMLElement | null {
  if (!root || !panel) return null;
  return root.querySelector<HTMLElement>(panel === "more" ? ".composer-toolbar__more" : ".composer-toolbar__emoji");
}

/**
 * P6-4: on a pointer layout the emoji and "+" panels open upward from their own key instead of as a strip as
 * wide as the composer. This measures the key and hands the panel its anchor as CSS custom properties; the
 * width (the emoji and composer panel tokens), the end-edge alignment and the clamp into narrow windows are
 * in composer-studio.css. The panel floats over the messages, so their scroll position never moves.
 */
export function useComposerPopover(context: {
  root: Ref<HTMLElement | null>;
  resolvedActivePanel: ComputedRef<ComposerPanel>;
  mobilePanels: ComputedRef<boolean>;
}) {
  const { root, resolvedActivePanel, mobilePanels } = context;
  const anchor = ref<Record<string, string>>({});
  const popover = computed(() => !mobilePanels.value && resolvedActivePanel.value !== null);

  function place(): void {
    const element = root.value;
    const trigger = composerPanelTrigger(element, resolvedActivePanel.value);
    if (!element || !trigger || mobilePanels.value) return;
    const box = element.getBoundingClientRect();
    const key = trigger.getBoundingClientRect();
    const rtl = getComputedStyle(element).direction === "rtl";
    anchor.value = {
      "--composer-panel-bottom": `${box.bottom - key.top}px`,
      "--composer-panel-end": `${rtl ? key.left - box.left : box.right - key.right}px`,
      "--composer-panel-room": `${key.top}px`,
    };
  }

  watch([resolvedActivePanel, mobilePanels], place, { flush: "post" });
  let observer: ResizeObserver | undefined;
  onMounted(() => {
    window.addEventListener("resize", place);
    if (typeof ResizeObserver === "undefined" || !root.value) return;
    observer = new ResizeObserver(() => { if (popover.value) place(); });
    observer.observe(root.value);
  });
  onBeforeUnmount(() => {
    window.removeEventListener("resize", place);
    observer?.disconnect();
  });

  return { popover, anchor };
}
