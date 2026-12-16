// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { provideFlareVoiceRecorder, type FlareVoiceCaptureSession } from "../../composables/composer/voiceRecorder";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import Composer from "./EnhancedComposer.vue";

let host: ReturnType<typeof mount>;
afterEach(() => {
  host.unmount();
  vi.useRealTimers();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

function setup(overrides = {}, locale = "zh-CN", browser = false) {
  vi.useFakeTimers();
  vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:voice");
  vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  const send = vi.fn();
  const props = reactive({
    formFactor: "desktop", conversationKey: "a", modelValue: "draft", sendBlocked: false,
    replyId: "", editing: false, sendVoiceHandler: send, ...overrides,
  });
  let data: (chunk: BlobPart) => void;
  let stop: () => void;
  let ended!: () => void;
  let state: FlareVoiceCaptureSession["state"] = "inactive";
  const session: FlareVoiceCaptureSession = {
    mimeType: "audio/webm", get state() { return state; },
    start: vi.fn(() => { state = "recording"; }),
    pause: vi.fn(() => { state = "paused"; }),
    resume: vi.fn(() => { state = "recording"; }),
    requestData: vi.fn(() => queueMicrotask(() => data(new Blob(["clip"])))),
    stop: vi.fn(() => { state = "inactive"; queueMicrotask(() => stop()); }),
    release: vi.fn(),
    onData(callback) { data = callback; }, onStop(callback) { stop = callback; }, onError() {}, onEnded(callback) { ended = callback; },
  };
  const open = vi.fn(async () => session);
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    if (!browser) provideFlareVoiceRecorder({ isSupported: () => true, open });
    return () => h(Composer as Component, props);
  } }), { attachTo: document.body });
  const wrapper = host.getComponent(Composer);
  const mic = wrapper.get(".composer-toolbar__voice");
  const pointer = (event: string, y = 200, extra = {}) => mic.trigger(event, {
    pointerType: "mouse", pointerId: 1, isPrimary: true, button: 0, clientX: 30, clientY: y, ...extra,
  });
  const hold = async (extra = {}) => {
    await pointer("pointerdown", 200, extra);
    await vi.advanceTimersByTimeAsync(280);
  };
  return { wrapper, props, send, open, session, mic, pointer, hold, finish: () => stop(), loseDevice: () => ended() };
}

it.each([
  ["desktop", "mouse", "按住鼠标左键说话"],
  ["mobile", "mouse", "按住说话，松开发送"],
  ["desktop", "touch", "按住说话，松开发送"],
])("keeps focus and shows a transient %s %s tap hint without requesting the microphone", async (formFactor, pointerType, tip) => {
  const { wrapper, mic, pointer, open } = setup({ formFactor });
  const editor = wrapper.get<HTMLTextAreaElement>("textarea");
  editor.element.focus();
  async function tap() {
    await pointer("pointerdown", 200, { pointerType });
    await vi.advanceTimersByTimeAsync(279);
    await pointer("pointerup", 200, { pointerType });
    await mic.trigger("click", { detail: 1 });
  }
  await tap();
  await vi.advanceTimersByTimeAsync(1799);
  expect(wrapper.text()).toContain(tip);
  expect(document.activeElement).toBe(editor.element);
  expect(editor.element.value).toBe("draft");
  await vi.advanceTimersByTimeAsync(1);
  expect(wrapper.text()).not.toContain(tip);
  await tap();
  await editor.trigger("input");
  expect(wrapper.text()).not.toContain(tip);
  await tap();
  await pointer("pointerdown");
  expect(wrapper.text()).not.toContain(tip);
  expect(open).not.toHaveBeenCalled();
  expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
});

it("only starts after a steady primary left press for 280 ms", async () => {
  const { pointer, hold, open, session } = setup();
  await hold({ button: 2 });
  await hold({ isPrimary: false });
  await pointer("pointerdown");
  await pointer("pointermove", 184);
  await vi.advanceTimersByTimeAsync(280);
  await pointer("pointerup");
  await pointer("pointerdown");
  await vi.advanceTimersByTimeAsync(279);
  expect(open).not.toHaveBeenCalled();
  await vi.advanceTimersByTimeAsync(1);
  expect(open).toHaveBeenCalledOnce();
  expect(session.start).toHaveBeenCalledOnce();
});

