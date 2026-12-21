<script setup lang="ts">
import { nextTick, onBeforeUnmount, onMounted, ref, watch } from "vue";
import { captureRichSelection, resolveRichSelection } from "./enhanced/useDraftSelection";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import {
  ZERO_WIDTH_SPACE,
  appendSegment,
  cleanNodeText,
  collectMarksFromNode,
  createFragmentFromText,
  firstInsertedTextNode,
  headingLevelFromDataset,
  isInlineMark,
  marksEqual,
  marksFromDataset,
  normalizeAdjacentMarkdown,
  parseRichText,
  selectedMarkdown,
  selectedPlainText,
  serializeFragment,
  serializeNode,
  sortedMarks,
  type InlineMark,
  type RichHeadingLevel,
  type RichMarkdownFormatKey,
  type RichMarkdownFormatState,
} from "./rich-input/richMarkdownModel";

export type { RichHeadingLevel, RichMarkdownFormatKey, RichMarkdownFormatState } from "./rich-input/richMarkdownModel";

const value = defineModel<string>({ default: "" });

const props = withDefaults(defineProps<{
  disabled?: boolean;
  formattingPreview?: boolean;
  maxLength?: number;
  placeholder?: string;
}>(), {
  disabled: false,
  formattingPreview: true,
  maxLength: undefined,
  placeholder: "",
});

const emit = defineEmits<{
  (event: "focus"): void;
  (event: "blur"): void;
  (event: "keydown", payload: KeyboardEvent): void;
  (event: "format-state-change", payload: RichMarkdownFormatState): void;
}>();
const { t } = useFlareI18nOptional();
const parseOptions = () => ({ preview: props.formattingPreview, t });

const editorRef = ref<HTMLElement | null>(null);
const activeInlineMarks = ref<InlineMark[]>([]);
const activeHeadingLevel = ref<RichHeadingLevel | null>(null);
const stickyInlineMode = ref(false);
const stickyHeadingMode = ref(false);
let savedRange: Range | null = null;
let pendingDirection: boolean | undefined;
function restoreDraftRange(range: Range, backward: boolean) {
  savedRange = range;
  pendingDirection = backward;
  if (document.activeElement === editorRef.value) applyDraftRange();
}
function applyDraftRange() {
  const range = savedRange;
  if (pendingDirection === undefined || !range || !isRangeInsideEditor(range)) return;
  const backward = pendingDirection;
  pendingDirection = undefined;
  if (backward && window.getSelection()?.setBaseAndExtent) {
    window.getSelection()?.setBaseAndExtent(range.endContainer, range.endOffset, range.startContainer, range.startOffset);
  } else restoreRange(range);
}

function formatState(): RichMarkdownFormatState {
  const active = new Set(activeInlineMarks.value);
  return {
    inline: {
      bold: active.has("bold"),
      strike: active.has("strike"),
      italic: active.has("italic"),
      underline: active.has("underline"),
      code: active.has("code"),
    },
    headingLevel: activeHeadingLevel.value,
  };
}

function emitFormatState(): void {
  emit("format-state-change", formatState());
}

function resetActiveFormatState(): void {
  const hadState = activeInlineMarks.value.length > 0 || activeHeadingLevel.value !== null;
  stickyInlineMode.value = false;
  stickyHeadingMode.value = false;
  activeInlineMarks.value = [];
  activeHeadingLevel.value = null;
  if (hadState) emitFormatState();
}

function setActiveInlineMarks(marks: Iterable<InlineMark>): void {
  const next = sortedMarks(marks);
  if (!marksEqual(next, activeInlineMarks.value)) {
    activeInlineMarks.value = next;
    emitFormatState();
  }
}

function setActiveHeadingLevel(level: RichHeadingLevel | null): void {
  if (activeHeadingLevel.value === level) return;
  activeHeadingLevel.value = level;
  emitFormatState();
}

function renderValue(source: string): void {
  const editor = editorRef.value;
  if (!editor) return;
  const active = document.activeElement === editor;
  const segments = parseRichText(source, parseOptions());
  savedRange = null;
  pendingDirection = undefined;
  editor.replaceChildren();
  for (const segment of segments) appendSegment(editor, segment);
  if (active) placeCaretAtEnd();
}

function serializeEditor(): string {
  const editor = editorRef.value;
  return editor ? serializeNode(editor) : value.value;
}

