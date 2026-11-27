<script setup lang="ts">
import { computed, getCurrentInstance, nextTick, onBeforeUnmount, onMounted, ref, watch, type Component } from "vue";
import { resolveFormKeyboardIntent } from "../../shared/contracts/form-behavior";
import { canFocusFlareModalTarget } from "../../shared/useModalSurface";
import {
  AddOutline,
  AtOutline,
  CloseOutline,
  HappyOutline,
  ImageOutline,
  MicOutline,
  TextOutline,
} from "../../shared/icon-glyphs";
import { NButton, NIcon, NInput } from "naive-ui";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import { useFileDrop } from "../../composables/composer/useFileDrop";
import type { VoiceRecordingPayload as RecorderPayload } from "../../composables/composer/useVoiceRecorder";
import type { FlareComposerAction, FlareComposerCapabilities } from "../../shared/contracts/composer";
import ComposerResizeIcon from "./ComposerResizeIcon.vue";
import ComposerRichMarkdownInput from "./ComposerRichMarkdownInput.vue";
import ComposerFormatStrip from "./ComposerFormatStrip.vue";
import ComposerMoreSurface from "./ComposerMoreSurface.vue";
import type { FlareComposerPanelFormFactor } from "./FlareComposerActionPanel.vue";
import ComposerUploadStrip, { type FlareComposerUploadPreview as UploadPreview } from "./ComposerUploadStrip.vue";
import ComposerVoicePanel from "./ComposerVoicePanel.vue";
import FlareComposerReplyStrip from "./FlareComposerReplyStrip.vue";
import FlareComposerSendButton from "./FlareComposerSendButton.vue";
import FlareMentionPicker from "./FlareMentionPicker.vue";
import { PICKER_INTENTS, pickThrough } from "./enhanced/composerPicker";
import { useComposerEditor } from "./enhanced/useComposerEditor";
import { useComposerMentions } from "./enhanced/useComposerMentions";
import { useComposerTools } from "./enhanced/useComposerTools";
import { useComposerVoice } from "./enhanced/useComposerVoice";
import { useComposerWidth } from "./enhanced/useComposerWidth";

/**
 * FlareComposer — the orchestrator. It owns the draft, the active panel and the
 * keyboard, and composes the kit parts for everything else:
 *   · FlareComposerReplyStrip / FlareComposerSendButton / FlareMentionPicker /
 *     FlareComposerActionPanel (through ComposerMoreSurface) are the public parts;
 *   · ComposerUploadStrip / ComposerFormatStrip / ComposerVoicePanel are private parts;
 *   · uploads stay host-owned (`uploadItems` in, retry / remove out);
 *   · microphone access goes through the injectable voice-recorder adapter
 *     (`provideFlareVoiceRecorder`), never through the browser directly;
 *   · the mention roster is host-provided; the composer only filters and inserts.
 */
type ComposerPanel = "emoji" | "sticker" | "more" | null;
export type FlareComposerToolbarPresentation = "minimal" | "expanded";
export type FlareComposerMentionCandidate = {
  userId: string;
  label?: string;
  avatarUrl?: string;
};
/** Tone tints available to the "+" attach grid. Unknown tones simply render neutral. */
export type FlareComposerActionTone =
  | "amber" | "cyan" | "green" | "indigo" | "violet" | "rose"
  | "lime" | "sky" | "emerald" | "fuchsia" | "yellow" | "red";
/**
 * One entry in the customizable "+" attach menu. Tenants pass their own list via
 * `actions`; `id` (or `intent`) is emitted on `build`. `icon` is a semantic Flare icon
 * name or a Vue component; without one, a unified action id (`file`, `video`, ...) keeps
 * its kit glyph. `tone` tints the tile. Omit the prop to keep the built-in default set.
 */
export type FlareComposerAttachAction = FlareComposerAction<Component | string> & {
  tone?: FlareComposerActionTone;
};
export type FlareComposerUploadPreview = UploadPreview;
type VoiceRecordingPayload = RecorderPayload;