it("keeps the last waveform on cancel and restores live peaks on return", async () => {
  const { wrapper, session, hold, pointer } = setup({ formFactor: "mobile" });
  let peak!: (level: number) => void;
  session.onPeak = callback => { peak = callback; };
  await hold();
  const bars = () => wrapper.findAll(".voice-meter i").map(bar => bar.attributes("style"));
  peak(.8);
  await nextTick();
  const live = bars();
  await pointer("pointermove", 119);
  peak(.2);
  await nextTick();
  expect(bars()).toEqual(live);
  expect(wrapper.get(".voice-grip").attributes("aria-hidden")).toBe("true");
  expect(wrapper.get(".voice-floor [role=status]").text()).toBe("松开取消");
  await pointer("pointermove");
  expect(bars()).not.toEqual(live);
  expect(wrapper.get(".voice-floor [role=status]").text()).toBe("松开发送");
});

it.each(["desktop", "mobile"])("lights the voice key exactly while the %s mouse cue is up", async (formFactor) => {
  const { wrapper, hold, pointer } = setup({ formFactor });
  const lit = () => wrapper.classes().includes("composer--voice-mouse");
  expect(lit()).toBe(false);
  await hold();
  expect(lit()).toBe(wrapper.find(".voice-cue.is-mouse").exists());
  expect(lit()).toBe(formFactor === "desktop");
  await pointer("pointermove", 100);
  expect(wrapper.classes()).toContain("composer--voice-cancel");
  expect(wrapper.find(".voice-cue.is-cancel").exists()).toBe(true);
});

it.each([
  ["desktop", "mouse", 48, "上移取消", "移回继续录音"],
  ["mobile", "mouse", 80, "上滑取消", "滑回继续录音"],
  ["desktop", "touch", 80, "上滑取消", "滑回继续录音"],
] as const)("uses the strict %s %s threshold, moving back and sending once", async (formFactor, pointerType, threshold, move, back) => {
  const { wrapper, mic, pointer, hold, send, session } = setup({ formFactor });
  await hold({ pointerType });
  await vi.advanceTimersByTimeAsync(1000);
  expect(wrapper.text()).toContain("0:01");
  expect(wrapper.text()).toContain(move);
  expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
  await pointer("pointermove", 200 - threshold);
  expect(wrapper.text()).toContain("松开发送");
  await pointer("pointermove", 199 - threshold);
  expect(wrapper.text()).toContain("松开取消");
  expect(wrapper.text()).toContain(back);
  await pointer("pointerup", 200, { pointerId: 2 });
  expect(session.state).toBe("recording");
  await pointer("pointermove", 200);
  expect(wrapper.text()).toContain("松开发送");
  await pointer("pointerup");
  await pointer("lostpointercapture");
  await pointer("pointerup");
  await mic.trigger("click", { detail: 1 });
  await flushPromises();
  expect(send).toHaveBeenCalledOnce();
  expect(send.mock.calls[0][0]).toMatchObject({ durationMs: 1000, mimeType: "audio/webm" });
  expect(send.mock.calls[0][0].blob.size).toBe(4);
  expect(session.release).toHaveBeenCalledOnce();
  expect(wrapper.find(".composer-voice-inline").exists()).toBe(false);
  expect(wrapper.emitted("update:modelValue")).toBeUndefined();
});

it.each(["up", "escape", "limit"])("discards once on %s in the cancel zone", async (reason) => {
  const { wrapper, pointer, hold, send, session } = setup();
  await hold();
  await vi.advanceTimersByTimeAsync(900);
  if (reason === "escape") window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
  else await pointer("pointermove", 151);
  if (reason === "limit") vi.advanceTimersByTime(64100);
  await pointer("pointerup", reason === "up" ? 151 : 200);
  expect(send).not.toHaveBeenCalled();
  expect(session.stop).toHaveBeenCalledOnce();
  expect(wrapper.emitted("voice-cancel")).toHaveLength(1);
  expect(wrapper.find("audio").exists()).toBe(false);
});

