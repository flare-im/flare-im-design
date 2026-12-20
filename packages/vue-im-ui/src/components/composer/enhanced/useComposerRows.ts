import { onBeforeUnmount, onMounted, ref, watch, type Ref } from "vue";

/**
 * P6-1: the wide composer is one row (input, then the buttons) until the text no longer fits beside the
 * buttons on one line, or holds a line break; then the input takes the full width on top and the buttons
 * go below it. `textWidth` already includes the one-row input's own padding.
 */
export function composerNeedsTwoRows(input: {
  textWidth: number;
  containerWidth: number;
  buttonAreaWidth: number;
  hasLineBreak: boolean;
}): boolean {
  return input.hasLineBreak || input.textWidth > input.containerWidth - input.buttonAreaWidth;
}

/**
 * Measures the draft at the editor's own font in a hidden one-line copy (`.composer-row-measure`, styled in
 * composer-studio.css) and decides the rows. Only classes change, never the editor element, so focus, the
 * selection, an IME composition and the draft all stay where they are. A narrow composer always has the
 * buttons on their own row, so there the answer only says whether the text wraps.
 */
export function useComposerRows(context: {
  root: Ref<HTMLElement | null>;
  measure: Ref<HTMLElement | null>;
  value: Ref<string>;
  isWide: Ref<boolean>;
  /** Anything else that changes the layout being measured: tools, rich mode, an enlarged input. */
  layoutKey: () => unknown;
}) {
  const { root, measure, value, isWide } = context;
  const twoRows = ref(false);

  function buttonAreaWidth(toolbar: Element | null): number {
    if (!toolbar || !isWide.value) return 0;
    const widths = Array.from(toolbar.children, (child) => (child as HTMLElement).getBoundingClientRect().width).filter((width) => width > 0);
    const gap = Number.parseFloat(getComputedStyle(toolbar).columnGap) || 0;
    return widths.reduce((sum, width) => sum + width, 0) + gap * Math.max(0, widths.length - 1);
  }

  function update(): void {
    const element = root.value;
    const mirror = measure.value;
    const area = element?.querySelector(".composer-editor-area");
    if (!element || !mirror || !area) return;
    const hasLineBreak = value.value.includes("\n");
    const containerWidth = area.getBoundingClientRect().width;
    // 0 is "not laid out yet" (hidden tab, before paint): keep the last answer rather than guess.
    if (containerWidth === 0 && !hasLineBreak) return;
    const rich = element.querySelector(".composer-rich-markdown-input__editable");
    if (rich) mirror.replaceChildren(...Array.from(rich.childNodes, (node) => node.cloneNode(true)));
    else mirror.textContent = value.value;
    const editor = element.querySelector<HTMLElement>(".composer-input textarea, .composer-rich-markdown-input__editable");
    // The editor keeps a stable scrollbar gutter; text wraps before it.
    const gutter = editor ? Math.max(0, editor.offsetWidth - editor.clientWidth) : 0;
    const mirrorRectWidth = mirror.getBoundingClientRect().width;
    // Tolerate 1px subpixel rounding (e.g. WebKitGTK max-content widths on CJK text) so short drafts stay on one row.
    const mirrorClipped = mirror.scrollWidth - mirror.clientWidth > 1;
    twoRows.value = mirrorClipped || composerNeedsTwoRows({
      textWidth: Math.ceil(mirrorRectWidth) + gutter,
      containerWidth,
      buttonAreaWidth: Math.ceil(buttonAreaWidth(element.querySelector(".composer-toolbar"))),
      hasLineBreak,
    });
  }

  watch(() => [value.value, isWide.value, context.layoutKey()], update, { flush: "post" });
  let observer: ResizeObserver | undefined;
  onMounted(() => {
    update();
    if (typeof ResizeObserver === "undefined" || !root.value) return;
    observer = new ResizeObserver(update);
    observer.observe(root.value);
  });
  onBeforeUnmount(() => observer?.disconnect());

  return { twoRows };
}
