import { computed, nextTick, onBeforeUnmount, ref, shallowRef, watch, type ComputedRef, type Ref } from "vue";
import { createVoiceRecorder, useVoiceInterruption, type VoiceRecordingPayload } from "../../../composables/composer/useVoiceRecorder";
import { useFlareVoiceRecorderAdapter } from "../../../composables/composer/voiceRecorder";
import type { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import { canFocusFlareModalTarget } from "../../../shared/useModalSurface";
import { useVoicePress } from "./voice-press";

export function useComposerVoice(
  props: {
    readonly sendBlocked?: boolean;
    readonly sending?: boolean;
    readonly editing?: boolean;
    readonly replyId?: string;
    readonly conversationKey?: string;
    readonly draftSelections?: object;
    readonly sendVoiceHandler?: (payload: VoiceRecordingPayload) => void | Promise<void>;
  },
  context: {
    t: ReturnType<typeof useFlareI18n>["t"];
    root: Ref<HTMLElement | null>;
    editingBlocked: ComputedRef<boolean>;
    showReply: ComputedRef<boolean>;
    mobilePanels: ComputedRef<boolean>;
    voiceToolAvailable: ComputedRef<boolean>;
    voicePanelOpen: Ref<boolean>;
    closePanels: () => void;
    onCancel: () => void;
    onSend: (payload: VoiceRecordingPayload) => void;
  },
) {
  const { t, root, editingBlocked, voicePanelOpen, mobilePanels, voiceToolAvailable } = context;
  const adapter = useFlareVoiceRecorderAdapter();
  const conflict = computed(() => props.editing || props.replyId || context.showReply.value);
  const unavailable = computed(() => editingBlocked.value || !voiceToolAvailable.value);

  function draft() {
    const error = ref("");
    const recorder = createVoiceRecorder({
      adapter,
      onPrompt() {
        press.reset();
        voicePanelOpen.value = false;
        press.showHint(t("voicePress.tryAgain"));
      },
      onLimit: finish,
      onError(kind) {
        error.value = t(({
          unsupported: "composer.recordingUnavailable",
          permissionDenied: "composer.microphonePermissionDenied",
          microphoneMissing: "composer.microphoneMissing",
          microphoneBusy: "composer.microphoneBusy",
          microphone: "composer.microphoneUnavailable",
          failed: "composer.voiceFailed",
        } as const)[kind]);
        if (recorder === current.value.recorder) {
          press.reset();
          current.value.generation++;
          if (recorder.paused.value && !conflict.value) voicePanelOpen.value = true;
        }
      },
    });
    return { recorder, error, submitting: ref(false), generation: 0 };
  }
  const retained = new Map<string, ReturnType<typeof draft>>();
  const current = shallowRef(draft());
  const recorder = computed(() => current.value.recorder);
  const voiceSubmitting = computed(() => current.value.submitting.value);
  const voiceError = computed(() => current.value.error.value);
  function showVoiceError(text: string) { current.value.error.value = text; }

  const tip = (phone: boolean) => phone ? t("voicePress.phone") : t("voicePress.pointer");
  const press = useVoicePress(mobilePanels, {
    blocked: () => unavailable.value || !!props.sending || voiceSubmitting.value || voicePanelOpen.value || document.hidden,
    tip, start, release: finish, interrupt,
    cancel: () => discard(t("voicePress.cancelled")),
  });
  function focusMic() {
    void nextTick(() => {
      const key = root.value?.querySelector<HTMLButtonElement>(".composer-toolbar__voice");
      if (key && canFocusFlareModalTarget(key)) key.focus({ preventScroll: true });
    });
  }
  function showVoiceHint() {
    focusMic();
    press.showHint();
  }
  function discard(message?: string) {
    press.reset();
    current.value.generation++;
    showVoiceError("");
    if (recorder.value.cancel()) context.onCancel();
    if (voicePanelOpen.value) focusMic();
    voicePanelOpen.value = false;
    if (message) press.showHint(message);
  }
  function start() {
    if (unavailable.value || props.sending || document.hidden || voiceSubmitting.value) return;
    // Do not evict an unsent clip to make room for a new recording.
    if (conflict.value || retained.size >= 8) {
      press.reset();
      press.showHint(t(conflict.value ? "voicePress.finish" : "voicePress.draftsFull"));
      return;
    }
    context.closePanels();
    showVoiceError("");
    voicePanelOpen.value = !press.holding.value;
    void recorder.value.start();
  }
  function resume() {
    if (conflict.value || unavailable.value || props.sending || document.hidden || voiceSubmitting.value) return;
    showVoiceError("");
    recorder.value.resume();
  }
  function interrupt() {
    press.reset();
    current.value.generation++;
    const active = recorder.value;
    if (active.requestPending.value) {
      active.cancel();
      voicePanelOpen.value = false;
    } else {
      active.pause();
      if (active.paused.value) voicePanelOpen.value = !conflict.value;
    }
  }
  function finish() {
    if (document.hidden || conflict.value || unavailable.value) return interrupt();
    if (press.cancelling.value) return discard(t("voicePress.cancelled"));
    const active = recorder.value;
    if (active.requestPending.value) return discard();
    press.reset();
    active.pause();
    if (!active.paused.value) return;
    if (active.elapsedMs.value < 250) return discard(t("voicePress.short"));
    if (props.sendBlocked || props.sending) voicePanelOpen.value = true;
    else void sendVoicePreview();
  }

  async function sendVoicePreview() {
    const owner = current.value;
    const key = props.conversationKey;
    const { recorder: active, generation, submitting, error } = owner;
    const blocked = () => conflict.value || unavailable.value || props.sendBlocked || props.sending || document.hidden;
    if (!active.paused.value || submitting.value || blocked()) return;
    if (active.elapsedMs.value < 250) return showVoiceError(t("composer.voiceTooShort"));
    error.value = "";
    submitting.value = true;
    try {
      // requestData is asynchronous. Only the final stop event owns the complete blob.
      await active.finalize();
      if (owner !== current.value || generation !== owner.generation || blocked()) return;
      const payload = active.preview.value;
      if (!payload) { error.value = t("composer.voiceFailed"); return; }
      if (props.sendVoiceHandler) await props.sendVoiceHandler(payload);
      else context.onSend(payload);
      // The host accepted this clip. Even a conversation change cannot make it retryable.
      active.cancel();
      if (key && retained.get(key) === owner) retained.delete(key);
      if (owner === current.value) {
        if (voicePanelOpen.value) focusMic();
        voicePanelOpen.value = false;
      }
    } catch {
      error.value = t("voicePress.failed");
    } finally {
      submitting.value = false;
      if (current.value === owner && active.paused.value && !conflict.value) voicePanelOpen.value = true;
    }
  }

  useVoiceInterruption(interrupt);
  watch(() => props.sendBlocked, offline => {
    if (offline && !press.holding.value) interrupt();
  });
  watch(conflict, blocked => {
    if (blocked) interrupt();
    else if (recorder.value.paused.value) voicePanelOpen.value = true;
  });
  watch(() => props.conversationKey, (key, previous) => {
    interrupt();
    if (previous && key && recorder.value.paused.value) retained.set(previous, current.value);
    else recorder.value.cancel();
    current.value = key && retained.get(key) || draft();
    if (key) retained.delete(key);
    voicePanelOpen.value = recorder.value.paused.value && !conflict.value;
  });
  function clearDrafts() {
    press.reset();
    for (const old of retained.values()) old.recorder.cancel();
    retained.clear();
    current.value.generation++;
    recorder.value.cancel();
    showVoiceError("");
    voicePanelOpen.value = false;
  }
  watch(() => props.draftSelections, clearDrafts);
  watch(unavailable, blocked => { if (blocked) discard(); });
  onBeforeUnmount(clearDrafts);
  return {
    ...press, recorder, voiceError, voiceSubmitting, showVoiceError, showVoiceHint,
    start, resume, discard, sendVoicePreview,
    description: computed(() => [tip(mobilePanels.value), mobilePanels.value ? t("voicePress.slide") : t("voicePress.move"), t("voicePress.keyboard")].join(" ")),
  };
}