it.each([249, 250])("measures %i ms from capture after delayed acquisition", async ms => {
  const { wrapper, pointer, hold, send, open, session } = setup();
  let allow!: () => void;
  open.mockReturnValueOnce(new Promise(resolve => { allow = () => resolve(session); }));
  await hold();
  await vi.advanceTimersByTimeAsync(900);
  allow();
  await flushPromises();
  await vi.advanceTimersByTimeAsync(ms);
  await pointer("pointerup");
  await flushPromises();
  if (ms < 250) {
    expect(wrapper.text()).toContain("说话时间太短，未发送");
    expect(send).not.toHaveBeenCalled();
  } else expect(send).toHaveBeenCalledWith(expect.objectContaining({ durationMs: ms }));
});

it("counts down the last ten seconds and attempts a single send at exactly 65 seconds", async () => {
  const { wrapper, pointer, hold, send } = setup();
  await hold();
  vi.advanceTimersByTime(55000);
  await nextTick();
  expect(wrapper.text()).toContain("10 秒后自动发送");
  vi.advanceTimersByTime(9999);
  await nextTick();
  expect(wrapper.text()).toContain("1 秒后自动发送");
  expect(send).not.toHaveBeenCalled();
  await vi.advanceTimersByTimeAsync(1);
  expect(send).toHaveBeenCalledOnce();
  await pointer("pointerup");
  expect(send).toHaveBeenCalledOnce();
  expect(send.mock.calls[0][0].durationMs).toBe(65000);
});

it.each([true, false])("keeps an offline clip for manual submission (started offline %s)", async offline => {
  const { wrapper, props, pointer, hold, send } = setup({ sendBlocked: offline });
  await hold();
  await vi.advanceTimersByTimeAsync(500);
  props.sendBlocked = true;
  await nextTick();
  expect(wrapper.text()).toContain("松开保留");
  await pointer("pointerup");
  expect(wrapper.find("audio").exists()).toBe(true);
  const submit = wrapper.get('.composer-voice-inline [aria-label="发送"]');
  expect(submit.attributes("disabled")).toBeDefined();
  props.sendBlocked = false;
  await nextTick();
  expect(send).not.toHaveBeenCalled();
  await submit.trigger("click");
  await flushPromises();
  expect(send).toHaveBeenCalledOnce();
});

it.each(["pointercancel", "lostpointercapture", "blur", "pagehide", "hidden", "conversation"])("pauses on %s until explicit recovery", async interruption => {
  const { wrapper, props, pointer, hold, send, session } = setup();
  await hold();
  await vi.advanceTimersByTimeAsync(600);
  if (interruption === "conversation") {
    props.conversationKey = "b";
    await flushPromises();
    expect(wrapper.find("audio").exists()).toBe(false);
    props.conversationKey = "a";
  } else if (interruption === "hidden") {
    const hidden = vi.spyOn(document, "hidden", "get").mockReturnValue(true);
    document.dispatchEvent(new Event("visibilitychange"));
    hidden.mockReturnValue(false);
  } else if (interruption === "blur" || interruption === "pagehide") window.dispatchEvent(new Event(interruption));
  else await pointer(interruption);
  await pointer("pointerup");
  window.dispatchEvent(new Event("focus"));
  await flushPromises();
  expect(session.pause).toHaveBeenCalledOnce();
  expect(session.state).toBe("paused");
  expect(wrapper.find(".voice-seek").exists()).toBe(true);
  expect(send).not.toHaveBeenCalled();
  await wrapper.get('[aria-label="继续录音"]').trigger("click");
  await vi.advanceTimersByTimeAsync(300);
  await wrapper.get('[aria-label="暂停录音"]').trigger("click");
  await wrapper.get('.voice-review-actions [aria-label="删除录音"]').trigger("click");
  expect(wrapper.find(".voice-discard-confirm").exists()).toBe(true);
  await wrapper.get(".voice-discard-confirm button:last-child").trigger("click");
  expect(session.release).toHaveBeenCalledOnce();
  expect(wrapper.find("audio").exists()).toBe(false);
});

it.each(["blur", "pointerup", "pointercancel"])("invalidates a pending permission request on %s", async action => {
  const { open, session, hold, pointer, send } = setup();
  let allow!: () => void;
  open.mockReturnValueOnce(new Promise(resolve => { allow = () => resolve(session); }));
  await hold({ pointerType: "touch" });
  if (action === "blur") window.dispatchEvent(new Event("blur"));
  else await pointer(action);
  allow();
  await flushPromises();
  expect(session.start).not.toHaveBeenCalled();
  expect(session.release).toHaveBeenCalledOnce();
  expect(send).not.toHaveBeenCalled();
});