function placeCaretAtEnd(): void {
  const editor = editorRef.value;
  if (!editor || typeof window === "undefined") return;
  const selection = window.getSelection();
  const range = document.createRange();
  range.selectNodeContents(editor);
  range.collapse(false);
  selection?.removeAllRanges();
  selection?.addRange(range);
  rememberSelection();
}

function focus(): void {
  void nextTick(() => {
    const run = () => {
      editorRef.value?.focus({ preventScroll: true });
      placeCaretAtEnd();
    };
    if (typeof window === "undefined") run();
    else window.requestAnimationFrame(run);
  });
}

function selectedRange(): Range | null {
  const range = currentSelectedRange();
  return range ? range.cloneRange() : null;
}

function currentSelectedRange(): Range | null {
  const editor = editorRef.value;
  if (!editor || typeof window === "undefined") return null;
  const selection = window.getSelection();
  if (!selection || selection.rangeCount === 0) return null;
  const range = selection.getRangeAt(0);
  if (!isRangeInsideEditor(range)) return null;
  return range;
}

function isRangeInsideEditor(range: Range): boolean {
  const editor = editorRef.value;
  if (!editor) return false;
  return range.commonAncestorContainer === editor || editor.contains(range.commonAncestorContainer);
}

function rememberSelection(): void {
  const range = currentSelectedRange();
  if (range) savedRange = range.cloneRange();
}

function restoreRange(range: Range): void {
  if (!isRangeInsideEditor(range)) return;
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(range.cloneRange());
  rememberSelection();
}

function styledAncestor(node: Node | null): HTMLElement | null {
  const editor = editorRef.value;
  let current: Node | null = node;
  while (current && current !== editor) {
    if (current instanceof HTMLElement && current.dataset.marks) return current;
    current = current.parentNode;
  }
  return null;
}

function headingAncestor(node: Node | null): HTMLElement | null {
  const editor = editorRef.value;
  let current: Node | null = node;
  while (current && current !== editor) {
    if (current instanceof HTMLElement && current.dataset.headingLevel) return current;
    current = current.parentNode;
  }
  return null;
}

function isHeadingElement(node: Node | null): node is HTMLElement {
  return node instanceof HTMLElement && Boolean(node.dataset.headingLevel);
}

function previousMeaningfulSibling(node: Node | null): Node | null {
  let current = node;
  while (current && current.nodeType === Node.TEXT_NODE && !cleanNodeText(current)) {
    current = current.previousSibling;
  }
  return current;
}

function headingElementForRange(range: Range): HTMLElement | null {
  const ancestor = headingAncestor(range.startContainer);
  if (ancestor) return ancestor;
  if (range.startContainer instanceof HTMLElement && range.startOffset > 0) {
    const previous = previousMeaningfulSibling(range.startContainer.childNodes.item(range.startOffset - 1));
    if (isHeadingElement(previous)) return previous;
  }
  return null;
}

function formattedTextAncestor(node: Node | null): HTMLElement | null {
  return headingAncestor(node) ?? styledAncestor(node);
}

function marksForRange(range: Range): InlineMark[] {
  const node = range.startContainer;
  return marksFromDataset(formattedTextAncestor(node)?.dataset.marks);
}

function lineTextBeforeRange(range: Range): string {
  const editor = editorRef.value;
  if (!editor) return "";
  const before = document.createRange();
  before.selectNodeContents(editor);
  before.setEnd(range.startContainer, range.startOffset);
  const text = serializeFragment(before.cloneContents());
  return text.slice(text.lastIndexOf("\n") + 1);
}

