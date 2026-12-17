import { nextTick, onBeforeUnmount, onMounted, watch, type ComputedRef, type Ref } from "vue";
import { canFocusFlareModalTarget } from "../../../shared/useModalSurface";
import { useFlareNativeBack } from "../../../shared/platform/useFlareNativeBack";
import { useFlarePlatformSafe } from "../../../shared/platform/useFlarePlatform";
import type { FlareComposerAttachAction } from "../EnhancedComposer.vue";
import { PICKER_INTENTS, useComposerPicker } from "./composerPicker";
import { composerPanelTrigger } from "./useComposerPopover";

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
    resizeInput: (expanded: boolean) => void;
    emojiToolAvailable: ComputedRef<boolean>;
    mentionToolAvailable: ComputedRef<boolean>;
    voiceToolAvailable: ComputedRef<boolean>;
    imageToolAvailable: ComputedRef<boolean>;
    richTextToolAvailable: ComputedRef<boolean>;
    moreAvailable: ComputedRef<boolean>;
    moreActions: ComputedRef<FlareComposerAttachAction[]>;
    showVoiceHint: () => void;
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
    drop, closeMention, touchKeyboard, dismissTouchKeyboard, focusInput,
  } = context;
  const platform = useFlarePlatformSafe();
  const pickThrough = useComposerPicker(() => props.conversationKey, () => editingBlocked.value || !!props.sendBlocked, context);

  function closePanels(): void {
    closeMention();
    if (resolvedActivePanel.value) setActivePanel(null);
  }
  // The docked mention picker already owns its own back claim.
  useFlareNativeBack(() => mobilePanels.value && Boolean(resolvedActivePanel.value) && !editingBlocked.value, closePanels);
  /** A desktop popover (P6-4): the emoji or "+" panel opened upward from its key. */
  const popoverOpen = () => Boolean(resolvedActivePanel.value) && !mobilePanels.value;
  /** Focus back on the key that opened the popover, unless the person already put it somewhere else. */
  function returnFocus(trigger: HTMLElement | null, onlyIfLost: boolean): void {
    const key = props.conversationKey;
    const restore = () => {
      if (key !== props.conversationKey || resolvedActivePanel.value || context.mentionMenuOpen()) return;
      const active = document.activeElement;
      if (onlyIfLost && active && active !== document.body) return;
      if (canFocusFlareModalTarget(root.value)) trigger?.focus({ preventScroll: true });
    };
    void nextTick(() => (typeof window === "undefined" ? restore() : window.requestAnimationFrame(restore)));
  }
  /** Desktop: focus goes to the first usable control in the popover. */
  function focusPopover(panel: Exclude<ComposerPanel, null>): void {
    const key = props.conversationKey;
    void nextTick(() => window.requestAnimationFrame(() => {
      if (key !== props.conversationKey || resolvedActivePanel.value !== panel || mobilePanels.value) return;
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
    // The timeline distinguishes taps and scrolls from a sideways swipe to reply.
    if (event.pointerType === "touch" && target instanceof Element && target.closest(".message-list")) return;
    dismissTouchKeyboard();
  }
  function onPanelEscape(event: KeyboardEvent): void {
    if (event.key !== "Escape" || voicePanelOpen.value) return;
    if (resolvedActivePanel.value || context.mentionMenuOpen()) {
      event.preventDefault();
      event.stopPropagation();
      const popoverTrigger = popoverOpen() ? composerPanelTrigger(root.value, resolvedActivePanel.value) : null;
      closePanels();
      if (popoverTrigger) returnFocus(popoverTrigger, false);
      else if (!mobilePanels.value) focusInput();
    } else if (inputExpanded.value) {
      event.preventDefault(); event.stopPropagation(); context.resizeInput(false); focusInput();
    }
  }
  watch(() => props.activePanel, panel => {
    if (panel) closeMention();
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
  watch(() => props.conversationKey, () => { closePanels(); inputExpanded.value = false; drop.reset(); });
  watch(editingBlocked, blocked => { if (blocked) closePanels(); });
  onMounted(() => document.addEventListener("pointerdown", onOutsidePointer));
  onBeforeUnmount(() => document.removeEventListener("pointerdown", onOutsidePointer));

  function toggle(panel: Exclude<ComposerPanel, null>): void {
    if (editingBlocked.value || !panelToolAvailable(panel)) return;
    const nextPanel = resolvedActivePanel.value === panel ? null : panel;
    closeMention();
    setActivePanel(nextPanel);
    // Desktop: an opened popover takes focus; closing it with its own key leaves focus on that key.
    if (!touchKeyboard()) { if (nextPanel) focusPopover(nextPanel); }
    else if (nextPanel) dismissTouchKeyboard();
  }

  function toggleInputExpanded(): void {
    if (editingBlocked.value) return;
    closePanels();
    context.resizeInput(!inputExpanded.value);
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
    if (editingBlocked.value || action?.enabled === false) return;
    // A queued panel tap may outlive a refreshed menu. Images also have a toolbar shortcut.
    if (!action && !(id === "image" && context.imageToolAvailable.value)) return;
    const intent = action?.intent ?? id;
    // Without the voice tool the recorder is not offered here either; the intent goes to the host.
    if (intent === "voice" && voiceToolAvailable.value) {
      closePanels();
      context.showVoiceHint();
      return;
    }
    if (props.sendBlocked) return;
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

  return { closePanels, onPanelEscape, toggle, toggleInputExpanded, toggleRichMode, build };
}
