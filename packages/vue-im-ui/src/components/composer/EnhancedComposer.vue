<script setup lang="ts">
import { computed, getCurrentInstance, nextTick, ref, watch, type Component } from "vue";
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
import type { FlareDraftSelections, GroupMemberRole } from "../../shared/contracts";
import { useDraftSelection } from "./enhanced/useDraftSelection";
import { useFileDrop } from "../../composables/composer/useFileDrop";
import type { VoiceRecordingPayload as RecorderPayload } from "../../composables/composer/useVoiceRecorder";
import type { FlareComposerAction, FlareComposerCapabilities } from "../../shared/contracts/composer";
import FlareIcon from "../general/FlareIcon.vue";
import ComposerRichMarkdownInput from "./ComposerRichMarkdownInput.vue";
import ComposerFormatStrip from "./ComposerFormatStrip.vue";
import ComposerMoreSurface from "./ComposerMoreSurface.vue";
import type { FlareComposerPanelFormFactor } from "./FlareComposerActionPanel.vue";
import ComposerUploadStrip, { type FlareComposerUploadPreview as UploadPreview } from "./ComposerUploadStrip.vue";
import ComposerVoiceCue from "./ComposerVoiceCue.vue";
import ComposerVoicePanel from "./ComposerVoicePanel.vue";
import FlareComposerReplyStrip from "./FlareComposerReplyStrip.vue";
import FlareComposerSendButton from "./FlareComposerSendButton.vue";
import FlareMentionPicker from "./FlareMentionPicker.vue";
import { useComposerContext } from "./enhanced/composer-context";
import { useComposerMotion } from "./enhanced/composer-motion";
import { useComposerEditor } from "./enhanced/useComposerEditor";
import { useComposerFocusLine } from "./enhanced/useComposerFocusLine";
import { useComposerKeyboard } from "./enhanced/useComposerKeyboard";
import { useComposerMentions } from "./enhanced/useComposerMentions";
import { useComposerPanels, type ComposerPanel } from "./enhanced/useComposerPanels";
import { useComposerPopover } from "./enhanced/useComposerPopover";
import { useComposerRows } from "./enhanced/useComposerRows";
import { useComposerTools } from "./enhanced/useComposerTools";
import { useComposerVoice } from "./enhanced/useComposerVoice";
import { useComposerTray } from "./enhanced/useComposerTray";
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
export type FlareComposerToolbarPresentation = "minimal" | "expanded";
export type FlareComposerMentionCandidate = {
  role?: GroupMemberRole;
  userId: string;
  label?: string;
  avatarUrl?: string;
};
/** Tone tints available to the "+" attach grid. Unknown tones simply render neutral. */
export type FlareComposerActionTone =
  | "amber" | "cyan" | "green" | "indigo" | "violet" | "rose"
  | "lime" | "sky" | "emerald" | "fuchsia" | "yellow" | "red";
/**
 * One entry in the customizable "+" attach menu. Apps pass their own list via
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
  fileDropBlocked?: boolean;
  /** Forward clipboard images only for a user paste. Text stays with the active editor. */
  imagePasteEnabled?: boolean;
  /**
   * What is about to be sent cannot be queued for the network (money, plugin commands, calls, forms that need the
   * server's answer at once) and the connection is not online. Decide by the action, never by the connection phase
   * alone: ordinary messages go to the outbox in any state. Local editing and recording stay available; network
   * actions say 联网后可用.
   */
  sendBlocked?: boolean;
  /** Muted, removed or read-only conversation; explain through statusHint. */
  readOnly?: boolean;
  moreSearchVisible?: boolean;
  moreCloseVisible?: boolean;
  disabled?: boolean;
  targetName?: string;
  /** Scope voice drafts to their original conversation while this composer is mounted. */
  conversationKey?: string;
  draftSelections?: FlareDraftSelections;
  /** Omit for component-owned panel state; pass a value for controlled state. */
  activePanel?: ComposerPanel;
  richMode?: boolean;
  /** The selected message, to distinguish replies with identical summaries. */
  replyId?: string;
  replySender?: string;
  replyPreview?: string;
  editing?: boolean;
  editId?: string;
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
   * set. An app supplies exactly the actions it supports, in its own order,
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
  moreSearchVisible: false, moreCloseVisible: false,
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
  (event: "send", text: string, mentionAll?: boolean): void;
  (event: "user-input", text: string): void;
  (event: "retry-upload", id: string): void;
  (event: "remove-upload", id: string): void;
  /**
   * The person gave the composer files: dropped on it, or chosen through the platform picker the
   * composer asked for (FR-053). One event either way, so a host uploads in one place.
   */
  (event: "files-drop", files: File[], origin?: "picker"): void;
  (event: "image-paste", file: File): void;
  (event: "camera-error", reason: "unavailable" | "failed"): void;
}>();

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
const mentionMenuOpen = ref(false);
const pickerPanelActive = computed(() => mediaPanelActive.value || (mobilePanels.value && mentionMenuOpen.value));
function setActivePanel(panel: ComposerPanel): void {
  if (props.activePanel === undefined) localPanel.value = panel;
  emit("toggle-panel", panel);
}
const voicePanelOpen = ref(false);
const inputExpanded = ref(false);
const formatStrip = ref<InstanceType<typeof ComposerFormatStrip> | null>(null);