it("requires a fresh press after the browser reports a permission prompt, even without blur", async () => {
  const stop = vi.fn(), start = vi.fn();
  const query = vi.fn().mockResolvedValue({ state: "prompt" });
  const getUserMedia = vi.fn().mockResolvedValue({ getTracks: () => [{ stop }] });
  vi.stubGlobal("navigator", { permissions: { query }, mediaDevices: { getUserMedia } });
  vi.stubGlobal("MediaRecorder", class { start = start; state = "inactive"; });
  const { pointer, hold } = setup({}, "zh-CN", true);
  await pointer("pointerdown");
  await pointer("pointerup");
  expect(query).not.toHaveBeenCalled();
  expect(getUserMedia).not.toHaveBeenCalled();
  await hold();
  expect(getUserMedia).toHaveBeenCalledOnce();
  expect(stop).toHaveBeenCalledOnce();
  expect(start).not.toHaveBeenCalled();
  await pointer("pointerup");
  query.mockResolvedValue({ state: "granted" });
  await hold();
  expect(start).toHaveBeenCalledOnce();
});

it.each(["Enter", " ", "accessible click"])("starts hands-free recording with %s and confirms dismissal", async key => {
  const { wrapper, session, mic, send, open } = setup({ formFactor: "mobile" });
  (mic.element as HTMLButtonElement).focus();
  if (key === "accessible click") await mic.trigger("click", { detail: 0 });
  else await mic.trigger("keydown", { key });
  await flushPromises();
  expect(session.state).toBe("recording");
  expect(open).toHaveBeenCalledOnce();
  await vi.advanceTimersByTimeAsync(400);
  await wrapper.get('[aria-label="暂停录音"]').trigger("click");
  expect(wrapper.find("audio").exists()).toBe(true);
  await wrapper.get('.composer-voice-inline button').trigger("keydown", { key: "Escape" });
  expect(wrapper.find(".voice-discard-confirm").exists()).toBe(true);
  expect(session.release).not.toHaveBeenCalled();
  expect(send).not.toHaveBeenCalled();
});

it.each([{ editing: true }, { replyId: "id" }, { replyPreview: "quote" }])("explains the conflicting action %j", async overrides => {
  const { wrapper, open, hold } = setup(overrides);
  await hold();
  expect(wrapper.text()).toContain("请先完成当前编辑或回复");
  expect(open).not.toHaveBeenCalled();
});

it("closes More and points to the mic without opening the recorder", async () => {
  const { wrapper, open } = setup({}, "en-US");
  await wrapper.get(".composer-toolbar__more").trigger("click");
  await wrapper.get('[data-action-id="voice"]').trigger("click");
  expect(wrapper.find("[data-action-id]").exists()).toBe(false);
  expect(wrapper.text()).toContain("Hold the left mouse button to talk");
  expect(open).not.toHaveBeenCalled();
});

it("does not submit into a different conversation while the final chunk is in flight", async () => {
  const { wrapper, session, send, props, finish, hold, pointer } = setup();
  session.stop = vi.fn();
  await hold();
  await vi.advanceTimersByTimeAsync(400);
  await pointer("pointerup");
  props.conversationKey = "b";
  await nextTick();
  finish();
  await flushPromises();
  expect(send).not.toHaveBeenCalled();
  expect(wrapper.find("audio").exists()).toBe(false);
  props.conversationKey = "a";
  await nextTick();
  expect(wrapper.find("audio").exists()).toBe(true);
});

it("does not open the browser permission dialog after release during a permissions query", async () => {
  let reply!: (status: { state: string }) => void;
  const query = vi.fn(() => new Promise(resolve => { reply = resolve; }));
  const getUserMedia = vi.fn().mockRejectedValue(new DOMException("unused"));
  vi.stubGlobal("navigator", { permissions: { query }, mediaDevices: { getUserMedia } });
  vi.stubGlobal("MediaRecorder", class {});
  const { pointer, hold } = setup({}, "zh-CN", true);
  await hold();
  expect(query).toHaveBeenCalledOnce();
  await pointer("pointerup");
  reply({ state: "prompt" });
  await flushPromises();
  expect(getUserMedia).not.toHaveBeenCalled();
});