function headingLevelForRange(range: Range): RichHeadingLevel | null {
  const ancestorLevel = headingLevelFromDataset(headingAncestor(range.startContainer)?.dataset.headingLevel);
  if (ancestorLevel) return ancestorLevel;
  const line = lineTextBeforeRange(range);
  const match = /(?:^|\n)(#{1,6})\s/.exec(line);
  return match ? (match[1].length as RichHeadingLevel) : null;
}

function caretBoundaryAfter(node: Node): Text {
  const next = node.nextSibling;
  if (next?.nodeType === Node.TEXT_NODE && !cleanNodeText(next)) {
    const text = next as Text;
    if (!text.data.includes(ZERO_WIDTH_SPACE)) text.data = ZERO_WIDTH_SPACE;
    return text;
  }
  const boundary = document.createTextNode(ZERO_WIDTH_SPACE);
  node.parentNode?.insertBefore(boundary, node.nextSibling);
  return boundary;
}

function moveCaretAfterAncestorIfMarksDiffer(marks: InlineMark[], sourceRange: Range | null): boolean {
  const range = sourceRange ?? currentSelectedRange();
  if (!range || !range.collapsed) return false;
  const ancestor = formattedTextAncestor(range.startContainer);
  if (!ancestor) return false;
  const current = marksFromDataset(ancestor.dataset.marks);
  if (marksEqual(current, marks)) return false;
  const boundary = caretBoundaryAfter(ancestor);
  const next = document.createRange();
  next.setStart(boundary, boundary.data.length);
  next.collapse(true);
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(next);
  rememberSelection();
  return true;
}

function moveCaretAfterHeadingIfLevelDiffers(level: RichHeadingLevel | null, range: Range | null): void {
  if (!range || !range.collapsed) return;
  const ancestor = headingElementForRange(range);
  if (!ancestor) return;
  const current = headingLevelFromDataset(ancestor.dataset.headingLevel);
  if (current === level) return;
  const boundary = ancestor.nextSibling?.nodeName === "BR"
    ? ancestor.nextSibling
    : document.createElement("br");
  if (!boundary.parentNode) ancestor.after(boundary);
  const next = document.createRange();
  next.setStartAfter(boundary);
  next.collapse(true);
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(next);
  rememberSelection();
}

function syncFormatStateFromSelection(): void {
  const range = currentSelectedRange();
  if (!range) return;
  if (!range.collapsed) {
    stickyInlineMode.value = false;
    stickyHeadingMode.value = false;
    setActiveInlineMarks(marksForRange(range));
    setActiveHeadingLevel(headingLevelForRange(range));
    return;
  }
  if (!stickyInlineMode.value) setActiveInlineMarks(marksForRange(range));
  if (!stickyHeadingMode.value) setActiveHeadingLevel(headingLevelForRange(range));
}

function fallbackEndRange(): Range | null {
  const editor = editorRef.value;
  if (!editor) return null;
  const range = document.createRange();
  range.selectNodeContents(editor);
  range.collapse(false);
  return range;
}

function commandRange(): Range | null {
  const current = selectedRange();
  if (current) return current;
  if (savedRange && isRangeInsideEditor(savedRange)) return savedRange.cloneRange();
  return fallbackEndRange();
}

function selectedInlineMarks(range: Range): InlineMark[] {
  const marks = new Set<InlineMark>([...activeInlineMarks.value, ...marksForRange(range)]);
  collectMarksFromNode(range.cloneContents(), marks);
  return sortedMarks(marks);
}

function replaceRangeWithMarkdown(range: Range, markdown: string, selectFirstText = false, focusEditor = true): void {
  const editor = editorRef.value;
  if (!editor || !markdown) return;
  if (focusEditor) editor.focus({ preventScroll: true });
  const startMarker = document.createTextNode(ZERO_WIDTH_SPACE);
  const endMarker = document.createTextNode(ZERO_WIDTH_SPACE);
  const fragment = createFragmentFromText(markdown, parseOptions());
  const container = document.createDocumentFragment();
  container.append(startMarker, fragment, endMarker);
  range.deleteContents();
  range.insertNode(container);

  const nextRange = document.createRange();
  const selectedTextNode = selectFirstText ? firstInsertedTextNode(startMarker, endMarker) : null;
  if (selectedTextNode) {
    nextRange.setStart(selectedTextNode, 0);
    nextRange.setEnd(selectedTextNode, selectedTextNode.textContent?.length ?? 0);
  } else {
    nextRange.setStartBefore(endMarker);
    nextRange.collapse(true);
  }
  if (focusEditor) {
    const selection = window.getSelection();
    selection?.removeAllRanges();
    selection?.addRange(nextRange);
  }
  startMarker.remove();
  endMarker.remove();
  savedRange = nextRange.cloneRange();
  commitFromEditor();
}

function createFormattedTextElement(
  text: string,
  marks: readonly InlineMark[],
  headingLevel: RichHeadingLevel | null,
): HTMLElement {
  const tokenEl = document.createElement("span");
  tokenEl.className = "composer-md-token composer-md-token--styled";
  const normalizedMarks = sortedMarks(marks);
  if (normalizedMarks.length) {
    tokenEl.dataset.marks = normalizedMarks.join(",");
    for (const mark of normalizedMarks) tokenEl.classList.add(`composer-md-token--${mark}`);
  }
  if (headingLevel) {
    tokenEl.dataset.headingLevel = String(headingLevel);
    tokenEl.classList.add("composer-md-token--heading", `composer-md-token--heading-${headingLevel}`);
  }
  tokenEl.textContent = text;
  return tokenEl;
}

function isSameFormattedTextElement(
  node: HTMLElement | null,
  marks: readonly InlineMark[],
  headingLevel: RichHeadingLevel | null,
): node is HTMLElement {
  if (!node) return false;
  return marksEqual(marksFromDataset(node.dataset.marks), sortedMarks(marks))
    && headingLevelFromDataset(node.dataset.headingLevel) === headingLevel;
}

function fullySelectedFormattedAncestor(range: Range): HTMLElement | null {
  if (range.collapsed) return null;
  const startAncestor = formattedTextAncestor(range.startContainer);
  const endAncestor = formattedTextAncestor(range.endContainer);
  if (!startAncestor || startAncestor !== endAncestor) return null;
  const selected = selectedPlainText(range);
  return selected && selected === cleanNodeText(startAncestor) ? startAncestor : null;
}

function placeCaretAfterNode(node: Node): void {
  const nextRange = document.createRange();
  nextRange.setStartAfter(node);
  nextRange.collapse(true);
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(nextRange);
  rememberSelection();
}

function placeCaretAtTextEnd(node: Node): void {
  const nextRange = document.createRange();
  nextRange.selectNodeContents(node);
  nextRange.collapse(false);
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(nextRange);
  rememberSelection();
}

function selectNodeText(node: Node): void {
  const nextRange = document.createRange();
  nextRange.selectNodeContents(node);
  const selection = window.getSelection();
  selection?.removeAllRanges();
  selection?.addRange(nextRange);
  rememberSelection();
}

function replaceRangeWithFormattedText(
  range: Range,
  text: string,
  marks: readonly InlineMark[],
  headingLevel: RichHeadingLevel | null,
  selectInserted = false,
): void {
  const editor = editorRef.value;
  if (!editor || !text) return;
  editor.focus({ preventScroll: true });
  const ancestor = range.collapsed ? formattedTextAncestor(range.startContainer) : null;
  if (isSameFormattedTextElement(ancestor, marks, headingLevel)) {
    const textNode = document.createTextNode(text);
    range.insertNode(textNode);
    placeCaretAfterNode(textNode);
    commitFromEditor();
    return;
  }

  const tokenEl = createFormattedTextElement(text, marks, headingLevel);
  const replacementRange = range.cloneRange();
  const selectedAncestor = fullySelectedFormattedAncestor(range);
  if (selectedAncestor) replacementRange.selectNode(selectedAncestor);
  replacementRange.deleteContents();
  replacementRange.insertNode(tokenEl);
  if (selectInserted) selectNodeText(tokenEl);
  else placeCaretAtTextEnd(tokenEl);
  commitFromEditor();
}

function commitFromEditor(next = normalizeAdjacentMarkdown(serializeEditor())): void {
  if (props.maxLength && next.length > props.maxLength) {
    value.value = next.slice(0, props.maxLength);
    renderValue(value.value);
    return;
  }
  value.value = next;
  if (!next) resetActiveFormatState();
}

function insertAtCursor(text: string, focusEditor = true): void {
  if (props.disabled || !text) return;
  const editor = editorRef.value;
  if (!editor) {
    value.value = props.maxLength ? `${value.value}${text}`.slice(0, props.maxLength) : `${value.value}${text}`;
    return;
  }
  const range = !focusEditor && savedRange && isRangeInsideEditor(savedRange)
    ? savedRange.cloneRange()
    : commandRange();
  if (!range) return;
  replaceRangeWithMarkdown(range, text, false, focusEditor);
}

function linesWithPrefix(text: string, prefix: (index: number) => string, fallback: string): string {
  const source = text || fallback;
  return source.split("\n").map((line, index) => `${prefix(index)}${line || fallback}`).join("\n");
}

function toggleInlineMark(mark: InlineMark, range: Range, selected: string): void {
  const hasSelection = selected.trim().length > 0;
  const current = hasSelection
    ? selectedInlineMarks(range)
    : (stickyInlineMode.value ? activeInlineMarks.value : marksForRange(range));
  const next = current.includes(mark)
    ? current.filter((item) => item !== mark)
    : [...current, mark];
  const sorted = sortedMarks(next);
  if (!hasSelection) {
    stickyInlineMode.value = true;
    setActiveInlineMarks(sorted);
    editorRef.value?.focus({ preventScroll: true });
    if (!moveCaretAfterAncestorIfMarksDiffer(sorted, range)) restoreRange(range);
    return;
  }
  stickyInlineMode.value = false;
  replaceRangeWithFormattedText(range, selectedPlainText(range), sorted, headingLevelForRange(range), true);
  setActiveInlineMarks(sorted);
}

function applyFormat(key: RichMarkdownFormatKey): void {
  if (props.disabled) return;
  const range = commandRange();
  if (!range) return;
  const selected = selectedMarkdown(range);
  const selectedText = selectedPlainText(range);
  const hasSelection = selected.trim().length > 0;
  const wrap = (before: string, after = before, fallback = "") => {
    stickyInlineMode.value = false;
    setActiveInlineMarks([]);
    replaceRangeWithMarkdown(range, `${before}${hasSelection ? selected : fallback}${after}`, !hasSelection);
  };

  if (isInlineMark(key)) toggleInlineMark(key, range, selected);
  else if (key === "link") replaceRangeWithMarkdown(range, `[${hasSelection ? selectedText : t("composer.sample.link")}](https://)`, !hasSelection);
  else if (key === "image") replaceRangeWithMarkdown(range, `![${hasSelection ? selectedText : t("composer.sample.image")}](https://)`, !hasSelection);
  else if (key === "ordered") replaceRangeWithMarkdown(range, linesWithPrefix(selectedText, (index) => `${index + 1}. `, t("composer.sample.listItem")), !hasSelection);
  else if (key === "bullet") replaceRangeWithMarkdown(range, linesWithPrefix(selectedText, () => "- ", t("composer.sample.listItem")), !hasSelection);
  else if (key === "quote") replaceRangeWithMarkdown(range, linesWithPrefix(selectedText, () => "> ", t("composer.sample.quote")), !hasSelection);
  else if (key === "codeBlock") replaceRangeWithMarkdown(range, `\n\`\`\`\n${hasSelection ? selectedText : t("composer.sample.code")}\n\`\`\`\n`, !hasSelection);
  else if (key === "divider") replaceRangeWithMarkdown(range, "\n---\n");
  else wrap("", "");
}

function applyHeadingLevel(level: RichHeadingLevel | null): void {
  if (props.disabled) return;
  const range = commandRange();
  if (!range) return;
  const selected = selectedMarkdown(range);
  const hasSelection = selected.trim().length > 0;
  if (!hasSelection) {
    stickyHeadingMode.value = true;
    setActiveHeadingLevel(level);
    editorRef.value?.focus({ preventScroll: true });
    moveCaretAfterHeadingIfLevelDiffers(level, range);
    return;
  }
  stickyHeadingMode.value = false;
  replaceRangeWithFormattedText(range, selectedPlainText(range), selectedInlineMarks(range), level, true);
  setActiveHeadingLevel(level);
}

function insertActiveText(data: string): void {
  const range = commandRange();
  if (!range) return;
  replaceRangeWithFormattedText(range, data, activeInlineMarks.value, activeHeadingLevel.value);
}

function insertPlainTextOutsideFormattedNode(range: Range, text: string): boolean {
  if (!range.collapsed) return false;
  const ancestor = formattedTextAncestor(range.startContainer);
  if (!ancestor) return false;
  const boundary = headingLevelFromDataset(ancestor.dataset.headingLevel)
    ? (ancestor.nextSibling?.nodeName === "BR" ? ancestor.nextSibling : document.createElement("br"))
    : null;
  if (boundary && !boundary.parentNode) ancestor.after(boundary);
  const textNode = document.createTextNode(text);
  (boundary ?? ancestor).after(textNode);
  placeCaretAfterNode(textNode);
  stickyInlineMode.value = false;
  stickyHeadingMode.value = false;
  setActiveInlineMarks([]);
  setActiveHeadingLevel(null);
  commitFromEditor();
  return true;
}

function insertPlainTextAtRange(range: Range, text: string): void {
  const textNode = document.createTextNode(text);
  range.deleteContents();
  range.insertNode(textNode);
  placeCaretAfterNode(textNode);
  stickyInlineMode.value = false;
  stickyHeadingMode.value = false;
  setActiveInlineMarks([]);
  setActiveHeadingLevel(null);
  commitFromEditor();
}

let composition: { text: string; selection?: ReturnType<typeof captureRichSelection> } | undefined;
function onCompositionStart(): void {
  const editor = editorRef.value;
  const range = currentSelectedRange();
  composition = { text: value.value,
    selection: editor && range ? captureRichSelection(editor, range, value.value) : undefined };
}
function onCompositionEnd(event: CompositionEvent): void {
  const draft = composition;
  composition = undefined;
  const editor = editorRef.value;
  if (!draft || !editor) return;
  const next = normalizeAdjacentMarkdown(serializeEditor());
  if (event.data === "" || (props.maxLength !== undefined && next.length > props.maxLength) || draft.text !== value.value) {
    // Reject the entire replacement. Truncating the linearized document would
    // remove the suffix and can split a formatting or emoji token.
    if (next !== value.value) renderValue(value.value);
    if (draft.selection && draft.text === value.value) {
      const range = resolveRichSelection(editor, draft.selection);
      if (range) restoreDraftRange(range, draft.selection.backward);
    }
    return;
  }
  commitFromEditor(next);
  rememberSelection();
}

function onBeforeInput(event: InputEvent): void {
  if (props.disabled || composition || event.isComposing) return;
  if (event.inputType !== "insertText" || !event.data) return;
  if (!activeInlineMarks.value.length && !activeHeadingLevel.value) {
    const range = commandRange();
    if (!range) return;
    if (insertPlainTextOutsideFormattedNode(range, event.data)) {
      event.preventDefault();
      return;
    }
    if (stickyInlineMode.value || stickyHeadingMode.value) {
      event.preventDefault();
      insertPlainTextAtRange(range, event.data);
      return;
    }
    return;
  }
  event.preventDefault();
  insertActiveText(event.data);
}

function onInput(): void {
  if (composition) return;
  commitFromEditor();
  rememberSelection();
}

function onPaste(event: ClipboardEvent): void {
  const text = event.clipboardData?.getData("text/plain") ?? "";
  if (!text) return;
  event.preventDefault();
  insertAtCursor(text);
}

function onEditorFocus(): void {
  applyDraftRange();
  rememberSelection();
  emit("focus");
}

function onEditorBlur(): void {
  rememberSelection();
  emit("blur");
}

function onEditorKeyup(): void {
  rememberSelection();
  syncFormatStateFromSelection();
}

watch(
  () => value.value,
  (next) => {
    if (!next) resetActiveFormatState();
    if (serializeEditor() === next) return;
    renderValue(next);
  },
);

function onSelectionChange(): void {
  rememberSelection();
  syncFormatStateFromSelection();
}

onMounted(() => {
  renderValue(value.value);
  document.addEventListener("selectionchange", onSelectionChange);
});

onBeforeUnmount(() => {
  document.removeEventListener("selectionchange", onSelectionChange);
});

defineExpose({
  selection: commandRange,
  serialize: serializeEditor,
  restore: restoreDraftRange,
  applyFormat,
  applyHeadingLevel,
  focus,
  insertAtCursor,
});
</script>

<template>
  <div class="composer-rich-markdown-input">
    <div
      ref="editorRef"
      class="composer-rich-markdown-input__editable"
      :class="{ 'composer-rich-markdown-input__editable--disabled': disabled }"
      role="textbox"
      aria-multiline="true"
      :aria-label="placeholder || undefined"
      :aria-disabled="disabled"
      :contenteditable="disabled ? 'false' : 'true'"
      :data-placeholder="placeholder"
      spellcheck="false"
      autocorrect="off"
      autocapitalize="off"
      inputmode="text"
      @compositionstart="onCompositionStart"
      @compositionend="onCompositionEnd"
      @beforeinput="onBeforeInput"
      @input="onInput"
      @paste="onPaste"
      @focus="onEditorFocus"
      @blur="onEditorBlur"
      @mouseup="rememberSelection"
      @keyup="onEditorKeyup"
      @keydown="emit('keydown', $event)"
    />
  </div>
</template>
