import type { ComputedRef, Ref } from "vue";
import { resolveFormKeyboardIntent } from "../../../shared/contracts/form-behavior";
import type FlareMentionPicker from "../FlareMentionPicker.vue";
import type { ComposerPanel } from "./useComposerPanels";

/** The composer's send path and editor keys: Enter sends through the shared form contract, Escape steps back. */
export function useComposerKeyboard(
  props: {
    readonly maxLength?: number;
    readonly editing: boolean;
  },
  context: {
    root: Ref<HTMLElement | null>;
    value: Ref<string>;
    canSend: ComputedRef<boolean>;
    useRichEditor: ComputedRef<boolean>;
    mediaPanelActive: ComputedRef<boolean>;
    inputExpanded: Ref<boolean>;
    resolvedActivePanel: ComputedRef<ComposerPanel>;
    setActivePanel: (panel: null) => void;
    showReply: ComputedRef<boolean>;
    plainInputResetKey: Ref<number>;
    textarea: () => HTMLTextAreaElement | null;
    touchKeyboard: () => boolean;
    focusInput: () => void;
    closeMention: () => void;
    mentionMenuOpen: Ref<boolean>;
    typedMentionContext: Ref<{ prefix: string; suffix: string } | null>;
    mentionPickerRef: Ref<InstanceType<typeof FlareMentionPicker> | null>;
    onSend: (text: string) => void;
    onClearEdit: () => void;
    onClearReply: () => void;
  },
) {
  const {
    root, value, canSend, useRichEditor, mediaPanelActive, inputExpanded, resolvedActivePanel, setActivePanel, showReply,
    plainInputResetKey, textarea, touchKeyboard, focusInput, closeMention, mentionMenuOpen, typedMentionContext, mentionPickerRef,
  } = context;

  function submit(): void {
    if (!useRichEditor.value) {
      const node = textarea();
      // Textareas display CRLF as LF. An untouched source keeps its original line endings.
      if (node && node.value !== (props.editing ? value.value.replace(/\r\n?/g, "\n") : value.value)) {
        value.value = props.maxLength ? node.value.slice(0, props.maxLength) : node.value;
      }
    }
    if (!canSend.value) return;
    const submittedText = value.value;
    const keepKeyboardClosed = mediaPanelActive.value && touchKeyboard();
    inputExpanded.value = false;
    closeMention();
    setActivePanel(null);
    context.onSend(submittedText);
    // The host ends an edit only after acceptance, keeping a rejected save available for retry.
    if (!props.editing) {
      value.value = "";
      if (!useRichEditor.value) plainInputResetKey.value += 1;
    }
    if (!keepKeyboardClosed) focusInput();
  }

  function handleKeydown(event: KeyboardEvent): void {
    // The composer asks the shared contract rather than re-deciding: keyCode 229
    // is the legacy IME signal some Android / Windows keyboards still send without
    // setting `isComposing`.
    const composing = event.isComposing || event.keyCode === 229;
    if (resolveFormKeyboardIntent({ key: event.key, composing }) === "none" && composing) return;
    if (mentionMenuOpen.value && typedMentionContext.value) {
      mentionPickerRef.value?.onKeydown(event);
      if (event.defaultPrevented) return;
    }
    if (event.key === "Escape" && resolvedActivePanel.value) {
      event.preventDefault();
      setActivePanel(null);
      focusInput();
      return;
    }
    if (event.key === "Escape" && props.editing) {
      event.preventDefault();
      context.onClearEdit();
      focusInput();
      return;
    }
    if (event.key === "Escape" && showReply.value) {
      event.preventDefault();
      context.onClearReply();
      focusInput();
      return;
    }
    if (event.key === "Escape") {
      if (useRichEditor.value) {
        root.value?.querySelector<HTMLElement>(".composer-rich-markdown-input__editable")?.blur();
      } else {
        textarea()?.blur();
      }
      return;
    }
    if (event.shiftKey || event.altKey) return;
    if (resolveFormKeyboardIntent({ key: event.key, composing, submitOnEnter: true }) !== "submit") return;
    event.preventDefault();
    submit();
  }

  return { submit, handleKeydown };
}