it("keeps the paused preview if the input is revoked and sends only on demand", async () => {
  const { wrapper, session, send, hold, pointer, loseDevice } = setup();
  await hold();
  await vi.advanceTimersByTimeAsync(700);
  await pointer("pointercancel");
  await flushPromises();
  loseDevice();
  await flushPromises();
  expect(session.release).toHaveBeenCalledOnce();
  expect(wrapper.find("audio").exists()).toBe(true);
  expect(wrapper.find('[aria-label="继续录音"]').exists()).toBe(false);
  expect(send).not.toHaveBeenCalled();
  await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
  await flushPromises();
  expect(send).toHaveBeenCalledWith(expect.objectContaining({ durationMs: 700 }));
});

it("removes completed submissions from the conversation draft store", async () => {
  const { wrapper, props, hold, open, pointer, send } = setup();
  for (let i = 1; i < 10; i++) {
    let accept!: () => void;
    send.mockReturnValueOnce(new Promise<void>(resolve => { accept = resolve; }));
    await hold();
    await vi.advanceTimersByTimeAsync(350);
    await pointer("pointerup");
    await flushPromises();
    expect(open).toHaveBeenCalledTimes(i);
    expect(send).toHaveBeenCalledTimes(i);
    props.conversationKey = String(i);
    await nextTick();
    accept();
    await flushPromises();
  }
  props.conversationKey = "a";
  await nextTick();
  expect(wrapper.find("audio").exists()).toBe(false);
});

it("offers only manual retry for a failed hold submission, reusing the same blob", async () => {
  const { wrapper, hold, pointer, send } = setup();
  send.mockRejectedValueOnce(new Error("private diagnostic"));
  await hold();
  await vi.advanceTimersByTimeAsync(800);
  await pointer("pointerup");
  await flushPromises();
  expect(wrapper.text()).toContain("发送失败，录音已保留");
  expect(wrapper.text()).not.toContain("private diagnostic");
  expect(send).toHaveBeenCalledOnce();
  await wrapper.get('.composer-voice-inline [aria-label="发送"]').trigger("click");
  await flushPromises();
  expect(send).toHaveBeenCalledTimes(2);
  expect(send.mock.calls[0][0].blob).toBe(send.mock.calls[1][0].blob);
});

it("does not attach a reply that arrived while holding", async () => {
  const { props, wrapper, hold, pointer, send } = setup();
  await hold();
  await vi.advanceTimersByTimeAsync(500);
  props.replyId = "new-target";
  await nextTick();
  await pointer("pointerup");
  expect(send).not.toHaveBeenCalled();
  props.replyId = "";
  await nextTick();
  expect(wrapper.find(".voice-preview").exists()).toBe(true);
  expect(send).not.toHaveBeenCalled();
});

it("provides the local voice hint offline without enabling other attachments", async () => {
  const { wrapper, open } = setup({ sendBlocked: true });
  await wrapper.get(".composer-toolbar__more").trigger("click");
  expect(wrapper.get('[data-action-id="file"]').attributes("disabled")).toBeDefined();
  await wrapper.get('[data-action-id="voice"]').trigger("click");
  expect(wrapper.find("[data-action-id]").exists()).toBe(false);
  expect(wrapper.text()).toContain("按住鼠标左键说话");
  expect(open).not.toHaveBeenCalled();
});

it("sends through the existing event listener when there is no handler", async () => {
  const onSendVoice = vi.fn();
  const { wrapper, hold, pointer } = setup({ sendVoiceHandler: undefined, onSendVoice });
  await hold();
  await vi.advanceTimersByTimeAsync(550);
  await pointer("pointerup");
  await flushPromises();
  expect(onSendVoice).toHaveBeenCalledOnce();
  expect(wrapper.emitted("send-voice")).toEqual([[expect.objectContaining({ durationMs: 550 })]]);
  expect(wrapper.emitted("voice-cancel")).toBeUndefined();
});

it("keeps a clip interrupted at the cap without replaying a queued limit action", async () => {
  const { wrapper, hold, pointer, send } = setup();
  await hold();
  vi.setSystemTime(Date.now() + 65000);
  await pointer("pointercancel");
  await pointer("pointerup");
  await vi.advanceTimersByTimeAsync(500);
  expect(wrapper.text()).toContain("已录满 65 秒");
  expect(wrapper.find('[aria-label="继续录音"]').exists()).toBe(false);
  expect(wrapper.find("audio").exists()).toBe(true);
  expect(send).not.toHaveBeenCalled();
});