// The user's own edits: keystrokes, IME commits, paste, an inserted emoji or mention, a format
// shortcut. They report `user-input` (hosts drive typing indicators from it) and may open the member
// picker. A text the host sets, such as a draft restored on a conversation switch, and the clear
// after sending are not edits.
// NInput renders a controlled textarea even while the IME owns its DOM value.
// Mirror the browser's current value locally, without publishing it as a draft.
const preedit = ref<string>();
function trackComposition(event: Event): void {
  if (event.type === "compositionstart" || preedit.value !== undefined) {
    preedit.value = event.target instanceof HTMLTextAreaElement ? event.target.value : "";
  }
}
function finishComposition(event: CompositionEvent): void {
  if (preedit.value === undefined) return;
  preedit.value = undefined;
  // A browser can flush the controlled textarea between capture and target.
  // Read the committed DOM value before that render, including on cancellation.
  if (event.target instanceof HTMLTextAreaElement) setPlainText(event.target.value);
}
function setPlainText(next: string): void {
  if (preedit.value !== undefined || editingBlocked.value) return;
  if (props.maxLength === undefined || next.length <= props.maxLength) setUserText(next);
}
watch([() => props.conversationKey, () => props.editing], () => { preedit.value = undefined; });

let pendingEdit: string | undefined;
function setUserText(next: string): void {
  // Some hosts send a final input with the same value immediately after compositionend.
  if (next === (pendingEdit ?? value.value)) return;
  value.value = next;
  pendingEdit = next;
  void nextTick(() => { pendingEdit = undefined; });
  emit("user-input", next);
}
const userText = computed({ get: () => value.value, set: setUserText });
const {
  editingBlocked, submissionBlocked, disabledReason, status, showReply, showContext, hasUploading,
  replyPreviewWarn, replyTitle, sendTitle, stripKey,
} = useComposerContext(props, voicePanelOpen, () => {
  closePanels();
  focusInput(props.editing);
});
const { stripSlot, resizeInput } = useComposerMotion(root, inputExpanded, stripKey, () => props.conversationKey);
const canSend = computed(() => preedit.value === undefined && !submissionBlocked.value && value.value.trim().length > 0);
// Clearing the last inline emoji must not replace a focused phone editor.
const inlineEmojiEditor = computed<boolean>(previous =>
  /\[[a-z][a-z0-9_]*\]/.test(value.value) || (previous === true && mobilePanels.value && inputFocused.value));
const useRichEditor = computed(() => !props.editing && (richActive.value || sendAsRichDoc.value || inlineEmojiEditor.value));
const expandedToolbar = computed(() => props.toolbarPresentation === "expanded");
const inputPlaceholder = computed(
  () => props.placeholder || (props.editing ? t("composer.editingPlaceholder") : props.targetName ? t("composer.sendToTarget", { name: props.targetName }) : t("composer.messagePlaceholder")),
);
// Disabling the focused textarea would dismiss the phone keyboard while the host saves.
const keepEditFocus = computed(() => mobilePanels.value && inputFocused.value &&
  props.editing && props.sending && !props.disabled && !props.readOnly);
const composerInputProps = computed(() => ({
  spellcheck: false,
  autocomplete: "off",
  autocapitalize: "off",
  autocorrect: "off",
  inputmode: "text",
  "aria-readonly": keepEditFocus.value || undefined,
  onBeforeinput: keepEditFocus.value ? (event: Event) => event.preventDefault() : undefined,
  "aria-label": editingBlocked.value ? props.statusHint || inputPlaceholder.value : inputPlaceholder.value,
} as const));

// ── File drop (host receives the files; the composer only hosts the target) ──
const drop = useFileDrop({
  enabled: () => props.fileDropEnabled,
  accepts: () => props.fileDropEnabled && !props.fileDropBlocked && !submissionBlocked.value,
  onFiles: (files) => emit("files-drop", files),
});
const dragActive = drop.active;