const value = defineModel<string>({ default: "" });
// Optional controlled rich-doc state — a host with its own rich-doc send flow can
// v-model these alongside the text model (universal API; unused by hosts that don't).
defineModel<string>("richTitle", { default: "" });
const sendAsRichDoc = defineModel<boolean>("sendAsRichDoc", { default: false });
const props = withDefaults(defineProps<{
  sending?: boolean;
  fileDropEnabled?: boolean;
  /** Temporary transport or slow-mode restriction: draft remains editable. */
  sendBlocked?: boolean;
  /** Muted, removed or read-only conversation; explain through statusHint. */
  readOnly?: boolean;
  moreSearchVisible?: boolean;
  moreCloseVisible?: boolean;
  moreTitleVisible?: boolean;
  disabled?: boolean;
  targetName?: string;
  /** Reset transient panels and recordings when the host changes conversation. */
  conversationKey?: string;
  /** Omit for component-owned panel state; pass a value for controlled state. */
  activePanel?: ComposerPanel;
  richMode?: boolean;
  replySender?: string;
  replyPreview?: string;
  editing?: boolean;
  editPreview?: string;
  maxLength?: number;
  placeholder?: string;
  statusHint?: string;
  statusHintPulse?: boolean;
  mentionCandidates?: FlareComposerMentionCandidate[];
  /** Compact attachment previews rendered inside the composer surface. */
  uploadItems?: readonly FlareComposerUploadPreview[];
  /**
   * `expanded` adds a toolbar shortcut to resize the editor and pick a video when available.
   */
  toolbarPresentation?: FlareComposerToolbarPresentation;
  /**
   * Customize the "+" attach grid. When provided, replaces the built-in default
   * set. A tenant supplies exactly the actions it supports, in its own order,
   * with its own labels and icons. Omit to keep the restrained default set.
   */
  actions?: FlareComposerAttachAction[];
  /** The host's plugin items are still loading: the "+" panel opens at once with Skeleton squares in their place (§4.1). */
  actionsLoading?: boolean;
  capabilities?: FlareComposerCapabilities;
  /** Optional layout override. By default the app shell controls panel direction and grid layout. */
  formFactor?: FlareComposerPanelFormFactor;
  sendVoiceHandler?: (payload: VoiceRecordingPayload) => void | Promise<void>;
}>(), {
  sending: false,
  sendBlocked: false, readOnly: false,
  moreSearchVisible: false, moreCloseVisible: false, moreTitleVisible: false,
  disabled: false,
  targetName: "",
  richMode: false,
  replySender: "",
  replyPreview: "",
  editing: false,
  editPreview: "",
  maxLength: undefined,
  placeholder: "",
  statusHint: "",
  statusHintPulse: false,
  mentionCandidates: () => [],
  uploadItems: () => [],
  fileDropEnabled: false,
  toolbarPresentation: "minimal",
  actions: undefined,
  capabilities: undefined,
  sendVoiceHandler: undefined,
});

const emit = defineEmits<{
  (event: "toggle-panel", panel: ComposerPanel): void;
  (event: "toggle-rich-mode", enabled: boolean): void;
  (event: "build", op: string): void;
  (event: "clear-reply"): void;
  (event: "clear-edit"): void;
  (event: "send-voice", payload: VoiceRecordingPayload): void;
  /** Recording was cancelled; no voice message was submitted. */
  (event: "voice-cancel"): void;
  (event: "send", text: string): void;
  (event: "user-input", text: string): void;
  (event: "retry-upload", id: string): void;
  (event: "remove-upload", id: string): void;
  /**
   * The person gave the composer files: dropped on it, or chosen through the platform picker the
   * composer asked for (FR-053). One event either way, so a host uploads in one place.
   */
  (event: "files-drop", files: File[]): void;
}>();

const platform = useFlarePlatformSafe();
const { t } = useFlareI18n();
const root = ref<HTMLElement | null>(null);
const { isWide, mobilePanels, phoneToolbar } = useComposerWidth(root, () => props.formFactor);
const instance = getCurrentInstance();
/** Voice is offered only when a recording has somewhere to go: a handler or a send-voice listener. */
const voiceAvailable = computed(() => Boolean(props.sendVoiceHandler || instance?.vnode.props?.onSendVoice));

