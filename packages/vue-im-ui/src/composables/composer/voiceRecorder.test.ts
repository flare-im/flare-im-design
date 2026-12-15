// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { createWebVoiceRecorderAdapter } from "./voiceRecorder";
afterEach(() => vi.unstubAllGlobals());
it("X069 streams absolute 100 ms peaks across audio frames and skips paused samples", async () => {
  const postMessage = vi.fn();
  const port = { postMessage, onmessage: (_event: { data: boolean }) => {} };
  const register = vi.fn();
  vi.stubGlobal("AudioWorkletProcessor", class { port = port; });
  vi.stubGlobal("registerProcessor", register);
  vi.stubGlobal("sampleRate", 1000);
  await import("./voicePeaks.worklet.js" as string);
  const processor = new register.mock.calls[0][1]();
  const frame = (length: number, value: number) => processor.process([[new Float32Array(length).fill(value)]]);
  frame(100, 1);
  port.onmessage({ data: true });
  frame(60, -0.75);
  port.onmessage({ data: false });
  frame(100, 1);
  port.onmessage({ data: true });
  frame(40, 0.25);
  frame(100, 2);
  expect(postMessage.mock.calls).toEqual([[0.75], [1]]);
});

it("releases microphone tracks if constructing MediaRecorder fails", async () => {
  const stop=vi.fn();
  vi.stubGlobal("navigator",{mediaDevices:{getUserMedia:vi.fn().mockResolvedValue({getTracks:()=>[{stop}]})}});
  vi.stubGlobal("MediaRecorder",class { constructor(){throw new Error("codec unavailable");} static isTypeSupported(){return true;} });
  const adapter=createWebVoiceRecorderAdapter();
  await expect(adapter.open()).rejects.toThrow("codec unavailable");
  expect(stop).toHaveBeenCalledTimes(1);
});

it("releases an owned audio source exactly once, including constructor failure", async () => {
  const stop = vi.fn(), release = vi.fn();
  const stream = { getTracks: () => [{ stop }] } as unknown as MediaStream;
  vi.stubGlobal("MediaRecorder", class { state = "inactive"; mimeType = "audio/webm"; static isTypeSupported() { return true; } });
  const adapter = createWebVoiceRecorderAdapter({ acquire: async () => ({ stream, release }) });
  const session = await adapter.open();
  session.release(); session.release();
  expect(stop).toHaveBeenCalledTimes(1);
  expect(release).toHaveBeenCalledTimes(1);
  vi.stubGlobal("MediaRecorder", class { constructor() { throw new Error("codec unavailable"); } static isTypeSupported() { return true; } });
  await expect(adapter.open()).rejects.toThrow("codec unavailable");
  expect(stop).toHaveBeenCalledTimes(2);
  expect(release).toHaveBeenCalledTimes(2);
});

it("disables the browser mic while paused and restores it only on explicit resume", async () => {
  const track = { enabled: true, stop: vi.fn() };
  vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [track] }) } });
  vi.stubGlobal("MediaRecorder", class {
    pause() {}
    resume() {}
  });
  const session = await createWebVoiceRecorderAdapter().open();
  session.pause();
  expect(track.enabled).toBe(false);
  session.resume();
  expect(track.enabled).toBe(true);
  session.release();
  expect(track.stop).toHaveBeenCalledOnce();
});

it("releases the live input immediately if cancelled while loading the meter", async () => {
  const stop = vi.fn();
  const controller = new AbortController();
  let ready!: () => void;
  const meter = new Promise<void>(resolve => { ready = resolve; });
  const addModule = vi.fn(() => meter);
  vi.stubGlobal("navigator", { mediaDevices: { getUserMedia: async () => ({ getTracks: () => [{ stop }] }) } });
  vi.stubGlobal("MediaRecorder", class {});
  vi.stubGlobal("AudioWorkletNode", class {});
  vi.stubGlobal("AudioContext", class {
    audioWorklet = { addModule };
    async close() {}
  });
  const pending = createWebVoiceRecorderAdapter().open(controller.signal);
  await Promise.resolve();
  expect(addModule).toHaveBeenCalledOnce();
  controller.abort();
  expect(stop).toHaveBeenCalledOnce();
  ready();
  await expect(pending).rejects.toMatchObject({ name: "AbortError" });
  expect(stop).toHaveBeenCalledOnce();
});
