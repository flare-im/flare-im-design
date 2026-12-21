import { nextTick, onBeforeUnmount, watch, type Ref } from "vue";
import type { FlareDraftSelections } from "../../../shared/contracts";

type Saved = FlareDraftSelections extends Map<string, infer Value> ? Value : never;
function nodePath(editor: Node, node: Node) {
  const path: number[] = [];
  while (node !== editor && node.parentNode) {
    path.unshift(Array.prototype.indexOf.call(node.parentNode.childNodes, node));
    node = node.parentNode;
  }
  return path;
}

export function captureRichSelection(editor: HTMLElement, range: Range, text: string): Saved {
  const sel = editor.ownerDocument.getSelection();
  return { text, start: range.startOffset, end: range.endOffset,
    backward: sel?.anchorNode === range.endContainer && sel.anchorOffset === range.endOffset,
    paths: [nodePath(editor, range.startContainer), nodePath(editor, range.endContainer)] };
}

export function resolveRichSelection(editor: HTMLElement, saved: Saved): Range | undefined {
  if (!saved.paths) return;
  const [start, end] = saved.paths.map(path =>
    path.reduce<Node | undefined>((node, i) => node?.childNodes[i], editor));
  const length = (node: Node) => node.nodeType === Node.TEXT_NODE ? (node.textContent ?? "").length : node.childNodes.length;
  if (!start || !end || saved.start > length(start) || saved.end > length(end)) return;
  const range = document.createRange();
  range.setStart(start, saved.start);
  range.setEnd(end, saved.end);
  return range;
}

export function useDraftSelection(
  props: { conversationKey?: string; draftSelections?: FlareDraftSelections; editing?: boolean },
  value: Ref<string>,
  textarea: () => HTMLTextAreaElement | null,
  rich: Ref<{ serialize(): string; selection(): Range | null; restore(range: Range, backward: boolean): void } | null>,
  root: Ref<HTMLElement | null>,
) {
  const editable = () => root.value?.querySelector<HTMLElement>(".composer-rich-markdown-input__editable");
  function read(): Saved | undefined {
    const plain = textarea();
    if (plain) return { text: plain.value, start: plain.selectionStart, end: plain.selectionEnd,
      backward: plain.selectionDirection === "backward" };
    const range = rich.value?.selection();
    const editor = editable();
    if (!editor || !range) return;
    return captureRichSelection(editor, range, rich.value!.serialize());
  }
  function save(key?: string, cache?: FlareDraftSelections) {
    if (!key || !cache || props.editing) return;
    cache.delete(key);
    const saved = read();
    if (!saved?.text) return;
    if (cache.size >= 64) cache.delete(cache.keys().next().value!);
    cache.set(key, saved);
  }
  function restore(saved?: Saved) {
    if (props.editing) return;
    const plain = textarea();
    if (plain) {
      const end = plain.value.length;
      if (saved && !saved.paths && saved.text === plain.value && saved.start >= 0 && saved.start <= saved.end && saved.end <= end) {
        plain.setSelectionRange(saved.start, saved.end, saved.backward ? "backward" : "forward");
      } else plain.setSelectionRange(end, end);
      return;
    }
    const editor = editable();
    if (!editor || !rich.value) return;
    const previous = saved && saved.text === value.value && resolveRichSelection(editor, saved);
    if (previous && saved) {
      rich.value.restore(previous, saved.backward);
      return;
    }
    const range = document.createRange();
    range.selectNodeContents(editor);
    range.collapse(false);
    rich.value.restore(range, false);
  }
  watch([() => props.conversationKey, () => props.draftSelections], ([key, cache], previous) => {
    if (previous) save(previous[0], previous[1]);
    if (cache && key) void nextTick(() => {
      if (props.conversationKey === key && props.draftSelections === cache) restore(cache.get(key));
    });
  }, { immediate: true });
  onBeforeUnmount(() => save(props.conversationKey, props.draftSelections));
}
