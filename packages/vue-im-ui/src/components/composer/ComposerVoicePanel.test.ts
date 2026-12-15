// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { computed, defineComponent, h, ref } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import type { VoiceRecorder } from "../../composables/composer/useVoiceRecorder";
import ComposerVoicePanel from "./ComposerVoicePanel.vue";

const hosts: ReturnType<typeof mount>[] = [];
afterEach(() => { hosts.splice(0).forEach(host => host.unmount()); vi.restoreAllMocks(); });
function recorder(): VoiceRecorder {
  return { recording: ref(false), paused: ref(true), requestPending: ref(false), elapsedMs: ref(5000), levels: computed(() => [0, .5, 1]),
    preview: ref({ blob: new Blob(["clip"]), durationMs: 5000, mimeType: "audio/webm", fileName: "voice.webm" }),
    previewUrl: ref("blob:clip"), hasSession: computed(() => true), atLimit: computed(() => false), maxMs: 65000,
    start: vi.fn(), pause: vi.fn(), resume: vi.fn(), finalize: vi.fn(), cancel: vi.fn(), clearPreview: vi.fn() };
}
function render(state: VoiceRecorder, props: Record<string, unknown> = {}) {
  const host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(ComposerVoicePanel, { recorder: state, sendLabel: "发送", ...props });
  } }));
  hosts.push(host);
  return { host, panel: host.getComponent(ComposerVoicePanel) };
}
it("previews the drag without playing, seeks once on release and reports elapsed and remaining tenths", async () => {
  const play = vi.spyOn(HTMLMediaElement.prototype, "play").mockResolvedValue();
  const { panel } = render(recorder());
  const audio = panel.get("audio").element as HTMLAudioElement;
  const input = panel.get("input");
  (input.element as HTMLInputElement).value = "3200";
  await input.trigger("input");
  expect(audio.currentTime).toBe(0);
  expect(input.attributes("aria-valuetext")).toContain("0:03.2");
  expect(input.attributes("aria-valuetext")).toContain("0:01.8");
  await input.trigger("change");
  expect(audio.currentTime).toBe(3.2);
  await input.trigger("keydown", { key: "ArrowLeft" });
  expect(audio.currentTime).toBe(3.1);
  expect(play).not.toHaveBeenCalled();
  await panel.get(".voice-preview button").trigger("click");
  await flushPromises();
  audio.currentTime = 4.98;
  await panel.get("audio").trigger("timeupdate");
  await input.trigger("keydown", { key: "ArrowRight" });
  expect(audio.currentTime).toBe(5);
  await panel.get("audio").trigger("pause");
  expect(input.attributes("aria-valuetext")).toContain("0:05.0");
  await panel.get("audio").trigger("ended");
  expect((input.element as HTMLInputElement).value).toBe("0");
});
it("omits resume for a retained clip at the recording limit", () => {
  const state = recorder();
  state.atLimit = computed(() => true);
  const { panel } = render(state);
  expect(panel.find('[aria-label="继续录音"]').exists()).toBe(false);
  expect(panel.get('[aria-label="发送"]').attributes("disabled")).toBeUndefined();
});
it("drops a late playback result after the panel is removed and pauses the detached element", async () => {
  let finish!: () => void;
  vi.spyOn(HTMLMediaElement.prototype, "play").mockImplementation(() => new Promise<void>(resolve => { finish = resolve; }));
  const pause = vi.spyOn(HTMLMediaElement.prototype, "pause").mockImplementation(() => {});
  const { host, panel } = render(recorder());
  await panel.get('.voice-preview button').trigger('click');
  expect(panel.get('.voice-preview button').attributes('aria-busy')).toBe('true');
  host.unmount(); hosts.pop();
  finish(); await flushPromises();
  expect(pause).toHaveBeenCalled();
  expect(panel.emitted('previewStarted')).toBeUndefined();
  expect(panel.emitted('previewFailed')).toBeUndefined();
});
it("keeps offline review, discard and local recording available while blocking send", () => {
  const { panel } = render(recorder(), { sendBlocked: true });
  expect(panel.get('.voice-preview button').attributes('disabled')).toBeUndefined();
  expect(panel.get('[aria-label="删除录音"]').attributes('disabled')).toBeUndefined();
  expect(panel.get('[aria-label="继续录音"]').attributes('disabled')).toBeUndefined();
  expect(panel.get('[aria-label="发送"]').attributes('disabled')).toBeDefined();
  expect(panel.get('[role="status"]').text()).toBe("离线时录音会保留，恢复连接后可发送");
  expect(panel.get('[aria-label="发送"]').attributes("aria-description")).toBe(panel.get('[role="status"]').text());
  expect(panel.get('input[type="range"]').attributes('aria-valuetext')).toBe('已播放 0:00.0，剩余 0:05.0');
});
it("keeps the paused voice draft when a disconnect removes the mobile hold button", async () => {
  const state = recorder();
  state.paused.value = false;
  const { panel } = render(state, { holdToTalk: true, sendBlocked: true });
  const hold = panel.get(".flare-voice");
  expect(hold.attributes("disabled")).toBeUndefined();
  await hold.trigger("pointerdown", { isPrimary: true, pointerId: 1, clientY: 100 });
  expect(panel.emitted("start")).toHaveLength(1);
  state.paused.value = true;
  await flushPromises();
  expect(panel.find(".voice-preview").exists()).toBe(true);
  expect(panel.emitted("discard")).toBeUndefined();
});
it("names a pending microphone request and provides an explicit cancellation", async () => {
  const state = recorder(); state.paused.value = false; state.requestPending.value = true;
  const { panel } = render(state);
  expect(panel.get('.voice-record').attributes('aria-label')).toBe('正在请求麦克风…');
  expect(panel.get('.voice-record').attributes('disabled')).toBeDefined();
  await panel.get('[aria-label="删除录音"]').trigger('click');
  expect(panel.emitted('discard')).toHaveLength(1);
  expect(panel.find('.voice-preview').exists()).toBe(false);
});