// ── Panels ────────────────────────────────────────────────────────────────
const localPanel = ref<ComposerPanel>(null);
const resolvedActivePanel = computed<ComposerPanel>(() =>
  props.activePanel === undefined ? localPanel.value : props.activePanel,
);
/** The emoji or sticker panel is open: the `media-panel` slot is its content. */
const mediaPanelActive = computed(() => resolvedActivePanel.value === "emoji" || resolvedActivePanel.value === "sticker");
function setActivePanel(panel: ComposerPanel): void {
  if (props.activePanel === undefined) localPanel.value = panel;
  emit("toggle-panel", panel);
}
const voicePanelOpen = ref(false);
const inputExpanded = ref(false);

// The user's own edits: keystrokes, IME commits, paste, an inserted emoji or mention, a format
// shortcut. They report `user-input` (hosts drive typing indicators from it) and may open the member
// picker. A text the host sets, such as a draft restored on a conversation switch, and the clear
// after sending are not edits.
let userEditPending = false;
function setUserText(next: string): void {
  value.value = next;
  userEditPending = true;
  void nextTick(() => { userEditPending = false; });
  emit("user-input", next);
}
const userText = computed({ get: () => value.value, set: setUserText });
const editingBlocked = computed(() => props.disabled || props.readOnly);
const canSend = computed(() => !editingBlocked.value && !props.sendBlocked && !props.sending && value.value.trim().length > 0);
const hasInlineEmoji = computed(() => /\[[a-z][a-z0-9_]*\]/.test(value.value));
const useRichEditor = computed(() => richActive.value || sendAsRichDoc.value || hasInlineEmoji.value);
const showReply = computed(() => Boolean(props.replySender?.trim() || props.replyPreview?.trim()));
const showEdit = computed(() => props.editing);
const showContext = computed(() => Boolean(props.statusHint) || showEdit.value || showReply.value || props.uploadItems.length > 0);
// Choosing reply or edit on a message (or another message while one is open) puts the caret in the
// input, so the user types right away.
const replyKey = computed(() => (showReply.value ? `${props.replySender}\u0000${props.replyPreview}` : ""));
const editKey = computed(() => (props.editing ? `edit\u0000${props.editPreview}` : ""));
watch([replyKey, editKey], ([reply, edit], [previousReply, previousEdit]) => {
  if ((reply && reply !== previousReply) || (edit && edit !== previousEdit)) focusInput();
});
const hasUploading = computed(() => props.uploadItems.some((item) => (item.state ?? "uploading") === "uploading"));
/**
 * `expanded` 只多给桌面一点余裕，**不再决定基础动作有几个**。
 *
 * 原来 mention / 图片 / 富文本三个是 expanded 专属，于是同一个输入框在手机上只剩
 * 表情 / 语音 / + / 发送 —— 四端同一个 composer，用户换个屏幕宽度就少三个入口，
 * 而且底下面板一开，上面这排还会跟着变。基础动作在哪儿都是同一排七个；
 * 宽屏额外提供「放大输入框」。
 */
const expandedToolbar = computed(() => props.toolbarPresentation === "expanded");
const replyPreviewWarn = computed(() => /fail|error|invalid|expired|warn/i.test(props.replyPreview ?? ""));
const replyTitle = computed(() =>
  t("composer.replyTo", { name: props.replySender?.trim() || t("composer.replyFallback") }),
);
const sendTitle = computed(() => (props.editing ? t("composer.saveEdit") : t("common.send")));
const inputPlaceholder = computed(
  () => props.placeholder || (props.editing ? t("composer.editingPlaceholder") : props.targetName ? t("composer.sendToTarget", { name: props.targetName }) : t("composer.messagePlaceholder")),
);
const composerInputProps = computed(() => ({
  spellcheck: false,
  autocomplete: "off",
  autocapitalize: "off",
  autocorrect: "off",
  inputmode: "text",
  "aria-label": editingBlocked.value ? props.statusHint || inputPlaceholder.value : inputPlaceholder.value,
} as const));

// ── File drop (host receives the files; the composer only hosts the target) ──
const drop = useFileDrop({
  enabled: () => props.fileDropEnabled,
  accepts: () => props.fileDropEnabled && !editingBlocked.value && !props.sendBlocked && !props.sending,
  onFiles: (files) => emit("files-drop", files),
});
const dragActive = drop.active;

