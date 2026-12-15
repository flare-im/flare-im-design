import { computed, onBeforeUnmount, onMounted, ref, type ComputedRef, type Ref } from "vue";
import type { FlareVoiceCaptureSession, FlareVoiceRecorderAdapter } from "./voiceRecorder";

export interface VoiceRecordingPayload {
  blob: Blob;
  durationMs: number;
  mimeType: string;
  fileName: string;
}

export type VoiceRecorderErrorKind = "unsupported" | "permissionDenied" | "microphoneMissing" | "microphoneBusy" | "microphone" | "failed";

export interface UseVoiceRecorderOptions {
  adapter: FlareVoiceRecorderAdapter;
  /** Hard cap; recording pauses itself at the cap. */
  maxMs?: number;
  /** Chunk cadence handed to the capture session. */
  timesliceMs?: number;
  onError?: (kind: VoiceRecorderErrorKind) => void;
}

export interface VoiceRecorder {
  recording: Ref<boolean>;
  paused: Ref<boolean>;
  /** A microphone request is in flight (permission prompt). */
  requestPending: Ref<boolean>;
  elapsedMs: Ref<number>;
  levels: ComputedRef<number[]>;
  preview: Ref<VoiceRecordingPayload | null>;
  previewUrl: Ref<string>;
  /** A capture session exists (recording or paused), so resume is possible. */
  hasSession: ComputedRef<boolean>;
  atLimit: ComputedRef<boolean>;
  maxMs: number;
  start(): Promise<void>;
  pause(): void;
  resume(): void;
  /** Stop capturing and settle the preview; resolves once the final chunk landed. */
  finalize(): Promise<void>;
  /** Drop everything (session, preview, timers). Returns whether anything was dropped. */
  cancel(): boolean;
  clearPreview(): void;
}

function fileExtension(mimeType: string): string {
  if (/mp4|m4a/i.test(mimeType)) return "m4a";
  if (/mpeg|mp3/i.test(mimeType)) return "mp3";
  if (/ogg/i.test(mimeType)) return "ogg";
  return "webm";
}

/**
 * Recording state machine of the composer voice panel: acquire → record ⇄ pause
 * → preview → finalize / cancel. Every async callback is guarded by a request
 * token so a session dismissed while the permission prompt was open, or late
 * chunks from a cancelled session, never leak into the next one.
 */
