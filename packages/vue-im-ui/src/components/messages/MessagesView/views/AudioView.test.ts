// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import { defineComponent, h } from "vue";
import { useFlareI18nProvider } from "../../../../shared/i18n/useFlareI18n";
import type { ContentElem } from "../../../../utils/contentElem";
import FlareVoicePlayer from "../../FlareVoicePlayer.vue";
import AudioView from "./AudioView.vue";

function mountAudio(content: ContentElem, isSelf = false) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(AudioView, { content, isSelf, messageId: "message-1" });
    },
  }));
  return host.findComponent(AudioView);
}

describe("AudioView", () => {
  it("delegates timeline audio presentation to the public FlareVoicePlayer", async () => {
    const wrapper = mountAudio({
      contentType: "audio",
      audio: {
        url: "https://example.com/voice.webm",
        durationMs: 7000,
      },
    }, true);
    await flushPromises();

    const voice = wrapper.findComponent(FlareVoicePlayer);
    expect(voice.exists()).toBe(true);
    expect(voice.props("framed")).toBe(false);
    expect(voice.props("outbound")).toBe(true);
    expect(voice.props("durationLabel")).toBe("0:07");
    expect(voice.props("disabled")).toBe(false);
    expect(wrapper.find(".im-audio__meta").exists()).toBe(false);
    expect(wrapper.text()).not.toContain("Voice message");
  });

  it("reads the canonical core audio source duration before playback and updates finite container metadata", async () => {
    const wrapper = mountAudio({ contentType: "audio", audio: {
      source: { url: "https://example.com/core-voice.webm", durationMs: 1829 },
    } });
    await flushPromises();
    expect(wrapper.findComponent(FlareVoicePlayer).props("durationLabel")).toBe("0:02");
    const audio = wrapper.get("audio");
    Object.defineProperty(audio.element, "duration", { configurable: true, value: 2.5 });
    await audio.trigger("durationchange");
    expect(wrapper.findComponent(FlareVoicePlayer).props("durationLabel")).toBe("0:03");
  });

  it("keeps the waveform progress while paused and restores the resting bars at the end", async () => {
    const wrapper = mountAudio({ contentType: "audio", audio: { url: "https://example.com/voice.webm", durationMs: 8000 } });
    await flushPromises();
    const audio = wrapper.get<HTMLAudioElement>("audio");
    const wave = wrapper.get(".flare-voice-player__wave");
    expect(wave.classes()).not.toContain("has-progress");
    await audio.trigger("play");
    audio.element.currentTime = 0.08;
    await audio.trigger("timeupdate");
    expect(wave.findAll(".is-filled")).toHaveLength(1);
    audio.element.currentTime = 4;
    await audio.trigger("timeupdate");
    expect(wave.classes()).toContain("has-progress");
    expect(wave.findAll(".is-filled")).toHaveLength(wave.findAll("i").length / 2);
    await audio.trigger("pause");
    expect(wave.classes()).toContain("has-progress");
    await audio.trigger("ended");
    expect(wave.classes()).not.toContain("has-progress");
    expect(wave.find(".is-filled").exists()).toBe(false);
  });

  // P6-6: speed cycles 1× → 1.5× → 2× → 1× on the audio element; dragging the wave seeks on release.
  it("cycles the playback speed and seeks where a drag along the wave ends", async () => {
    const wrapper = mountAudio({ contentType: "audio", audio: { url: "https://example.com/voice.webm", durationMs: 20000 } });
    await flushPromises();
    const audio = wrapper.get<HTMLAudioElement>("audio").element;
    const speedKey = wrapper.get(".flare-voice-player__speed");
    expect(speedKey.text()).toBe("1×");
    await speedKey.trigger("click");
    expect(speedKey.text()).toBe("1.5×");
    expect(audio.playbackRate).toBe(1.5);
    await speedKey.trigger("click");
    await speedKey.trigger("click");
    expect(speedKey.text()).toBe("1×");
    expect(audio.playbackRate).toBe(1);

    const wave = wrapper.get(".flare-voice-player__wave");
    wave.element.getBoundingClientRect = () => ({ left: 0, width: 200, top: 0, right: 200, bottom: 20, height: 20, x: 0, y: 0, toJSON: () => ({}) });
    await wave.trigger("pointerdown", { clientX: 40, pointerId: 1 });
    await wave.trigger("pointermove", { clientX: 100, pointerId: 1 });
    expect(wave.attributes("aria-valuenow")).toBe("50");
    expect(audio.currentTime).toBe(0);
    await wave.trigger("pointerup", { clientX: 150, pointerId: 1 });
    expect(audio.currentTime).toBe(15);
    expect(wrapper.findComponent(FlareVoicePlayer).props("durationLabel")).toBe("0:05");
    await wave.trigger("keydown", { key: "Home" });
    expect(audio.currentTime).toBe(0);
  });

  it("a voice message with nothing to load says so instead of a dead player", async () => {
    const wrapper = mountAudio({
      contentType: "audio",
      audio: { durationMs: 4000 },
    });
    await flushPromises();

    expect(wrapper.findComponent(FlareVoicePlayer).exists()).toBe(false);
    const unavailable = wrapper.get(".im-media-unavailable");
    expect(unavailable.attributes("aria-label")).toBe("语音暂时无法加载");
    expect(unavailable.text()).toBe("语音暂时无法加载");
    expect(wrapper.find("button").exists()).toBe(false);
  });
});