const {
  emojiToolAvailable, mentionToolAvailable, voiceToolAvailable, imageToolAvailable, richTextToolAvailable,
  richActive, moreActions, moreAvailable,
} = useComposerTools(props, t, voiceAvailable, disabledReason);

// ── Voice (capture through the injected adapter; preview / confirm in the panel) ──
const voice = useComposerVoice(props, {
  t, root, editingBlocked, showReply, mobilePanels, voiceToolAvailable, voicePanelOpen,
  closePanels: () => closePanels(),
  onCancel: () => emit("voice-cancel"),
  onSend: (payload) => emit("send-voice", payload),
});

const { recorder, voiceError, voiceSubmitting, hint, holding, phone, cancelling } = voice;

// ── Panel choreography ─────────────────────────────────────────────────────
const { closePanels, onPanelEscape, toggle, toggleInputExpanded, toggleRichMode, build } = useComposerPanels(props, {
  root, mobilePanels, editingBlocked, resolvedActivePanel, setActivePanel, voicePanelOpen, inputExpanded, resizeInput,
  emojiToolAvailable, mentionToolAvailable, voiceToolAvailable, imageToolAvailable, richTextToolAvailable, moreAvailable, moreActions,
  showVoiceHint: voice.showVoiceHint, drop,
  // Set up further down; the panels only call them after setup.
  closeMention: () => closeMention(),
  mentionMenuOpen: () => mentionMenuOpen.value,
  touchKeyboard: () => touchKeyboard(),
  dismissTouchKeyboard: () => dismissTouchKeyboard(),
  focusInput: () => focusInput(),
  onToggleRichMode: (enabled) => emit("toggle-rich-mode", enabled),
  onBuild: (intent) => emit("build", intent),
  onCameraError: (reason) => emit("camera-error", reason),
  onFiles: (files) => emit("files-drop", files, "picker"),
});

function pasteImage(event: ClipboardEvent) {
  if (!props.imagePasteEnabled || !imageToolAvailable.value || submissionBlocked.value || props.editing) return;
  const file = Array.from(event.clipboardData?.files ?? []).find(file => file.type.startsWith("image/"));
  if (!file) return;
  event.preventDefault();
  event.stopPropagation();
  emit("image-paste", file);
}

// P6-4: on a pointer layout the emoji and "+" panels open upward from their own key.
const { popover, anchor: popoverAnchor } = useComposerPopover({ root, resolvedActivePanel, mobilePanels });

// ── Editor ─────────────────────────────────────────────────────────────────
const {
  richFormatState, inputFocused, richInputRef, inputRows, textarea, touchKeyboard,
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
  pickerPanelActive,
  mobilePanels,
  inputExpanded,
  closePanels,
});
// P6-1: one row until the draft no longer fits beside the buttons (or holds a line break).
const rowMeasure = ref<HTMLElement | null>(null);
const { twoRows: isMultiline } = useComposerRows({
  root, measure: rowMeasure, value, isWide,
  layoutKey: () => [richActive.value, useRichEditor.value, inputExpanded.value, expandedToolbar.value, emojiToolAvailable.value,
    mentionToolAvailable.value, voiceToolAvailable.value, imageToolAvailable.value, richTextToolAvailable.value, moreAvailable.value],
});
const tray = useComposerTray(mobilePanels, () => {
  if (editingBlocked.value) return null;
  return mentionMenuOpen.value ? "mention" : resolvedActivePanel.value;
}, inputFocused, () => props.conversationKey);
const { focusLine } = useComposerFocusLine(root, inputFocused);
const inputExpandTitle = computed(() => (inputExpanded.value ? t("composer.collapseInput") : t("composer.expandInput")));
function onInputFocus(): void {
  inputFocused.value = true;
  if (!touchKeyboard()) return;
  if (resolvedActivePanel.value || (mentionMenuOpen.value && (mobilePanels.value || !typedMentionContext.value))) closePanels();
}

useDraftSelection(props, value, textarea, richInputRef, root);

const {
  mentionsEveryone, mentionPickerRef, typedMentionContext, typedMentionQuery, pickerCandidates,
  closeMention, openMentionPicker, onMentionPick,
} = useComposerMentions(props, {
  t,
  mentionMenuOpen,
  mobilePanels,
  root,
  value,
  userEditPending: () => pendingEdit !== undefined,
  useRichEditor,
  editingBlocked,
  mentionToolAvailable,
  setActivePanel,
  textarea,
  touchKeyboard,
  dismissTouchKeyboard,
  focusInput,
  insertAtCursor,
});