it("stops preview playback when the window loses focus", async () => {
  const { hold, pointer, wrapper } = setup();
  await hold();
  await vi.advanceTimersByTimeAsync(500);
  await pointer("pointercancel");
  await flushPromises();
  const audio = wrapper.get("audio").element as HTMLAudioElement;
  vi.spyOn(audio, "play").mockResolvedValue();
  const pause = vi.spyOn(audio, "pause");
  await wrapper.get(".voice-preview button").trigger("click");
  window.dispatchEvent(new Event("blur"));
  expect(pause).toHaveBeenCalledOnce();
});

it.each(["mobile", "desktop"])("animates the %s cue only once and stops on cancel or live reduce", async formFactor => {
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  const frames: { className: string; keys: Keyframe[]; duration: number; cancel: ReturnType<typeof vi.fn> }[] = [];
  const original = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "animate");
  const read = CSSStyleDeclaration.prototype.getPropertyValue;
  vi.spyOn(CSSStyleDeclaration.prototype, "getPropertyValue").mockImplementation(function(this: CSSStyleDeclaration, key) {
    if (key === "--flare-transition-fast") return "150ms ease";
    if (key === "--flare-transition-normal") return "200ms ease";
    return read.call(this, key);
  });
  Object.defineProperty(HTMLElement.prototype, "animate", { configurable: true, value(this: HTMLElement, keys: Keyframe[], { duration }: { duration: number }) {
    const animation = Object.assign(new EventTarget(), { cancel: vi.fn() });
    if (this.closest(".voice-cue, .composer-voice-inline")) frames.push({ className: this.className, keys, duration, cancel: animation.cancel });
    return animation;
  } });
  try {
    const { pointer, hold, wrapper, send } = setup({ formFactor });
    await pointer("pointerdown");
    await pointer("pointerup");
    expect(frames[0]?.duration).toBe(1800);
    expect(frames[0].keys.map(frame => frame.opacity)).toEqual([0, 1, 1, 0]);
    expect(frames[0].keys[0].translate).toContain("voice-tip-offset");
    await hold();
    expect(frames[0].cancel).toHaveBeenCalledOnce();
    const cue = frames.find(frame => frame.keys[0].scale);
    expect(cue?.keys[0]).toMatchObject({ scale: "var(--flare-size-component-voice-scale)", opacity: "var(--flare-opacity-voice)" });
    expect(cue?.duration).toBe(150);
    const note = frames.find(frame => frame.className === "voice-instruction");
    if (formFactor === "mobile") expect(note?.duration).toBe(200);
    else expect(note).toBeUndefined();
    const count = frames.length;
    await pointer("pointermove", 80);
    expect(wrapper.text()).toContain("松开取消");
    expect(cue?.cancel).toHaveBeenCalledOnce();
    await pointer("pointermove");
    expect(wrapper.text()).toContain("松开发送");
    expect(frames).toHaveLength(count);
    await pointer("pointermove", 80);
    await pointer("pointerup", 80);
    await flushPromises();
    expect(send).not.toHaveBeenCalled();
    const hint = frames.at(-1)!;
    expect(hint.duration).toBe(1800);
    media.matches = true;
    media.dispatchEvent(new Event("change"));
    expect(hint.cancel).toHaveBeenCalledOnce();
    await pointer("pointerdown");
    await pointer("pointerup");
    expect(wrapper.find(".voice-cue.is-hint").exists()).toBe(true);
    media.matches = false;
    media.dispatchEvent(new Event("change"));
    expect(frames.at(-1)).toBe(hint);
    await hold();
    await vi.advanceTimersByTimeAsync(600);
    await pointer("lostpointercapture");
    await flushPromises();
    expect(frames.at(-1)?.className).toContain("composer-voice-inline");
    expect(frames.at(-1)?.duration).toBe(150);
    expect(wrapper.find(".voice-seek").exists()).toBe(true);
    expect(send).not.toHaveBeenCalled();
  } finally {
    if (original) Object.defineProperty(HTMLElement.prototype, "animate", original);
    else Reflect.deleteProperty(HTMLElement.prototype, "animate");
  }
});
