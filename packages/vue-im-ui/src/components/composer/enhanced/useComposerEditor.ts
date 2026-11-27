import { computed, nextTick, ref, watch, type ComputedRef, type Ref, type WritableComputedRef } from "vue";
import { useMarkdownShortcuts, type MarkdownShortcutKey } from "../../../composables/composer/useMarkdownShortcuts";
import { canFocusFlareModalTarget } from "../../../shared/useModalSurface";
import type ComposerRichMarkdownInput from "../ComposerRichMarkdownInput.vue";
import type { RichHeadingLevel, RichMarkdownFormatState } from "../ComposerRichMarkdownInput.vue";

/** The composer's editor: the plain textarea or the rich input, focus, insertion and formatting. */
export function useComposerEditor(context: {
  root: Ref<HTMLElement | null>;
  value: Ref<string>;
  userText: WritableComputedRef<string>;
  setUserText: (next: string) => void;
  maxLength: () => number | undefined;
  editingBlocked: ComputedRef<boolean>;
  richActive: ComputedRef<boolean>;
  useRichEditor: ComputedRef<boolean>;
  mediaPanelActive: ComputedRef<boolean>;
  mobilePanels: ComputedRef<boolean>;
  inputExpanded: Ref<boolean>;
  setActivePanel: (panel: null) => void;
}) {
  const { root, value, userText, setUserText, editingBlocked, richActive, useRichEditor, mediaPanelActive, mobilePanels, inputExpanded, setActivePanel } = context;
  const richFormatState = ref<RichMarkdownFormatState>({
    inline: { bold: false, strike: false, italic: false, underline: false, code: false },
    headingLevel: null,
  });
  const inputFocused = ref(false);
  const richInputRef = ref<InstanceType<typeof ComposerRichMarkdownInput> | null>(null);
  const plainInputResetKey = ref(0);
  const isMultiline = computed(
    () =>
      inputExpanded.value
      || richActive.value
      || value.value.includes("\n")
      || value.value.length > 56,
  );
  const inputRows = computed(() => ({
    minRows: inputExpanded.value ? 6 : 1,
    maxRows: inputExpanded.value ? 14 : 6,
  }));
  function textarea(): HTMLTextAreaElement | null {
    return root.value?.querySelector(".composer-input textarea") ?? null;
  }

  function touchKeyboard(): boolean {
    return mobilePanels.value || (typeof window !== "undefined" && window.matchMedia("(any-pointer: coarse)").matches);
  }

  function dismissTouchKeyboard(): void {
    if (!touchKeyboard()) return;
    const editor = root.value?.querySelector<HTMLElement>(".composer-input textarea, .composer-rich-markdown-input__editable");
    editor?.blur();
  }

  watch(mediaPanelActive, (open) => {
    if (!open || !touchKeyboard()) return;
    dismissTouchKeyboard();
  });

  function focusInput(): void {
    void nextTick(() => {
      const applyFocus = () => {
        if (!canFocusFlareModalTarget(root.value)) return;
        if (mediaPanelActive.value && touchKeyboard()) return;
        if (useRichEditor.value) {
          richInputRef.value?.focus();
          return;
        }
        textarea()?.focus({ preventScroll: true });
      };
      if (typeof window === "undefined") {
        applyFocus();
        return;
      }
      window.requestAnimationFrame(applyFocus);
    });
  }

  /** 点输入行空白处时把焦点交给内部编辑器；点在编辑器自身上则不介入。 */
  function onInputRowMousedown(event: MouseEvent): void {
    if (editingBlocked.value) return;
    const target = event.target as HTMLElement | null;
    if (!target) return;
    // 点在真正的编辑元素上：交给浏览器原生处理（保住选中与光标定位）
    if (target.closest("textarea, input, [contenteditable='true']")) return;
    // 点在工具栏按钮上：不抢它们的点击
    if (target.closest("button, a, [role='button']")) return;
    event.preventDefault();
    if (mediaPanelActive.value && touchKeyboard()) setActivePanel(null);
    focusInput();
  }

  function insertAtCursor(text: string, focusEditor = !mediaPanelActive.value || !touchKeyboard()): void {
    if (editingBlocked.value) return;
    if (useRichEditor.value) {
      richInputRef.value?.insertAtCursor(text, focusEditor);
      return;
    }
    const node = textarea();
    if (!node) {
      setUserText(`${value.value}${text}`);
      return;
    }
    const start = node.selectionStart ?? value.value.length;
    const end = node.selectionEnd ?? value.value.length;
    const joined = `${value.value.slice(0, start)}${text}${value.value.slice(end)}`;
    const next = context.maxLength() ? joined.slice(0, context.maxLength()) : joined;
    setUserText(next);
    const shouldSwitchToRichEditor = /\[[a-z][a-z0-9_]*\]/.test(next);
    void nextTick(() => {
      if (shouldSwitchToRichEditor) {
        if (focusEditor) richInputRef.value?.focus();
        return;
      }
      const offset = Math.min(start + text.length, next.length);
      if (focusEditor) node.focus();
      node.setSelectionRange(offset, offset);
    });
  }

  function resetInput(nextValue = ""): void {
    const normalized = context.maxLength() ? nextValue.slice(0, context.maxLength()) : nextValue;
    value.value = normalized;
    const applyPlainInputValue = () => {
      const node = textarea();
      if (node && node.value !== normalized) {
        node.value = normalized;
      }
    };
    if (!useRichEditor.value) {
      applyPlainInputValue();
      plainInputResetKey.value += 1;
      void nextTick(applyPlainInputValue);
    }
  }

  // Plain-textarea Markdown shortcuts; the rich editor applies formats itself.
  const markdown = useMarkdownShortcuts({
    value: userText,
    textarea,
    maxLength: context.maxLength,
    blocked: () => editingBlocked.value,
    insertAtCursor,
  });
  function applyFormat(key: MarkdownShortcutKey): void {
    if (editingBlocked.value) return;
    if (richActive.value) {
      richInputRef.value?.applyFormat(key);
      return;
    }
    markdown.apply(key);
  }
  function applyHeadingLevel(level: RichHeadingLevel | null): void {
    if (editingBlocked.value) return;
    if (richActive.value) {
      richInputRef.value?.applyHeadingLevel(level);
      return;
    }
    markdown.applyHeading(level);
  }
  function updateRichFormatState(next: RichMarkdownFormatState): void {
    richFormatState.value = next;
  }
  return {
    richFormatState, inputFocused, richInputRef, plainInputResetKey, isMultiline, inputRows, textarea, touchKeyboard,
    dismissTouchKeyboard, focusInput, onInputRowMousedown, insertAtCursor, resetInput, applyFormat, applyHeadingLevel,
    updateRichFormatState,
  };
}