const { submit, handleKeydown } = useComposerKeyboard(props, {
  root, value, canSend, useRichEditor, inputExpanded, resolvedActivePanel, setActivePanel, showReply,
  textarea, touchKeyboard, focusInput, closeMention, mentionMenuOpen, typedMentionContext, mentionPickerRef,
  onSend(text) {
    formatStrip.value?.closeLevels();
    if (props.conversationKey) props.draftSelections?.delete(props.conversationKey);
    if (mentionsEveryone()) emit("send", text, true);
    else emit("send", text);
  },
  onClearEdit: () => emit("clear-edit"),
  onClearReply: () => emit("clear-reply"),
});

defineExpose({
  focus: focusInput,
  insertAtCursor,
  resetInput,
});

watch(useRichEditor, (enabled) => {
  preedit.value = undefined;
  if (enabled && inputFocused.value) focusInput();
});
</script>

<template>
  <footer
    ref="root"
    class="composer composer-studio"
    :aria-busy="sending || hasUploading"
    @keydown.capture="preedit === undefined && !$event.isComposing && $event.keyCode !== 229 && onPanelEscape($event)"
    @dragenter="drop.onDragEnter"
    @dragleave="drop.onDragLeave"
    @dragover="drop.onDragOver"
    @drop="drop.onDrop"
    @paste.capture="pasteImage"
    :class="{
      'composer--expanded': Boolean(resolvedActivePanel || pickerPanelActive),
      'composer--format': richActive,
      'composer--input-expanded': inputExpanded,
      // The root says it too, so the rule that needs it does not have to ask `:has()` — an engine
      // without `:has()` drops the whole selector list, taking the class-based half with it.
      'composer--multiline': isMultiline,
      'composer--voice-recording': recorder.recording.value,
      // The mouse recording cue is up (ComposerVoiceCue `is-mouse`): its key stays lit.
      'composer--voice-mouse': holding && !hint && !recorder.requestPending.value && !phone,
      'composer--voice-cancel': cancelling,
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
      'composer--focus-pointer': focusLine === 'pointer',
      'composer--focus-keyboard': focusLine === 'keyboard',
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
      @click.self="focusInput()"
    >
      <div v-if="dragActive" class="composer-drop-hint" role="status">{{ t('composer.dropFiles') }}</div>
      <section v-if="status" class="composer-status-hint" role="status">
        <span
          class="composer-status-hint__dot"
          :class="{ 'composer-status-hint__dot--pulse': statusHintPulse }"
        />
        <span>{{ status }}</span>
      </section>

      <div ref="stripSlot" class="composer-strip-slot">
        <div v-if="editing" class="composer-reply-strip composer-reply-strip--edit">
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
        ref="formatStrip"
        :state="richFormatState"
        :disabled="editingBlocked"
        :image-disabled-reason="disabledReason"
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
          @compositionstart.capture="trackComposition"
          @input.capture="trackComposition"
          @compositionend.capture="finishComposition"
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
            @keydown="preedit === undefined && handleKeydown($event)"
            @update:model-value="setUserText"
          />
          <n-input
            v-else
            :value="preedit ?? value"
            class="composer-input"
            type="textarea"
            :disabled="editingBlocked && !keepEditFocus"
            :maxlength="maxLength"
            :autosize="inputRows"
            :input-props="composerInputProps"
            :placeholder="inputPlaceholder"
            @focus="onInputFocus"
            @blur="inputFocused = false"
            @keydown="preedit === undefined && handleKeydown($event)"
            @update:value="setPlainText"
          />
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
            <FlareIcon :name="inputExpanded ? 'collapse' : 'expand'" :size="phoneToolbar ? 'lg' : 'md'" />
          </button>
          <span ref="rowMeasure" class="composer-row-measure" aria-hidden="true" />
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
            <FlareIcon :name="inputExpanded ? 'collapse' : 'expand'" />
          </template>
        </n-button>
        <n-button v-if="emojiToolAvailable" circle quaternary class="composer-toolbar__emoji" :aria-expanded="mediaPanelActive" :title="t('composer.emoji')" :aria-label="t('composer.emoji')" :class="{ 'is-selected': resolvedActivePanel === 'emoji' }" :disabled="editingBlocked" @click="toggle('emoji')">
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
          :aria-label="t('composer.voice')"
          :aria-description="voice.description.value"
          :class="{ 'is-selected': voicePanelOpen || holding || hint }"
          :disabled="editingBlocked || sending || voiceSubmitting"
          v-bind="voice.bindings"
        >
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="MicOutline" /></template>
        </n-button>
        <n-button v-if="imageToolAvailable" circle quaternary class="composer-toolbar__image" :title="disabledReason || t('composer.image')" :aria-label="t('composer.image')" :aria-description="disabledReason" :disabled="editingBlocked || sendBlocked" @click="build('image')">
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="ImageOutline" /></template>
        </n-button>
        <n-button v-if="richTextToolAvailable" circle quaternary class="composer-toolbar__rich" :title="t('composer.richText')" :aria-label="t('composer.richText')" :class="{ 'is-selected': richActive }" :disabled="editingBlocked" @click="toggleRichMode">
          <template #icon><n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="TextOutline" /></template>
        </n-button>
        <n-button v-if="moreAvailable" circle quaternary class="composer-toolbar__more" :title="t('common.more')" :aria-label="t('common.more')" :class="{ 'is-selected': resolvedActivePanel === 'more' }" :aria-expanded="resolvedActivePanel === 'more'" :disabled="editingBlocked" @click="toggle('more')">
          <template #icon>
            <n-icon aria-hidden="true" size="var(--studio-action-glyph)" :component="resolvedActivePanel === 'more' ? CloseOutline : AddOutline" />
          </template>
        </n-button>
        <FlareComposerSendButton
          class="composer-toolbar__send"
          :active="canSend && !sending"
          :aria-busy="sending"
          :label="sendTitle"
          :title="disabledReason || sendTitle"
          :aria-description="disabledReason"
          @send="preedit === undefined && submit()"
        />
      </div>
      </div>
    </div>

    <div ref="tray" class="composer-tray">
      <section
        v-if="!editingBlocked && ((mentionMenuOpen && mentionToolAvailable) || (mediaPanelActive && emojiToolAvailable && $slots['media-panel']))"
        class="composer-surface"
        :class="{ 'composer-media-surface': mobilePanels || !mentionMenuOpen, 'composer-popover': popover }"
        :style="popover ? popoverAnchor : undefined"
        :aria-label="t(mentionMenuOpen ? 'composer.mention' : 'composer.emoji')"
      >
        <FlareMentionPicker
          v-if="mentionMenuOpen"
          ref="mentionPickerRef"
          :class="{ 'composer-mention-menu': !mobilePanels }"
          :docked="mobilePanels"
          :candidates="pickerCandidates"
          :editor-query="typedMentionQuery"
          :allow-everyone="capabilities?.mentionEveryone !== false"
          :search-placeholder="t('composer.searchMembers')"
          :everyone-label="t('common.everyone')"
          :empty-text="t('composer.noResults')"
          @select="onMentionPick"
          @close="closePanels(); if (!mobilePanels) focusInput()"
        />
        <slot v-else name="media-panel" :sendBlocked="submissionBlocked" :disabledReason="disabledReason" />
      </section>
      <ComposerMoreSurface
        v-if="resolvedActivePanel === 'more' && moreAvailable && !editingBlocked"
        :actions="moreActions"
        :loading="actionsLoading"
        :form-factor="mobilePanels ? 'mobile' : 'desktop'"
        :search-visible="moreSearchVisible"
        :close-visible="moreCloseVisible"
        :class="{ 'composer-popover': popover }"
        :style="popover ? popoverAnchor : undefined"
        @select="build($event.id)"
        @close="closePanels"
      />
    </div>
    <ComposerVoiceCue
      v-if="hint || holding"
      :hint="hint" :phone="phone" :cancelling="cancelling" :offline="sendBlocked" :recorder="recorder"
    />
    <ComposerVoicePanel
      :key="conversationKey"
      v-if="voicePanelOpen && voiceToolAvailable"
      :recorder="recorder"
      :submitting="voiceSubmitting || sending"
      :send-blocked="sendBlocked"
      :send-label="sendTitle"
      @start="voice.start"
      @pause="recorder.pause()"
      @resume="voice.resume"
      @discard="voice.discard()"
      @send="voice.sendVoicePreview"
      @close="voice.discard()"
      @preview-failed="voice.showVoiceError(t('composer.voicePreviewFailed'))"
      @preview-started="voice.showVoiceError('')"
      @too-short="voice.showVoiceError(t('composer.voiceTooShort'))"
    />
    <p v-if="voiceError" class="composer-voice-error" role="status">{{ voiceError }}</p>
  </footer>
</template>

<style scoped src="./composer-studio.css"></style>
