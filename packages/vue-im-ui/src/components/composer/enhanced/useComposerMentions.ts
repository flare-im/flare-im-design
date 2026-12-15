import { computed, nextTick, ref, shallowRef, watch, type ComputedRef, type Ref } from "vue";
import type { FlareMentionCandidate } from "../../../shared/contracts/directory";
import type { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import type { FlareComposerMentionCandidate } from "../EnhancedComposer.vue";
import type FlareMentionPicker from "../FlareMentionPicker.vue";

/** A keystroke, IME commit or paste ending with @ at a word boundary, never a restored draft or replacement. */
function typedMentionIndex(next: string, previous: string): number {
  const inserted = next.length - previous.length;
  if (inserted < 1) return -1;
  let start = 0;
  while (start < previous.length && next[start] === previous[start]) start += 1;
  if (next.slice(start + inserted) !== previous.slice(start)) return -1;
  const index = start + inserted - 1;
  return next[index] === "@" && (index === 0 || /\s/.test(next[index - 1])) ? index : -1;
}

// An inline emoji makes even a plain draft contenteditable. Save its trigger before search takes the selection.
function richMentionTrigger(root: HTMLElement | null): Range | undefined {
  const selection = root?.ownerDocument.getSelection();
  if (!selection?.rangeCount) return;
  const trigger = selection.getRangeAt(0).cloneRange();
  const { startContainer: node, startOffset: offset } = trigger;
  if (!trigger.collapsed || !root?.contains(node) || !(node instanceof Text) || node.data[offset - 1] !== "@") return;
  trigger.setStart(node, offset - 1);
  return trigger;
}

/** The composer's mentions: the roster is the host's; the picker filters and the composer inserts. */
export function useComposerMentions(
  props: { readonly mentionCandidates: FlareComposerMentionCandidate[]; conversationKey?: string;
    capabilities?: { mentionEveryone?: boolean }; editing?: boolean },
  context: {
    t: ReturnType<typeof useFlareI18n>["t"];
    root: Ref<HTMLElement | null>;
    value: Ref<string>;
    userEditPending: () => boolean;
    useRichEditor: ComputedRef<boolean>;
    mobilePanels: ComputedRef<boolean>;
    editingBlocked: ComputedRef<boolean>;
    mentionToolAvailable: ComputedRef<boolean>;
    mentionMenuOpen: Ref<boolean>;
    voicePanelOpen: Ref<boolean>;
    setActivePanel: (panel: null) => void;
    cancelVoiceRecording: () => void;
    textarea: () => HTMLTextAreaElement | null;
    touchKeyboard: () => boolean;
    dismissTouchKeyboard: () => void;
    focusInput: () => void;
    insertAtCursor: (text: string, focusEditor?: boolean) => void;
  },
) {
  const {
    t, root, value, useRichEditor, editingBlocked, mentionToolAvailable, mentionMenuOpen, voicePanelOpen, setActivePanel,
    cancelVoiceRecording, textarea, touchKeyboard, dismissTouchKeyboard, focusInput, insertAtCursor,
  } = context;
  const mentionPickerRef = ref<InstanceType<typeof FlareMentionPicker> | null>(null);
  const typedMentionContext = shallowRef<{ prefix: string; suffix: string; trigger?: Range } | null>(null);
  function closeMention(): void {
    mentionMenuOpen.value = false;
    typedMentionContext.value = null;
  }
  const pickerCandidates = computed<FlareMentionCandidate[]>(() => {
    const seen = new Set<string>();
    return props.mentionCandidates
      .map((candidate) => ({
        id: candidate.userId.trim(),
        name: candidate.label?.trim() || candidate.userId.trim(),
        avatarUrl: candidate.avatarUrl?.trim() || undefined,
      }))
      // The whole roster: the picker filters by name and scrolls, so no member is out of reach.
      .filter((candidate) => {
        if (!candidate.id || seen.has(candidate.id)) return false;
        seen.add(candidate.id);
        return true;
      });
  });

  function openMentionPicker(): void {
    if (editingBlocked.value || !mentionToolAvailable.value) return;
    setActivePanel(null);
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    typedMentionContext.value = null;
    mentionMenuOpen.value = !mentionMenuOpen.value;
    if (touchKeyboard()) dismissTouchKeyboard();
    else if (mentionMenuOpen.value) void nextTick(() => root.value?.querySelector<HTMLInputElement>(".flare-mention__search")?.focus());
    else focusInput();
  }

  const typedMentionQuery = computed(() => {
    const context = typedMentionContext.value;
    if (!context || !value.value.startsWith(context.prefix) || !value.value.endsWith(context.suffix)) return undefined;
    const end = value.value.length - context.suffix.length;
    const query = value.value.slice(context.prefix.length, end);
    return end >= context.prefix.length && !query.includes("\n") && query.length <= 40 ? query : undefined;
  });

  // Typing "@" at the start of a word opens the member picker when the host provides a roster
  // (a group). An "@" inside a word, such as an email address, stays plain text.
  watch(value, (next, previous = "") => {
    if (typedMentionContext.value && typedMentionQuery.value === undefined) {
      closeMention();
      return;
    }
    if (!context.userEditPending() || editingBlocked.value || mentionMenuOpen.value) return;
    if (useRichEditor.value && !context.mobilePanels.value) return;
    // 名册还没到 → 这次不弹(下次输入会再试);这个会话根本不支持 @ → 永远不弹。
    if ((!pickerCandidates.value.length && props.capabilities?.mentionEveryone !== true) || !mentionToolAvailable.value) return;
    const index = typedMentionIndex(next, previous);
    if (index < 0) return;
    const trigger = useRichEditor.value ? richMentionTrigger(root.value) : undefined;
    if (useRichEditor.value && !trigger) return;
    setActivePanel(null);
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    mentionMenuOpen.value = true;
    // The desktop query follows this token. On a phone it stays unchanged while the dock searches.
    typedMentionContext.value = { prefix: next.slice(0, index + 1), suffix: next.slice(index + 1), trigger };
  });

  // An inserted @everyone is distinct from typed text and a member with the same name.
  let picks: { start: number; end: number }[] = [];
  watch([() => props.conversationKey, () => props.editing], () => { picks = []; });
  watch(value, (text, previous) => {
    if (!picks.length) return;
    let start = 0;
    while (start < text.length && text[start] === previous[start]) start++;
    const shift = text.length - previous.length;
    let end = previous.length;
    while (end > start && end + shift > start && text[end + shift - 1] === previous[end - 1]) end--;
    picks = picks.flatMap(pick => pick.start >= end
      ? [{ start: pick.start + shift, end: pick.end + shift }]
      : pick.end <= start ? [pick] : []);
  }, { flush: "sync" });
  function mentionsEveryone() {
    return !!picks.length && props.capabilities?.mentionEveryone !== false && mentionToolAvailable.value;
  }

  function onMentionPick(picked: FlareMentionCandidate): void {
    if (!mentionMenuOpen.value || editingBlocked.value || !mentionToolAvailable.value) return;
    if (picked.isEveryone && props.capabilities?.mentionEveryone === false) return;
    const name = picked.isEveryone ? t("common.everyone") : pickerCandidates.value.find(c => c.id === picked.id)?.name;
    if (!name) return;
    const typed = typedMentionContext.value;
    const query = typedMentionQuery.value;
    closeMention();
    if (typed?.trigger) {
      const selection = root.value?.ownerDocument.getSelection();
      if (!selection || !root.value?.contains(typed.trigger.commonAncestorContainer) || typed.trigger.toString() !== "@") return;
      selection.removeAllRanges();
      selection.addRange(typed.trigger);
    } else if (typed) {
      const node = textarea();
      if (!node || query === undefined) return;
      node.setSelectionRange(typed.prefix.length - 1, typed.prefix.length + query.length);
    }
    // The SDK recognizes the roster's display name and the localized everyone token.
    const token = `@${name}`;
    const before = value.value;
    const key = props.conversationKey;
    const offset = textarea()?.selectionStart ?? (typed ? typed.prefix.length - 1 : undefined);
    insertAtCursor(`${token} `, true);
    if (!picked.isEveryone) return;
    void nextTick(() => {
      if (key !== props.conversationKey || before === value.value) return;
      let start = offset;
      if (start === undefined) {
        start = 0;
        while (start < before.length && before[start] === value.value[start]) start++;
      }
      if (value.value.startsWith(token, start)) picks.push({ start, end: start + token.length });
    });
  }
  return {
    mentionsEveryone, mentionPickerRef, typedMentionContext, typedMentionQuery, pickerCandidates,
    closeMention, openMentionPicker, onMentionPick,
  };
}