export function createVoiceRecorder(options: UseVoiceRecorderOptions & {
  onLimit?: () => void;
  onPrompt?: () => void;
}): VoiceRecorder {
  const maxMs = options.maxMs ?? 65_000;
  const timesliceMs = options.timesliceMs ?? 250;
  const recording = ref(false);
  const paused = ref(false);
  const requestPending = ref(false);
  const elapsedMs = ref(0);
  const peaks = ref<number[]>([]);
  const levels = computed(() => {
    const samples = peaks.value;
    const bars = Array<number>(32).fill(0);
    if (!paused.value) {
      const tail = samples.slice(-bars.length);
      return bars.slice(tail.length).concat(tail);
    }
    if (samples.length <= bars.length) return samples.slice();
    samples.forEach((peak, i) => {
      const index = Math.floor(i * bars.length / samples.length);
      bars[index] = Math.max(bars[index], peak);
    });
    return bars;
  });
  const preview = ref<VoiceRecordingPayload | null>(null);
  const previewUrl = ref("");
  const sessionPresent = ref(false);

  let session: FlareVoiceCaptureSession | null = null;
  let chunks: BlobPart[] = [];
  let startedAt = 0;
  let accumulatedMs = 0;
  let timer: ReturnType<typeof setInterval> | undefined;
  let deadline: ReturnType<typeof setTimeout> | undefined;
  let request = 0;
  let acquisition: AbortController | undefined;
  let finalizeResolve: (() => void) | undefined;

  const hasSession = computed(() => sessionPresent.value);
  const atLimit = computed(() => elapsedMs.value >= maxMs);

  function clearTimer(): void {
    if (timer !== undefined) clearInterval(timer);
    clearTimeout(deadline);
    timer = undefined;
  }
  function tick(): void {
    elapsedMs.value = Math.min(maxMs, accumulatedMs + Date.now() - startedAt);
    if (elapsedMs.value >= maxMs && recording.value) {
      pause();
      options.onLimit?.();
    }
  }
  function startTimer(): void {
    clearTimer();
    timer = setInterval(tick, 100);
    deadline = setTimeout(tick, maxMs - accumulatedMs);
  }
  function clearPreview(): void {
    if (previewUrl.value) URL.revokeObjectURL(previewUrl.value);
    previewUrl.value = "";
    preview.value = null;
  }
  function settlePreview(mimeType: string): void {
    const blob = new Blob(chunks, { type: mimeType || "audio/webm" });
    if (!blob.size) return;
    clearPreview();
    preview.value = {
      blob,
      durationMs: elapsedMs.value,
      mimeType: blob.type,
      fileName: `voice-${Date.now()}.${fileExtension(blob.type)}`,
    };
    previewUrl.value = URL.createObjectURL(blob);
  }
  function dropSession(): void {
    session?.release();
    session = null;
    sessionPresent.value = false;
    chunks = [];
    peaks.value = [];
    startedAt = 0;
    accumulatedMs = 0;
    recording.value = false;
    paused.value = false;
    elapsedMs.value = 0;
    clearTimer();
  }

  async function start(): Promise<void> {
    if (recording.value || session || requestPending.value) return;
    const mine = ++request;
    requestPending.value = true;
    clearPreview();
    if (!options.adapter.isSupported()) {
      requestPending.value = false;
      options.onError?.("unsupported");
      return;
    }
    try {
      acquisition = new AbortController();
      const opened = await options.adapter.open(acquisition.signal);
      if (mine !== request) { opened.release(); return; }
      if (opened.prompted && options.onPrompt) {
        opened.release();
        options.onPrompt();
        return;
      }
      session = opened;
      sessionPresent.value = true;
      chunks = [];
      accumulatedMs = 0;
      elapsedMs.value = 0;
      paused.value = false;
      peaks.value = [];
      opened.onPeak?.(peak => {
        if (mine === request && recording.value && peaks.value.length < Math.ceil(maxMs / 100)) peaks.value.push(peak);
      });
      opened.onData((chunk) => {
        if (mine !== request) return;
        chunks.push(chunk);
        if (paused.value) settlePreview(opened.mimeType);
      });
      opened.onStop(() => {
        if (mine !== request) return;
        opened.release();
        clearTimer();
        recording.value = false;
        session = null;
        sessionPresent.value = false;
        settlePreview(opened.mimeType);
        finalizeResolve?.();
        finalizeResolve = undefined;
      });
      function inputLost(reason: "failed" | "microphone") {
        if (mine !== request || session !== opened) return;
        // Losing a device invalidates resume, not the audio already captured.
        if (recording.value) freeze();
        options.onError?.(reason);
        if (opened.state !== "inactive") opened.stop();
      }
      opened.onError(() => inputLost("failed"));
      opened.onEnded(() => inputLost("microphone"));
      opened.start(timesliceMs);
      startedAt = Date.now();
      recording.value = true;
      startTimer();
    } catch (error) {
      if (mine !== request) return;
      dropSession();
      // Use the capture API's structured reason, never the browser's raw text.
      // Other host adapters may only report an unknown capture failure.
      const name = error && typeof error === "object" && "name" in error ? error.name : undefined;
      options.onError?.(name === "NotSupportedError" ? "unsupported"
        : name === "NotAllowedError" ? "permissionDenied"
        : name === "NotFoundError" ? "microphoneMissing"
          : name === "NotReadableError" ? "microphoneBusy" : "microphone");
    } finally {
      if (mine === request) {
        acquisition = undefined;
        requestPending.value = false;
      }
    }
  }

  function freeze(): void {
    accumulatedMs += Date.now() - startedAt;
    elapsedMs.value = Math.min(maxMs, accumulatedMs);
    recording.value = false;
    paused.value = true;
    clearTimer();
  }

  function pause(): void {
    if (!session || session.state !== "recording") return;
    freeze();
    session.pause();
    session.requestData();
  }

  function resume(): void {
    if (!session || session.state !== "paused" || atLimit.value) return;
    clearPreview();
    session.resume();
    startedAt = Date.now();
    paused.value = false;
    recording.value = true;
    startTimer();
  }

  async function finalize(): Promise<void> {
    if (!session || session.state === "inactive") return;
    const active = session;
    await new Promise<void>((resolve) => {
      finalizeResolve = resolve;
      active.stop();
    });
  }

  function cancel(): boolean {
    const had = Boolean(session || preview.value || requestPending.value);
    request += 1;
    acquisition?.abort();
    acquisition = undefined;
    requestPending.value = false;
    session?.stop();
    dropSession();
    clearPreview();
    finalizeResolve?.();
    finalizeResolve = undefined;
    return had;
  }

  return { recording, paused, requestPending, elapsedMs, levels, preview, previewUrl, hasSession, atLimit, maxMs, start, pause, resume, finalize, cancel, clearPreview };
}

export function useVoiceInterruption(leavePage: () => void): void {
  function visibilityChanged(): void {
    if (document.hidden) leavePage();
  }
  onMounted(() => {
    document.addEventListener("visibilitychange", visibilityChanged);
    window.addEventListener("pagehide", leavePage);
    window.addEventListener("blur", leavePage);
  });
  onBeforeUnmount(() => {
    document.removeEventListener("visibilitychange", visibilityChanged);
    window.removeEventListener("pagehide", leavePage);
    window.removeEventListener("blur", leavePage);
  });
}

export function useVoiceRecorder(options: UseVoiceRecorderOptions): VoiceRecorder {
  const recorder = createVoiceRecorder(options);
  useVoiceInterruption(() => {
    if (recorder.requestPending.value) recorder.cancel();
    else recorder.pause();
  });
  onBeforeUnmount(() => recorder.cancel());
  return recorder;
}

export function formatVoiceDuration(ms: number): string {
  const totalSeconds = Math.max(0, Math.floor(ms / 1000));
  const minutes = Math.floor(totalSeconds / 60);
  const seconds = `${totalSeconds % 60}`.padStart(2, "0");
  // P6-7: 0:08, the way every kit writes a voice length.
  return `${minutes}:${seconds}`;
}
