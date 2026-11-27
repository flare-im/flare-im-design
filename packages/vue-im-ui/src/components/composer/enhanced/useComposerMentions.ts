import { computed, nextTick, ref, watch, type ComputedRef, type Ref } from "vue";
import type { FlareMentionCandidate } from "../../../shared/contracts/directory";
import type { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import type { FlareComposerMentionCandidate } from "../EnhancedComposer.vue";
import type FlareMentionPicker from "../FlareMentionPicker.vue";

/** The composer's mentions: the roster is the host's; the picker filters and the composer inserts. */
export function useComposerMentions(
  props: { readonly mentionCandidates: FlareComposerMentionCandidate[] },
  context: {
    t: ReturnType<typeof useFlareI18n>["t"];
    root: Ref<HTMLElement | null>;
    value: Ref<string>;
    userEditPending: () => boolean;
    useRichEditor: ComputedRef<boolean>;
    editingBlocked: ComputedRef<boolean>;
    mentionToolAvailable: ComputedRef<boolean>;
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
    t, root, value, useRichEditor, editingBlocked, mentionToolAvailable, voicePanelOpen, setActivePanel,
    cancelVoiceRecording, textarea, touchKeyboard, dismissTouchKeyboard, focusInput, insertAtCursor,
  } = context;
  const mentionMenuOpen = ref(false);
  const mentionPickerRef = ref<InstanceType<typeof FlareMentionPicker> | null>(null);
  /** Index of the "@" the user typed to open the picker; picking a member replaces it. -1 when opened otherwise. */
  const mentionTriggerIndex = ref(-1);
  const typedMentionContext = ref<{ prefix: string; suffix: string } | null>(null);
  function closeMention(): void {
    mentionMenuOpen.value = false;
    mentionTriggerIndex.value = -1;
    typedMentionContext.value = null;
  }
  const mentionCandidates = computed(() => {
    const seen = new Set<string>();
    return props.mentionCandidates
      .map((candidate) => ({
        userId: candidate.userId.trim(),
        label: candidate.label?.trim() || candidate.userId.trim(),
        avatarUrl: candidate.avatarUrl?.trim() || "",
      }))
      // The whole roster: the picker filters by name and scrolls, so no member is out of reach.
      .filter((candidate) => {
        if (!candidate.userId || seen.has(candidate.userId)) return false;
        seen.add(candidate.userId);
        return true;
      });
  });
  const pickerCandidates = computed<FlareMentionCandidate[]>(() =>
    mentionCandidates.value.map((candidate) => ({ id: candidate.userId, name: candidate.label, avatarUrl: candidate.avatarUrl || undefined })),
  );

  function openMentionPicker(): void {
    if (editingBlocked.value || !mentionToolAvailable.value) return;
    setActivePanel(null);
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    mentionTriggerIndex.value = -1;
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
    if (!context.userEditPending() || useRichEditor.value || editingBlocked.value || mentionMenuOpen.value) return;
    // 名册还没到 → 这次不弹(下次输入会再试);这个会话根本不支持 @ → 永远不弹。
    if (!mentionCandidates.value.length || !mentionToolAvailable.value) return;
    const inserted = next.length - previous.length;
    if (inserted < 1) return;
    // A pure insertion (a keystroke, an IME commit or a paste) starts where the strings first differ.
    let start = 0;
    while (start < previous.length && next[start] === previous[start]) start += 1;
    if (next.slice(start + inserted) !== previous.slice(start)) return;
    const index = start + inserted - 1;
    if (next[index] !== "@" || (index > 0 && !/\s/.test(next[index - 1]))) return;
    setActivePanel(null);
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    mentionTriggerIndex.value = index;
    mentionMenuOpen.value = true;
    // The editor keeps focus and the active token drives the inline picker on both layouts.
    typedMentionContext.value = { prefix: next.slice(0, index + 1), suffix: next.slice(index + 1) };
  });

  /** Select the "@" the user typed to open the picker, so the inserted mention replaces it. */
  function selectTypedMentionTrigger(): void {
    const index = mentionTriggerIndex.value;
    const end = index + 1 + (typedMentionQuery.value?.length ?? 0);
    mentionTriggerIndex.value = -1;
    typedMentionContext.value = null;
    const node = textarea();
    if (index >= 0 && node && value.value[index] === "@") node.setSelectionRange(index, end);
  }

  function onMentionPick(picked: FlareMentionCandidate): void {
    if (picked.isEveryone) { selectMentionEveryone(); return; }
    const candidate = mentionCandidates.value.find((entry) => entry.userId === picked.id);
    if (candidate) selectMention(candidate);
  }

  function selectMention(candidate: FlareComposerMentionCandidate): void {
    const userId = candidate.userId.trim();
    if (!userId) return;
    const focusEditor = !touchKeyboard() || mentionTriggerIndex.value >= 0;
    mentionMenuOpen.value = false;
    selectTypedMentionTrigger();
    // 正文里放**显示名**，不是内部 user id —— 用户不该在自己的消息里看到 `@webtest2`。
    // 核心的提及解析按 user_id 与显示名（会话名册里的 nickname）双路匹配，
    // 而这里的 label 正来自同一份名册，所以插显示名一样能解析到人。
    insertAtCursor(`@${candidate.label?.trim() || userId} `, focusEditor);
  }

  /** @全员：插入核心提及解析认得的记号（all / everyone / 全员 / 所有人）。 */
  function selectMentionEveryone(): void {
    const focusEditor = !touchKeyboard() || mentionTriggerIndex.value >= 0;
    mentionMenuOpen.value = false;
    selectTypedMentionTrigger();
    insertAtCursor(`@${t("common.everyone")} `, focusEditor);
  }
  return {
    mentionMenuOpen, mentionPickerRef, mentionTriggerIndex, typedMentionContext, typedMentionQuery, pickerCandidates,
    closeMention, openMentionPicker, onMentionPick,
  };
}
