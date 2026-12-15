import { inject, provide, type InjectionKey } from "vue";

/**
 * Voice capture is a runtime concern (microphone permission, codec, browser
 * MediaRecorder / a native bridge), so the composer never touches it directly.
 * It talks to this adapter; the default is the web implementation below and a
 * host (Tauri, tests, a native shell) provides its own through
 * `provideFlareVoiceRecorder`.
 */
export type FlareVoiceCaptureState = "inactive" | "recording" | "paused";

export interface FlareVoiceCaptureSession {
  /** A system prompt consumed the press that acquired this input. */
  readonly prompted?: boolean;
  /** MIME type of the produced chunks (may only be known after the first chunk). */
  readonly mimeType: string;
  readonly state: FlareVoiceCaptureState;
  start(timesliceMs: number): void;
  pause(): void;
  resume(): void;
  /** Flush a chunk now (used to build a preview while paused). */
  requestData(): void;
  /** Stop capturing; `onStop` fires once the last chunk is delivered. */
  stop(): void;
  /** Optional 100 ms PCM peaks, normalized to 0–1. */
  onPeak?(callback: (peak: number) => void): void;
  onData(callback: (chunk: BlobPart) => void): void;
  onStop(callback: () => void): void;
  onError(callback: () => void): void;
  /** The input device went away (unplugged, revoked). */
  onEnded(callback: () => void): void;
  /** Release the input device. Safe to call more than once. */
  release(): void;
}

export interface FlareVoiceRecorderAdapter {
  /** Whether capture can be attempted at all in this runtime. */
  isSupported(): boolean;
  /** Acquire the microphone; rejects on permission denial or device errors. */
  open(signal?: AbortSignal): Promise<FlareVoiceCaptureSession>;
}

const PREFERRED_MIME_TYPES = ["audio/webm;codecs=opus", "audio/webm", "audio/mp4"];

function preferredMimeType(): string {
  if (typeof MediaRecorder === "undefined" || typeof MediaRecorder.isTypeSupported !== "function") return "";
  return PREFERRED_MIME_TYPES.find((candidate) => MediaRecorder.isTypeSupported(candidate)) ?? "";
}

/** A host may supply an owned audio stream (for example a local acceptance source). */
export interface FlareWebVoiceRecorderOptions {
  acquire?: () => Promise<{ stream: MediaStream; release?: () => void }>;
}

/** Browser MediaRecorder over `getUserMedia({ audio: true })` or the host's owned stream. */
export function createWebVoiceRecorderAdapter(options: FlareWebVoiceRecorderOptions = {}): FlareVoiceRecorderAdapter {
  return {
    isSupported() {
      return typeof navigator !== "undefined"
        && Boolean(options.acquire || navigator.mediaDevices?.getUserMedia)
        && typeof MediaRecorder !== "undefined";
    },
    async open(signal) {
      // Some browsers show permission UI without blurring the page. WebViews
      // without microphone permission queries still report blur/pointercancel.
      let prompted = false;
      if (!options.acquire && navigator.permissions?.query) {
        try { prompted = (await navigator.permissions.query({ name: "microphone" as PermissionName })).state === "prompt"; }
        catch { /* The WebView may not support querying this permission. */ }
      }
      signal?.throwIfAborted();
      const acquired = options.acquire
        ? await options.acquire()
        : { stream: await navigator.mediaDevices.getUserMedia({ audio: true }) };
      const { stream } = acquired;
      let released = false;
      let audio: AudioContext | undefined;
      let meter: AudioWorkletNode | undefined;
      const release = () => {
        if (released) return;
        released = true;
        meter?.port.close();
        if (audio) void audio.close().catch(() => {});
        try { stream.getTracks().forEach(track => track.stop()); }
        finally { acquired.release?.(); }
      };
      if (signal?.aborted) { release(); signal.throwIfAborted(); }
      const mimeType = preferredMimeType();
      let recorder: MediaRecorder;
      try { recorder = mimeType ? new MediaRecorder(stream, { mimeType }) : new MediaRecorder(stream); }
      catch (error) { release(); throw error; }
      if (!prompted && typeof AudioContext !== "undefined" && typeof AudioWorkletNode !== "undefined") {
        signal?.addEventListener("abort", release, { once: true });
        try {
          audio = new AudioContext();
          await audio.audioWorklet.addModule(new URL("./voicePeaks.worklet.js", import.meta.url));
          signal?.throwIfAborted();
          meter = new AudioWorkletNode(audio, "flare-voice-peaks", { channelCount: 1, channelCountMode: "explicit", numberOfOutputs: 0 });
          audio.createMediaStreamSource(stream).connect(meter);
        } catch {
          // Some WebViews allow MediaRecorder but disallow worklets. Keep recording without synthetic peaks.
          if (audio) void audio.close().catch(() => {});
          audio = meter = undefined;
        } finally {
          signal?.removeEventListener("abort", release);
        }
        signal?.throwIfAborted();
      }
      const session: FlareVoiceCaptureSession = {
        prompted,
        get mimeType() { return recorder.mimeType || mimeType; },
        get state() { return recorder.state; },
        onPeak(callback) { if (meter) meter.port.onmessage = event => callback(event.data); },
        start(timesliceMs) {
          recorder.start(timesliceMs);
          if (audio?.state === "suspended") void audio.resume().catch(() => {});
          meter?.port.postMessage(true);
        },
        pause() {
          recorder.pause();
          meter?.port.postMessage(false);
          // MediaRecorder.pause alone leaves the microphone live.
          if (!options.acquire) stream.getTracks().forEach(track => { track.enabled = false; });
        },
        resume() {
          recorder.resume();
          if (!options.acquire) stream.getTracks().forEach(track => { track.enabled = true; });
          meter?.port.postMessage(true);
        },
        requestData: () => recorder.requestData(),
        stop: () => { if (recorder.state !== "inactive") recorder.stop(); },
        onData: (callback) => { recorder.ondataavailable = (event) => { if (event.data.size > 0) callback(event.data); }; },
        onStop: (callback) => { recorder.onstop = () => callback(); },
        onError: (callback) => { recorder.onerror = () => callback(); },
        onEnded: (callback) => {
          stream.getTracks().forEach((track) => track.addEventListener?.("ended", callback, { once: true }));
        },
        release,
      };
      return session;
    },
  };
}

const voiceRecorderKey: InjectionKey<FlareVoiceRecorderAdapter> = Symbol("flare-voice-recorder");

/** Install a host voice-capture adapter for every composer below. */
export function provideFlareVoiceRecorder(adapter: FlareVoiceRecorderAdapter): void {
  provide(voiceRecorderKey, adapter);
}

/** The injected adapter, or the web default when a host installed none. */
export function useFlareVoiceRecorderAdapter(): FlareVoiceRecorderAdapter {
  return inject(voiceRecorderKey, null) ?? createWebVoiceRecorderAdapter();
}