it("cancels a pending microphone request when a mobile hold is released", async () => {
  const state=recorder();state.paused.value=false;state.requestPending.value=true;
  const {panel}=render(state,{holdToTalk:true});
  const hold=panel.get('.flare-voice');
  await hold.trigger('pointerdown',{isPrimary:true,pointerId:1,clientY:200});
  await hold.trigger('pointerup',{pointerId:1});
  expect(panel.emitted('discard')).toHaveLength(1);
  expect(panel.emitted('pause')).toBeUndefined();
  expect(panel.emitted('send')).toBeUndefined();
});
it("reviews a completed mobile hold without automatically sending it", async () => {
  const state=recorder();state.paused.value=false;state.recording.value=false;
  const {panel}=render(state,{holdToTalk:true,onStart:()=>{state.recording.value=true;},onPause:()=>{state.recording.value=false;state.paused.value=true;}});
  const hold=panel.get('.flare-voice');
  await hold.trigger('pointerdown',{isPrimary:true,pointerId:1,clientY:200});
  await hold.trigger('pointerup',{pointerId:1});
  expect(panel.emitted('pause')).toHaveLength(1);
  expect(panel.emitted('send')).toBeUndefined();
  expect(panel.find('.voice-preview').exists()).toBe(true);
});

// P6-7: the idle limit, the in-place discard question and the short-clip guard.
it("says how long a recording may be while idle", () => {
  const state = recorder(); state.paused.value = false; state.preview.value = null; state.elapsedMs.value = 0;
  (state as { hasSession: unknown }).hasSession = computed(() => false);
  const { panel } = render(state);
  expect(panel.get(".voice-limit").text()).toBe("最长 65 秒");
});
it("asks before discarding a clip, keeps it on cancel and drops it on confirmation", async () => {
  const state = recorder(); state.paused.value = false; state.recording.value = true;
  const { panel } = render(state, { onPause: () => { state.recording.value = false; state.paused.value = true; } });
  await panel.get('[aria-label="删除录音"]').trigger("click");
  expect(panel.emitted("pause")).toHaveLength(1);
  expect(panel.emitted("discard")).toBeUndefined();
  expect(panel.get(".voice-discard-confirm").text()).toContain("放弃这段录音？");
  await panel.get(".voice-discard-confirm").findAll("button")[0]!.trigger("click");
  expect(panel.find(".voice-discard-confirm").exists()).toBe(false);
  expect(panel.find(".voice-preview").exists()).toBe(true);
  await panel.get('.voice-review-actions [aria-label="删除录音"]').trigger("click");
  await panel.get(".voice-discard-confirm").findAll("button")[1]!.trigger("click");
  expect(panel.emitted("discard")).toHaveLength(1);
});
it("flags a clip under the floor when paused and keeps it from being sent", async () => {
  const state = recorder(); state.paused.value = false; state.recording.value = true; state.elapsedMs.value = 120;
  const { panel } = render(state, { onPause: () => { state.recording.value = false; state.paused.value = true; } });
  await panel.get(".voice-record").trigger("click");
  expect(panel.emitted("tooShort")).toHaveLength(1);
  expect(panel.get('[aria-label="发送"]').attributes("disabled")).toBeDefined();
});