const {
  emojiToolAvailable, mentionToolAvailable, voiceToolAvailable, imageToolAvailable, richTextToolAvailable,
  richActive, moreActions, moreAvailable,
} = useComposerTools(props, t, voiceAvailable);

// ── Voice (capture through the injected adapter; preview / confirm in the panel) ──
const { voiceError, showVoiceError, recorder, voiceSubmitting, cancelVoiceRecording, startVoiceRecording, resumeVoiceRecording, sendVoicePreview } = useComposerVoice(props, {
  t,
  editingBlocked,
  voicePanelOpen,
  inputExpanded,
  setActivePanel,
  onCancel: () => emit("voice-cancel"),
  onSend: (payload) => emit("send-voice", payload),
});

// ── Panel choreography ─────────────────────────────────────────────────────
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
function onOutsidePointer(event: PointerEvent): void {
  if (voicePanelOpen.value) return;
  const target = event.target;
  if (root.value?.contains(target as Node)) return;
  // 格式条的文本样式菜单锚定后传送到 body,在 root 之外:点它的一项不是「点到了别处」,
  // 不能顺手把正开着的表情 / 贴纸面板关掉(那会往宿主发一次 toggle-panel(null))。
  if (target instanceof Element && target.closest(".flare-action-menu-popover")) return;
  closePanels();
  dismissTouchKeyboard();
}
function onPanelEscape(event: KeyboardEvent): void {
  if (event.key !== "Escape") return;
  if (resolvedActivePanel.value || mentionMenuOpen.value || voicePanelOpen.value) {
    event.preventDefault();
    event.stopPropagation();
    const restoreVoiceToggle = voicePanelOpen.value && mobilePanels.value;
    closePanels();
    if (!mobilePanels.value) focusInput();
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

// ── Editor ─────────────────────────────────────────────────────────────────
const {
  richFormatState, inputFocused, richInputRef, plainInputResetKey, isMultiline, inputRows, textarea, touchKeyboard,
  dismissTouchKeyboard, focusInput, onInputRowMousedown, insertAtCursor, resetInput, applyFormat, applyHeadingLevel,
  updateRichFormatState,
} = useComposerEditor({
  root,
  value,
  userText,
  setUserText,
  maxLength: () => props.maxLength,
  editingBlocked,
  richActive,
  useRichEditor,
  mediaPanelActive,
  mobilePanels,
  inputExpanded,
  setActivePanel,
});
const inputExpandTitle = computed(() => (inputExpanded.value ? t("composer.collapseInput") : t("composer.expandInput")));
function onInputFocus(): void {
  inputFocused.value = true;
  if (touchKeyboard() && (resolvedActivePanel.value || (mentionMenuOpen.value && mentionTriggerIndex.value < 0))) closePanels();
}

function toggle(panel: Exclude<ComposerPanel, null>): void {
  if (editingBlocked.value || !panelToolAvailable(panel)) return;
  const nextPanel = resolvedActivePanel.value === panel ? null : panel;
  closeMention();
  voicePanelOpen.value = false;
  cancelVoiceRecording();
  setActivePanel(nextPanel);
  if (!touchKeyboard()) focusInput();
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
  emit("toggle-rich-mode", !props.richMode);
  setActivePanel(null);
  focusInput();
}

const {
  mentionMenuOpen, mentionPickerRef, mentionTriggerIndex, typedMentionContext, typedMentionQuery, pickerCandidates,
  closeMention, openMentionPicker, onMentionPick,
} = useComposerMentions(props, {
  t,
  root,
  value,
  userEditPending: () => userEditPending,
  useRichEditor,
  editingBlocked,
  mentionToolAvailable,
  voicePanelOpen,
  setActivePanel,
  cancelVoiceRecording,
  textarea,
  touchKeyboard,
  dismissTouchKeyboard,
  focusInput,
  insertAtCursor,
});

function build(id: string): void {
  const action = moreActions.value.find(item => item.id === id);
  if (editingBlocked.value || action?.enabled === false) return;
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
    void pickThrough(platform.adapter.value, picker).then((files) => { if (files.length) emit("files-drop", files); });
    if (!touchKeyboard()) focusInput();
    return;
  }
  emit("build", intent);
  if (!touchKeyboard()) focusInput();
}

function submit(): void {
  if (!useRichEditor.value) {
    const node = textarea();
    if (node && node.value !== value.value) {
      value.value = props.maxLength ? node.value.slice(0, props.maxLength) : node.value;
    }
  }
  if (!canSend.value) return;
  const submittedText = value.value;
  const keepKeyboardClosed = mediaPanelActive.value && touchKeyboard();
  inputExpanded.value = false;
  closeMention();
  setActivePanel(null);
  emit("send", submittedText);
  value.value = "";
  if (!useRichEditor.value) {
    plainInputResetKey.value += 1;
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
    emit("clear-edit");
    focusInput();
    return;
  }
  if (event.key === "Escape" && showReply.value) {
    event.preventDefault();
    emit("clear-reply");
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

defineExpose({
  focus: focusInput,
  insertAtCursor,
  resetInput,
});

watch(useRichEditor, (enabled) => {
  if (enabled && inputFocused.value) focusInput();
});


onBeforeUnmount(() => {
  document.removeEventListener("pointerdown", onOutsidePointer);
  cancelVoiceRecording();
  recorder.clearPreview();
});
</script>

<template>
  <footer
    ref="root"
    class="composer composer-studio"
    :aria-busy="sending || hasUploading"
    @keydown.capture="onPanelEscape"
    @dragenter="drop.onDragEnter"
    @dragleave="drop.onDragLeave"
    @dragover="drop.onDragOver"
    @drop="drop.onDrop"
    :class="{
      'composer--expanded': Boolean(resolvedActivePanel),
      'composer--format': richActive,
      'composer--input-expanded': inputExpanded,
      // The root says it too, so the rule that needs it does not have to ask `:has()` — an engine
      // without `:has()` drops the whole selector list, taking the class-based half with it.
      'composer--multiline': isMultiline,
      'composer--voice-recording': recorder.recording.value,
      'composer--voice-open': voicePanelOpen,
      'composer--disabled': editingBlocked,
      'composer--read-only': readOnly,
      'composer--send-blocked': sendBlocked,
      'composer--uploading': hasUploading,
      'composer--more-open': resolvedActivePanel === 'more',
      'composer--wide': isWide,
      'composer--phone': phoneToolbar,
      'composer--panels-above': !mobilePanels,
      'composer--toolbar-expanded': expandedToolbar,
    }"
  >
    <div
      class="composer-field"
      data-flare-surface-owner="composer"
      :class="{
        'composer-field--multiline': isMultiline,
        'composer-field--focused': inputFocused,
        'composer-field--context': showContext,
        'composer-field--drag-over': dragActive,
      }"
      @click.self="focusInput"
    >
      <div v-if="dragActive" class="composer-drop-hint" role="status">{{ t('composer.dropFiles') }}</div>
      <section v-if="statusHint" class="composer-status-hint" role="status">
        <span
          class="composer-status-hint__dot"
          :class="{ 'composer-status-hint__dot--pulse': statusHintPulse }"
        />
        <span>{{ statusHint }}</span>
      </section>

      <div v-if="showEdit" class="composer-reply-strip composer-reply-strip--edit">
        <FlareComposerReplyStrip
          tone="edit"
          sender-name=""
          :label="t('composer.editingMessage')"
          :summary="editPreview || value || t('composer.replyFallback')"
          :cancel-label="t('composer.cancelEdit')"
          @cancel="emit('clear-edit')"
        />
      </div>

      <div v-else-if="showReply" class="composer-reply-strip" :class="{ 'composer-reply-strip--warn': replyPreviewWarn }">
        <FlareComposerReplyStrip
          :tone="replyPreviewWarn ? 'warn' : 'default'"
          :sender-name="replySender?.trim() || t('composer.replyFallback')"
          :summary="replyPreview ?? ''"
          :cancel-label="t('composer.cancelReply')"
          :aria-label="replyTitle"
          @cancel="emit('clear-reply')"
        />
      </div>

      <ComposerUploadStrip
        v-if="uploadItems.length"
        :items="uploadItems"
        :blocked="editingBlocked || sending"
        @retry="emit('retry-upload', $event)"
        @remove="emit('remove-upload', $event)"
      />

      <div class="composer-editor-area">
      <ComposerFormatStrip
        v-if="richActive"
        :state="richFormatState"
        :disabled="editingBlocked"
        @apply="applyFormat"
        @heading="applyHeadingLevel"
      />

      <div class="composer-input-layer">
        <!--
          点输入行的任意空白处都要能开始打字——这是 IM 里最高频的一个动作。
          编辑器（textarea / 富文本）只占这一行的一部分，点到它旁边的空白
          （占位文字右侧、图标之间）时事件落在容器上，焦点进不去内部编辑器，
          于是"看着像点中了输入框，却打不出字"。
          用 mousedown 而不是 click：click 在 mouseup 才触发，那时浏览器
          已经把焦点给了容器，再 focus 会闪一下。preventDefault 阻止容器抢焦点。
          点在编辑器自身上时不介入，交给它原生处理（否则会打断选中/光标定位）。
        -->
        <div
          class="composer-input-row"
          :class="{
            'composer-input-row--multiline': isMultiline,
            'composer-input-row--focused': inputFocused,
            'composer-input-row--rich-editable': useRichEditor,
          }"
          @mousedown="onInputRowMousedown"
        >
          <ComposerRichMarkdownInput
            v-if="useRichEditor"
            ref="richInputRef"
            :model-value="value"
            class="composer-input composer-rich-input"
            :disabled="editingBlocked"
            :formatting-preview="richActive"
            :max-length="maxLength"
            :placeholder="inputPlaceholder"
            @focus="onInputFocus"
            @blur="inputFocused = false"
            @format-state-change="updateRichFormatState"
            @keydown="handleKeydown"
            @update:model-value="setUserText"
          />
          <n-input
            v-else
            :key="plainInputResetKey"
            :value="value"
            class="composer-input"
            type="textarea"
            :disabled="editingBlocked"
            :maxlength="maxLength"
            :autosize="inputRows"
            :input-props="composerInputProps"
            :placeholder="inputPlaceholder"
            @focus="onInputFocus"
            @blur="inputFocused = false"
            @keydown="handleKeydown"
            @update:value="setUserText"
          />
          <!-- Same diagonal glyph in both layouts; desktop places it in the tool row. -->
          <button
            type="button"
            class="composer-field-expand"
            :class="{ 'is-selected': inputExpanded }"
            :aria-expanded="inputExpanded"
            :title="inputExpandTitle"
            :aria-label="inputExpandTitle"
            :disabled="editingBlocked"
            @click.stop="toggleInputExpanded"
          >
            <ComposerResizeIcon :expanded="inputExpanded" />
          </button>
        </div>
      </div>

      <div class="composer-toolbar">
        <n-button
          v-if="expandedToolbar"
          circle
          quaternary
          class="composer-toolbar__action composer-expand"
          :aria-expanded="inputExpanded"
          :class="{ 'is-selected': inputExpanded }"
          :title="inputExpandTitle"
          :aria-label="inputExpandTitle"
          :disabled="editingBlocked"
          @click.stop="toggleInputExpanded"
        >
          <template #icon>
            <ComposerResizeIcon :expanded="inputExpanded" />
          </template>
        </n-button>
        <n-button v-if="emojiToolAvailable" circle quaternary :title="t('composer.emoji')" :aria-label="t('composer.emoji')" :class="{ 'is-selected': resolvedActivePanel === 'emoji' }" :disabled="editingBlocked" @click="toggle('emoji')">
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="HappyOutline" /></template>
        </n-button>
        <div v-if="mentionToolAvailable" class="composer-mention-anchor">
          <n-button circle quaternary :title="t('composer.mention')" :aria-label="t('composer.mention')" :class="{ 'is-selected': mentionMenuOpen }" :aria-expanded="mentionMenuOpen" :disabled="editingBlocked" @click="openMentionPicker">
            <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="AtOutline" /></template>
          </n-button>
        </div>
        <n-button
          v-if="voiceToolAvailable"
          circle
          quaternary
          class="composer-toolbar__voice"
          :title="t('composer.voice')"
          :aria-label="t('composer.voice')"
          :class="{ 'is-selected': voicePanelOpen }"
          :disabled="editingBlocked || sendBlocked || sending"
          @click="openVoicePanel"
        >
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="MicOutline" /></template>
        </n-button>
        <n-button v-if="imageToolAvailable" circle quaternary class="composer-toolbar__image" :title="t('composer.image')" :aria-label="t('composer.image')" :disabled="editingBlocked" @click="build('image')">
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="ImageOutline" /></template>
        </n-button>
        <n-button v-if="richTextToolAvailable" circle quaternary class="composer-toolbar__rich" :title="t('composer.richText')" :aria-label="t('composer.richText')" :class="{ 'is-selected': richActive }" :disabled="editingBlocked" @click="toggleRichMode">
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="TextOutline" /></template>
        </n-button>
        <n-button v-if="moreAvailable" circle quaternary :title="t('common.more')" :aria-label="t('common.more')" :class="{ 'is-selected': resolvedActivePanel === 'more' }" :aria-expanded="resolvedActivePanel === 'more'" :disabled="editingBlocked" @click="toggle('more')">
          <template #icon>
            <n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="resolvedActivePanel === 'more' ? CloseOutline : AddOutline" />
          </template>
        </n-button>
        <FlareComposerSendButton
          class="composer-toolbar__send"
          :glyph-size="phoneToolbar ? 'lg' : 'md'"
          :active="canSend && !sending"
          :label="sendTitle"
          :title="sendTitle"
          @send="submit"
        />
      </div>
      </div>
    </div>

    <section v-if="mediaPanelActive && emojiToolAvailable && !editingBlocked && $slots['media-panel']" class="composer-surface composer-media-surface" :aria-label="t('composer.emoji')">
      <slot name="media-panel" />
    </section>
    <section v-if="mentionMenuOpen && mentionToolAvailable" class="composer-surface" :aria-label="t('composer.mention')">
      <div class="composer-mention-menu">
        <FlareMentionPicker
          ref="mentionPickerRef"
          :candidates="pickerCandidates"
          :editor-query="typedMentionQuery"
          allow-everyone
          :search-placeholder="t('composer.searchMembers')"
          :everyone-label="t('common.everyone')"
          :empty-text="t('composer.noResults')"
          @select="onMentionPick"
          @close="closePanels(); if (!mobilePanels) focusInput()"
        />
      </div>
    </section>
    <ComposerVoicePanel
      v-if="voicePanelOpen && voiceToolAvailable"
      :recorder="recorder"
      :hold-to-talk="mobilePanels"
      :submitting="voiceSubmitting"
      :send-blocked="sendBlocked || sending"
      :send-label="sendTitle"
      @start="startVoiceRecording"
      @pause="recorder.pause()"
      @resume="resumeVoiceRecording"
      @discard="cancelVoiceRecording"
      @send="sendVoicePreview"
      @close="closePanels(); focusInput()"
      @preview-failed="showVoiceError(t('composer.voicePreviewFailed'))"
      @preview-started="voiceError = ''"
      @too-short="showVoiceError(t('composer.voiceTooShort'))"
    />
    <ComposerMoreSurface
      v-if="resolvedActivePanel === 'more' && moreAvailable && !editingBlocked"
      :actions="moreActions"
      :loading="actionsLoading"
      :form-factor="mobilePanels ? 'mobile' : 'desktop'"
      :search-visible="moreSearchVisible"
      :title-visible="moreTitleVisible"
      :close-visible="moreCloseVisible"
      @select="build($event.id)"
      @close="closePanels"
    />
    <p v-if="voiceError" class="composer-voice-error" role="status">{{ voiceError }}</p>
  </footer>
</template>

<style scoped src="./composer-studio.css"></style>

<style scoped>
.composer-mention-anchor {
  position: relative;
  display: inline-flex;
}
.composer-mention-menu :deep(.flare-mention) {
  width: 100%;
  border: 0;
  border-radius: 0;
  background: transparent;
}
</style>
