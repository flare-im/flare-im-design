import { nextTick, onBeforeUnmount, onMounted, watch, type ComputedRef, type Ref } from "vue";
import { canFocusFlareModalTarget } from "../../../shared/useModalSurface";
import { useFlarePlatformSafe } from "../../../shared/platform/useFlarePlatform";
import type { FlareComposerAttachAction } from "../EnhancedComposer.vue";
import { PICKER_INTENTS, useComposerPicker } from "./composerPicker";
import { composerPanelTrigger } from "./useComposerPopover";
import type { useComposerVoice } from "./useComposerVoice";

export type ComposerPanel = "emoji" | "sticker" | "more" | null;

/**
 * The composer's panel choreography: one surface open at a time (emoji / sticker / "+", the voice panel, the member
 * picker, the enlarged input), what closes them, and the "+" actions that open a picker or reach the host.
 */
export function useComposerPanels(
  props: {
    readonly activePanel?: ComposerPanel;
    readonly conversationKey?: string;
    readonly sendBlocked?: boolean;
    readonly richMode: boolean;
  },
  context: {
    root: Ref<HTMLElement | null>;
    mobilePanels: ComputedRef<boolean>;
    editingBlocked: ComputedRef<boolean>;
    resolvedActivePanel: ComputedRef<ComposerPanel>;
    setActivePanel: (panel: ComposerPanel) => void;
    voicePanelOpen: Ref<boolean>;
    inputExpanded: Ref<boolean>;
    emojiToolAvailable: ComputedRef<boolean>;
    mentionToolAvailable: ComputedRef<boolean>;
    voiceToolAvailable: ComputedRef<boolean>;
    imageToolAvailable: ComputedRef<boolean>;
    richTextToolAvailable: ComputedRef<boolean>;
    moreAvailable: ComputedRef<boolean>;
    moreActions: ComputedRef<FlareComposerAttachAction[]>;
    recorder: ReturnType<typeof useComposerVoice>["recorder"];
    cancelVoiceRecording: () => void;
    drop: { reset: () => void };
    closeMention: () => void;
    mentionMenuOpen: () => boolean;
    touchKeyboard: () => boolean;
    dismissTouchKeyboard: () => void;
    focusInput: () => void;
    onToggleRichMode: (enabled: boolean) => void;
    onBuild: (intent: string) => void;
    onFiles: (files: File[]) => void;
    onCameraError: (reason: "unavailable" | "failed") => void;
  },
) {
  const {
    root, mobilePanels, editingBlocked, resolvedActivePanel, setActivePanel, voicePanelOpen, inputExpanded,
    emojiToolAvailable, mentionToolAvailable, voiceToolAvailable, richTextToolAvailable, moreAvailable, moreActions,
    recorder, cancelVoiceRecording, drop, closeMention, touchKeyboard, dismissTouchKeyboard, focusInput,
  } = context;
  const platform = useFlarePlatformSafe();
  const pickThrough = useComposerPicker(() => props.conversationKey, () => editingBlocked.value || !!props.sendBlocked, context);

  function closePanels(): void {
    closeMention();
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    if (resolvedActivePanel.value) setActivePanel(null);
  }
  function openVoicePanel(): void {
    if (editingBlocked.value || !voiceToolAvailable.value) return;
    const next = !voicePanelOpen.value;
    closePanels();
    if (next) dismissTouchKeyboard();
    voicePanelOpen.value = next;
  }
  /** A desktop popover (P6-4): the emoji or "+" panel opened upward from its key. */
  const popoverOpen = () => Boolean(resolvedActivePanel.value) && !mobilePanels.value;
  /** Focus back on the key that opened the popover, unless the person already put it somewhere else. */
  function returnFocus(trigger: HTMLElement | null, onlyIfLost: boolean): void {
    const restore = () => {
      const active = document.activeElement;
      if (onlyIfLost && active && active !== document.body) return;
      if (canFocusFlareModalTarget(root.value)) trigger?.focus({ preventScroll: true });
    };
    void nextTick(() => (typeof window === "undefined" ? restore() : window.requestAnimationFrame(restore)));
  }
  /** Desktop: focus goes into the popover that just opened (the emoji search, the first usable "+" tile). */
  function focusPopover(panel: Exclude<ComposerPanel, null>): void {
    void nextTick(() => window.requestAnimationFrame(() => {
      if (!canFocusFlareModalTarget(root.value)) return;
      const surface = root.value?.querySelector(".composer-popover");
      const first = surface?.querySelector<HTMLElement>(panel === "more"
        ? "input:not(:disabled), .flare-action-panel__tile:not(:disabled)"
        : "input:not(:disabled), button:not(:disabled)");
      if (first) first.focus({ preventScroll: true });
      else focusInput();
    }));
  }
  function onOutsidePointer(event: PointerEvent): void {
    if (voicePanelOpen.value) return;
    const target = event.target;
    // 格式条的文本样式菜单锚定后传送到 body,在 root 之外:点它的一项不是「点到了别处」,
    // 不能顺手把正开着的表情 / 贴纸面板关掉(那会往宿主发一次 toggle-panel(null))。
    if (target instanceof Element && target.closest(".flare-action-menu-popover")) return;
    if (popoverOpen()) {
      // Anywhere outside the popover closes it, the editor included; its own key toggles it instead.
      const trigger = composerPanelTrigger(root.value, resolvedActivePanel.value);
      if (root.value?.querySelector(".composer-popover")?.contains(target as Node) || trigger?.contains(target as Node)) return;
      closePanels();
      returnFocus(trigger, true);
      return;
    }
    if (root.value?.contains(target as Node)) return;
    closePanels();
    dismissTouchKeyboard();
  }
  function onPanelEscape(event: KeyboardEvent): void {
    if (event.key !== "Escape") return;
    if (resolvedActivePanel.value || context.mentionMenuOpen() || voicePanelOpen.value) {
      event.preventDefault();
      event.stopPropagation();
      const restoreVoiceToggle = voicePanelOpen.value && mobilePanels.value;
      const popoverTrigger = popoverOpen() ? composerPanelTrigger(root.value, resolvedActivePanel.value) : null;
      closePanels();
      if (popoverTrigger) returnFocus(popoverTrigger, false);
      else if (!mobilePanels.value) focusInput();
      else if (restoreVoiceToggle) void nextTick(() => {
        if (canFocusFlareModalTarget(root.value)) {
          root.value?.querySelector<HTMLButtonElement>(".composer-toolbar__voice")?.focus({ preventScroll: true });
        }
      });
    } else if (inputExpanded.value) {
      event.preventDefault(); event.stopPropagation(); inputExpanded.value = false; focusInput();
    }
  }
  watch(() => props.activePanel, panel => {
    if (panel) { closeMention(); voicePanelOpen.value = false; cancelVoiceRecording(); }
  });
  /** The tool behind each composer-owned panel: emoji and stickers share the emoji tool, "+" is attachments. */
  function panelToolAvailable(panel: Exclude<ComposerPanel, null>): boolean {
    return panel === "more" ? moreAvailable.value : emojiToolAvailable.value;
  }
  // Taking a tool away closes what it opened, at once; the draft stays as it is.
  watch([emojiToolAvailable, moreAvailable], () => {
    const panel = resolvedActivePanel.value;
    if (panel && !panelToolAvailable(panel)) setActivePanel(null);
  });
  watch(mentionToolAvailable, (available) => {
    if (!available) closeMention();
  });
  watch(voiceToolAvailable, (available) => {
    if (!available && voicePanelOpen.value) { voicePanelOpen.value = false; cancelVoiceRecording(); }
  });
  watch(() => props.conversationKey, () => { closePanels(); recorder.clearPreview(); inputExpanded.value = false; drop.reset(); });
  watch(editingBlocked, blocked => { if (blocked) closePanels(); });
  watch(() => props.sendBlocked, blocked => {
    if (!blocked || !voicePanelOpen.value) return;
    // Connectivity may block sending, but does not revoke ownership of this draft.
    // Pause capture and keep a finished clip; a pending acquisition has no clip yet.
    if (recorder.recording.value) recorder.pause();
    else if (recorder.requestPending.value) cancelVoiceRecording();
  });
  onMounted(() => document.addEventListener("pointerdown", onOutsidePointer));
  onBeforeUnmount(() => document.removeEventListener("pointerdown", onOutsidePointer));

  function toggle(panel: Exclude<ComposerPanel, null>): void {
    if (editingBlocked.value || !panelToolAvailable(panel)) return;
    const nextPanel = resolvedActivePanel.value === panel ? null : panel;
    closeMention();
    voicePanelOpen.value = false;
    cancelVoiceRecording();
    setActivePanel(nextPanel);
    // Desktop: an opened popover takes focus; closing it with its own key leaves focus on that key.
    if (!touchKeyboard()) { if (nextPanel) focusPopover(nextPanel); }
    else if (nextPanel) dismissTouchKeyboard();
  }

  function toggleInputExpanded(): void {
    if (editingBlocked.value) return;
    closePanels();
    const nextExpanded = !inputExpanded.value;
    inputExpanded.value = nextExpanded;
    focusInput();
  }

  function toggleRichMode(): void {
    if (editingBlocked.value || !richTextToolAvailable.value) return;
    closePanels();
    context.onToggleRichMode(!props.richMode);
    setActivePanel(null);
    focusInput();
  }

  function build(id: string): void {
    const action = moreActions.value.find(item => item.id === id);
    if (editingBlocked.value || props.sendBlocked || action?.enabled === false) return;
    // A queued panel tap may outlive a refreshed menu. Images also have a toolbar shortcut.
    if (!action && !(id === "image" && context.imageToolAvailable.value)) return;
    const intent = action?.intent ?? id;
    // Without the voice tool the recorder is not offered here either; the intent goes to the host.
    if (intent === "voice" && voiceToolAvailable.value) {
      closePanels();
      voicePanelOpen.value = true;
      return;
    }
    closePanels();
    const picker = PICKER_INTENTS[intent as keyof typeof PICKER_INTENTS];
    if (picker && platform.capabilities.value[picker.capability] === "supported") {
      void pickThrough(platform.adapter.value, picker);
      if (!touchKeyboard()) focusInput();
      return;
    }
    context.onBuild(intent);
    if (!touchKeyboard()) focusInput();
  }

  return { closePanels, openVoicePanel, onPanelEscape, toggle, toggleInputExpanded, toggleRichMode, build };
}
