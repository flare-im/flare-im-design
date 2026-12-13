import { ref, watch, type ComputedRef, type Ref } from "vue";
import { useVoiceRecorder, type VoiceRecordingPayload } from "../../../composables/composer/useVoiceRecorder";
import { useFlareVoiceRecorderAdapter } from "../../../composables/composer/voiceRecorder";
import type { useFlareI18n } from "../../../shared/i18n/useFlareI18n";

/** The composer's voice capture: through the injected adapter, with preview and confirm in the voice panel. */
export function useComposerVoice(
  props: {
    readonly sendBlocked?: boolean;
    readonly sending?: boolean;
    readonly sendVoiceHandler?: (payload: VoiceRecordingPayload) => void | Promise<void>;
  },
  context: {
    t: ReturnType<typeof useFlareI18n>["t"];
    editingBlocked: ComputedRef<boolean>;
    voicePanelOpen: Ref<boolean>;
    inputExpanded: Ref<boolean>;
    setActivePanel: (panel: null) => void;
    onCancel: () => void;
    onSend: (payload: VoiceRecordingPayload) => void;
  },
) {
  const { t, editingBlocked, voicePanelOpen, inputExpanded, setActivePanel } = context;
  const voiceError = ref("");
  function showVoiceError(text: string): void {
    voiceError.value = text;
  }
  const recorder = useVoiceRecorder({
    adapter: useFlareVoiceRecorderAdapter(),
    onError: (kind) => showVoiceError(t(({
      unsupported: "composer.recordingUnavailable",
      permissionDenied: "composer.microphonePermissionDenied",
      microphoneMissing: "composer.microphoneMissing",
      microphoneBusy: "composer.microphoneBusy",
      microphone: "composer.microphoneUnavailable",
      failed: "composer.voiceFailed",
    } as const)[kind])),
  });
  const voiceSubmitting = ref(false);
  let voiceGeneration = 0;
  function cancelVoiceRecording(): void {
    voiceError.value = "";
    voiceGeneration += 1;
    if (recorder.cancel()) context.onCancel();
  }
  async function startVoiceRecording(): Promise<void> {
    if (editingBlocked.value || props.sendBlocked || props.sending) return;
    voiceError.value = "";
    setActivePanel(null);
    inputExpanded.value = false;
    await recorder.start();
  }
  function resumeVoiceRecording(): void { voiceError.value = ""; recorder.resume(); }
  async function sendVoicePreview(): Promise<void> {
    if (!recorder.preview.value || editingBlocked.value || props.sendBlocked || props.sending || voiceSubmitting.value) return;
    voiceError.value = "";
    if (recorder.elapsedMs.value < 250) { showVoiceError(t("composer.voiceTooShort")); return; }
    const generation = voiceGeneration;
    voiceSubmitting.value = true;
    try {
      await recorder.finalize();
      if (generation !== voiceGeneration || !recorder.preview.value || editingBlocked.value || props.sendBlocked) return;
      const payload = recorder.preview.value;
      if (props.sendVoiceHandler) await props.sendVoiceHandler(payload);
      else context.onSend(payload);
      if (generation === voiceGeneration) {
        recorder.clearPreview();
        cancelVoiceRecording();
        voicePanelOpen.value = false;
      }
    } catch {
      if (generation === voiceGeneration) showVoiceError(t("composer.voiceFailed"));
    } finally {
      voiceSubmitting.value = false;
    }
  }
  // P6-7: at the limit the recorder pauses itself; once its clip settles it goes out like the send key, and
  // the panel folds away on success. A failed send keeps the clip for a manual retry (no second automatic try).
  watch(recorder.preview, (clip) => {
    if (clip && recorder.atLimit.value && voicePanelOpen.value) void sendVoicePreview();
  });
  return { voiceError, showVoiceError, recorder, voiceSubmitting, cancelVoiceRecording, startVoiceRecording, resumeVoiceRecording, sendVoicePreview };
}
