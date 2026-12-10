/**
 * CorePluginCapabilityHost: each engine request answered once, in order, with the kit's screen for it. Consent answers
 * the decision as it is. A location and a pick need no screen. An unknown method or an unmounted host answers unavailable.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, type Component } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { FlareButton, FlareCapabilityConsent, FlareDocumentCapture } from "@flareim/design-vue";
import FlareProtectedViewer from "../src/FlareProtectedViewer.vue";
import FlareSealedPanel from "../src/FlareSealedPanel.vue";
import { takeCapturedPhoto, watchCapturedPhoto } from "../src/capturedPhotos";
import { provideFlareVoiceRecorder, type FlareVoiceCaptureSession, type FlareVoiceRecorderAdapter } from "@flareim/design-vue/composables";
import { useFlareI18nProvider } from "@flareim/design-vue/i18n";
import {
  CorePluginCapabilityHost, CORE_PLUGIN_CAPABILITY_REQUEST_CHANNEL, corePluginCapabilityFile, createCorePluginCapabilityRequestFeed,
} from "../src/index";

const mounted: Array<{ unmount(): void }> = [];
afterEach(() => { mounted.splice(0).forEach((wrapper) => wrapper.unmount()); });

function render(props: Record<string, unknown> = {}, recorder?: FlareVoiceRecorderAdapter) {
  const hub = createCorePluginCapabilityRequestFeed();
  const complete = vi.fn(async (_id: number, _result: Record<string, unknown>) => undefined);
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    if (recorder) provideFlareVoiceRecorder(recorder);
    return () => h(CorePluginCapabilityHost as Component, { requests: hub.requests, complete,
      pluginIdentity: (id: string) => (id === "plugin.sample" ? { name: "Demo", icon: "file" } : undefined), ...props });
  } }), { attachTo: document.body });
  mounted.push(wrapper);
  return { wrapper, hub, complete };
}

describe("CorePluginCapabilityHost", () => {
  it("reads only well-formed requests from the event channel", () => {
    const { hub } = render();
    expect(CORE_PLUGIN_CAPABILITY_REQUEST_CHANNEL).toBe("im://plugin_capability_request");
    expect(hub.announce({ requestId: 0, method: "consent", request: {} })).toBe(false);
    expect(hub.announce({ requestId: 3, method: "", request: {} })).toBe(false);
    expect(hub.announce(null)).toBe(false);
  });

  it("answers consent with the viewer's decision as it is, with the plugin's name", async () => {
    const { wrapper, hub, complete } = render();
    hub.announce({ requestId: 7, method: "consent", request: { pluginId: "plugin.sample", pluginVersion: "0.6.0", capability: "documentCapture" } });
    await flushPromises();
    const consent = wrapper.getComponent(FlareCapabilityConsent);
    expect(consent.props("pluginName")).toBe("Demo");
    expect(consent.props("capability")).toBe("documentCapture");
    consent.vm.$emit("decide", "once");
    await flushPromises();
    expect(complete).toHaveBeenCalledWith(7, { decision: "once" });
    expect(wrapper.findComponent(FlareCapabilityConsent).exists()).toBe(false);
  });

  it("hands a captured document photo to the page once, then answers the file", async () => {
    const { wrapper, hub, complete } = render();
    const stop = watchCapturedPhoto("plugin.docs", "back", () => {});
    hub.announce({ requestId: 4, method: "captureDocument", request: { pluginId: "plugin.docs", side: "back", accept: ["image/jpeg"], maxBytes: 64 } });
    await flushPromises();
    const panel = wrapper.getComponent(FlareDocumentCapture);
    expect(panel.props()).toMatchObject({ side: "back", accept: ["image/jpeg"], maxBytes: 64 });
    panel.vm.$emit("done", { fileName: "back.jpg", contentType: "image/jpeg", bytes: new Uint8Array([1, 2, 3]) });
    await flushPromises();
    const photo = takeCapturedPhoto("plugin.docs", "back");
    stop();
    expect(photo?.type).toBe("image/jpeg");
    expect(photo?.size).toBe(3);
    expect(takeCapturedPhoto("plugin.docs", "back")).toBeUndefined();
    expect(complete).toHaveBeenCalledWith(4, { file: { fileName: "back.jpg", contentType: "image/jpeg", bytes: [1, 2, 3] } });
  });

  it("answers a sealed PIN once with digits only and clears the field before the reply", async () => {
    const { wrapper, hub, complete } = render();
    hub.announce({ requestId: 52, method: "collectSealed", request: { pluginId: "plugin.sample", kind: "pin", prompt: "Confirm with PIN" } });
    await flushPromises();
    const sheet = wrapper.getComponent(FlareSealedPanel);
    expect(sheet.props()).toMatchObject({ pluginName: "Demo", pluginIcon: "file", prompt: "Confirm with PIN" });
    const input = document.body.querySelector<HTMLInputElement>(".flare-sealed input")!;
    expect(input.inputMode).toBe("numeric");
    input.value = "a1-２3";
    input.dispatchEvent(new Event("input", { bubbles: true }));
    expect(input.value).toBe("13");
    await sheet.findAllComponents(FlareButton).find((button) => button.props("label") === "7")!.trigger("click");
    expect(input.value).toBe("137");
    let inputAtReply: string | undefined;
    complete.mockImplementationOnce(async () => { inputAtReply = input.value; });
    await sheet.findAllComponents(FlareButton).find((button) => button.props("label") === "Confirm")!.trigger("click");
    expect(complete.mock.calls).toEqual([[52, { secret: "137" }]]);
    expect(inputAtReply).toBe("");
    expect(input.value).toBe("");
    expect(wrapper.findComponent(FlareSealedPanel).exists()).toBe(false);
  });

  it("cancels a sealed password and clears its masked field", async () => {
    const { wrapper, hub, complete } = render();
    hub.announce({ requestId: 53, method: "collectSealed", request: { pluginId: "plugin.sample", kind: "password", prompt: "Confirm with password" } });
    await flushPromises();
    const sheet = wrapper.getComponent(FlareSealedPanel);
    const input = document.body.querySelector<HTMLInputElement>(".flare-sealed input")!;
    expect(input.type).toBe("password");
    input.value = "test string";
    input.dispatchEvent(new Event("input", { bubbles: true }));
    expect(input.value).toBe("test string");
    await sheet.findAllComponents(FlareButton).find((button) => button.props("label") === "Cancel")!.trigger("click");
    expect(complete.mock.calls).toEqual([[53, { cancelled: true }]]);
    expect(input.value).toBe("");
  });

  it("answers the engine challenge with a whitelisted completion and the same revision", async () => {
    const reauthenticate = vi.fn(async () => ({ challengeId: "challenge", reauthProof: "proof", nested: { commandId: "discard" } }));
    const { hub, complete } = render({ reauthenticate });
    const challenge = { commandId: "challenge-binding" };
    hub.announce({ requestId: 54, method: "reauthenticate", request: {
      pluginId: "plugin.sample", action: "reset", expectedRevision: "9007199254740993", challenge,
    } });
    await flushPromises();
    expect(reauthenticate).toHaveBeenCalledWith({
      pluginId: "plugin.sample", action: "reset", expectedRevision: "9007199254740993", challenge,
    }, expect.any(AbortSignal));
    expect(complete.mock.calls).toEqual([[54, { completion: {
      challengeId: "challenge", reauthProof: "proof", expectedRevision: "9007199254740993",
    } }]]);
  });

  it("reads by request ID and answers opened only after the protected image loads", async () => {
    const bytes = [1, 2, 3];
    const readProtectedFile = vi.fn(async () => ({ contentType: "image/jpeg", bytes }));
    const { wrapper, hub, complete } = render({ readProtectedFile });
    const visible = vi.spyOn(document, "hidden", "get").mockReturnValue(false);
    const create = vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:protected-test");
    const revoke = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
    try {
      hub.announce({ requestId: 55, method: "viewProtected", request: { pluginId: "plugin.sample", fileId: "opaque" } });
      await flushPromises();
      expect(readProtectedFile.mock.calls).toEqual([[55]]);
      expect(complete).not.toHaveBeenCalled();
      expect(bytes).toEqual([0, 0, 0]);
      const img = document.querySelector<HTMLImageElement>(".image-preview-modal img")!;
      expect(img.getAttribute("src")).toBe("blob:protected-test");
      expect(img.getAttribute("draggable")).toBe("false");
      Object.defineProperty(img, "naturalWidth", { value: 100 });
      img.dispatchEvent(new Event("load"));
      await flushPromises();
      expect(complete.mock.calls).toEqual([[55, { opened: true }]]);
      const dialog = img.closest(".image-preview-modal")!;
      expect(dialog.querySelector("[download], a")).toBeNull();
      expect([...(dialog.querySelectorAll("button"))].map(button => button.getAttribute("aria-label")).join(" "))
        .not.toMatch(/download|save|share|copy/i);
      for (const action of ["copy", "contextmenu"]) {
        expect(img.dispatchEvent(new Event(action, { cancelable: true, bubbles: true }))).toBe(false);
      }
      dialog.querySelector<HTMLButtonElement>('button[aria-label="Close preview"]')!.click();
      expect(revoke.mock.calls).toEqual([["blob:protected-test"]]);
      await flushPromises();
      expect(wrapper.findComponent(FlareProtectedViewer).exists()).toBe(false);
      expect(complete).toHaveBeenCalledTimes(1);
    } finally { visible.mockRestore(); create.mockRestore(); revoke.mockRestore(); }
  });

  it("returns unavailable when the protected read fails", async () => {
    const readProtectedFile = vi.fn(async () => { throw new Error("unavailable"); });
    const { wrapper, hub, complete } = render({ readProtectedFile });
    const visible = vi.spyOn(document, "hidden", "get").mockReturnValue(false);
    try {
      hub.announce({ requestId: 56, method: "viewProtected", request: { pluginId: "plugin.sample", fileId: "opaque" } });
      await flushPromises();
      expect(complete.mock.calls).toEqual([[56, { unavailable: true }]]);
      expect(wrapper.findComponent(FlareProtectedViewer).exists()).toBe(false);
    } finally { visible.mockRestore(); }
  });

  it("cancels a protected read on close and drops bytes that arrive later", async () => {
    let resolve!: (file: { contentType: string; bytes: number[] }) => void;
    const readProtectedFile = () => new Promise<{ contentType: string; bytes: number[] }>(done => { resolve = done; });
    const { hub, complete } = render({ readProtectedFile });
    const visible = vi.spyOn(document, "hidden", "get").mockReturnValue(false);
    const create = vi.spyOn(URL, "createObjectURL");
    try {
      hub.announce({ requestId: 57, method: "viewProtected", request: { pluginId: "plugin.sample" } });
      await flushPromises();
      document.querySelector<HTMLButtonElement>('.image-preview-modal button[aria-label="Close preview"]')!.click();
      await flushPromises();
      const bytes = [1, 2, 3];
      resolve({ contentType: "image/png", bytes });
      await flushPromises();
      expect(create).not.toHaveBeenCalled();
      expect(bytes).toEqual([0, 0, 0]);
      expect(complete.mock.calls).toEqual([[57, { cancelled: true }]]);
    } finally { visible.mockRestore(); create.mockRestore(); }
  });

  it("answers requests one at a time, in order", async () => {
    const { wrapper, hub, complete } = render();
    hub.announce({ requestId: 1, method: "consent", request: { pluginId: "a", capability: "documentCapture" } });
    hub.announce({ requestId: 2, method: "consent", request: { pluginId: "b", capability: "locationOnce", params: { precision: "fine" } } });
    await flushPromises();
    wrapper.getComponent(FlareCapabilityConsent).vm.$emit("decide", "deny");
    await flushPromises();
    expect(wrapper.getComponent(FlareCapabilityConsent).props("params")).toEqual({ precision: "fine" });
    wrapper.getComponent(FlareCapabilityConsent).vm.$emit("decide", "always");
    await flushPromises();
    expect(complete.mock.calls).toEqual([[1, { decision: "deny" }], [2, { decision: "always" }]]);
  });

  it("locates once at the precision asked, and answers unavailable without a fix", async () => {
    const locate = vi.fn(async (precision: string) => (precision === "fine" ? { latitude: 1.5, longitude: 2.5, accuracyM: 8 } : null));
    const { hub, complete } = render({ locate });
    hub.announce({ requestId: 11, method: "locateOnce", request: { pluginId: "example.checkin", precision: "fine" } });
    await flushPromises();
    hub.announce({ requestId: 12, method: "locateOnce", request: { pluginId: "example.checkin", precision: "coarse" } });
    await flushPromises();
    expect(locate.mock.calls).toEqual([["fine"], ["coarse"]]);
    expect(complete.mock.calls).toEqual([[11, { location: { latitude: 1.5, longitude: 2.5, accuracyM: 8 } }], [12, { unavailable: true }]]);
  });

  it("picks a file within the request's accept list and size, and answers an unknown method unavailable", async () => {
    const file = new File([new Uint8Array([1, 2, 3])], "a.png", { type: "image/png" });
    Object.defineProperty(file, "arrayBuffer", { value: async () => new Uint8Array([1, 2, 3]).buffer });
    const pickFile = vi.fn(async () => file);
    const { wrapper, hub, complete } = render({ pickFile });
    hub.announce({ requestId: 21, method: "pickFile", request: { pluginId: "p", capability: "selectImage", accept: ["image/png"], maxBytes: 10 } });
    await flushPromises();
    expect(pickFile).not.toHaveBeenCalled();
    await wrapper.getComponent(FlareButton).trigger("click");
    await flushPromises();
    hub.announce({ requestId: 22, method: "pickFile", request: { pluginId: "p", capability: "selectImage", accept: ["image/jpeg"], maxBytes: 10 } });
    await flushPromises();
    await wrapper.getComponent(FlareButton).trigger("click");
    await flushPromises();
    hub.announce({ requestId: 23, method: "rtcSession", request: { pluginId: "p" } });
    await flushPromises();
    expect(complete.mock.calls).toEqual([
      [21, { file: { fileName: "a.png", contentType: "image/png", bytes: [1, 2, 3] } }],
      [22, { unavailable: true }],
      [23, { unavailable: true }],
    ]);
    expect(await corePluginCapabilityFile(file, [], 2)).toBeNull();
  });

  it("scans only through the host's scan slot, and answers unavailable without one", async () => {
    const bare = render();
    bare.hub.announce({ requestId: 41, method: "scanCode", request: { pluginId: "plugin.sample" } });
    await flushPromises();
    expect(bare.complete).toHaveBeenCalledWith(41, { unavailable: true });

    const hub = createCorePluginCapabilityRequestFeed();
    const complete = vi.fn(async (_id: number, _result: Record<string, unknown>) => undefined);
    const wrapper = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      return () => h(CorePluginCapabilityHost as Component, { requests: hub.requests, complete }, {
        scan: ({ answer }: { answer: (result: Record<string, unknown>) => void }) =>
          h("button", { class: "host-scanner", onClick: () => answer({ text: "QR-1" }) }),
      });
    } }), { attachTo: document.body });
    mounted.push(wrapper);
    hub.announce({ requestId: 42, method: "scanCode", request: { pluginId: "plugin.sample" } });
    await flushPromises();
    // The sheet teleports to the body.
    document.body.querySelector<HTMLButtonElement>(".host-scanner")!.click();
    await flushPromises();
    expect(complete).toHaveBeenCalledWith(42, { text: "QR-1" });
  });

  it("answers what is still waiting as unavailable when it goes away", async () => {
    const { wrapper, hub, complete } = render();
    hub.announce({ requestId: 31, method: "consent", request: { pluginId: "a", capability: "documentCapture" } });
    await flushPromises();
    wrapper.unmount();
    mounted.splice(0);
    await flushPromises();
    expect(complete).toHaveBeenCalledWith(31, { unavailable: true });
  });

  it("opens the microphone only on click and sends audio only after review", async () => {
    let data: (chunk: BlobPart) => void = () => {};
    let stopped: () => void = () => {};
    let state: FlareVoiceCaptureSession["state"] = "inactive";
    const release = vi.fn();
    const session: FlareVoiceCaptureSession = {
      mimeType: "audio/webm;codecs=opus",
      get state() { return state; },
      start() { state = "recording"; },
      stop() { state = "inactive"; data(new Uint8Array([1, 2, 3])); stopped(); },
      pause() {}, resume() {}, requestData() {},
      onData(callback) { data = callback; },
      onStop(callback) { stopped = callback; },
      onError() {}, onEnded() {}, release,
    };
    const open = vi.fn(async () => session);
    const { wrapper, hub, complete } = render({}, { isSupported: () => true, open });
    hub.announce({ requestId: 41, method: "pickFile", request: {
      pluginId: "p", capability: "microphone", accept: ["audio/webm"], maxBytes: 10,
    } });
    await flushPromises();
    expect(open).not.toHaveBeenCalled();
    const click = async (label: string) => {
      const button = wrapper.findAllComponents(FlareButton).find((candidate) => candidate.props("label") === label);
      expect(button).toBeDefined();
      await button!.trigger("click");
      await flushPromises();
    };
    await click("Start recording");
    expect(open).toHaveBeenCalledOnce();
    await click("Stop recording");
    expect(release).toHaveBeenCalledOnce();
    expect(complete).not.toHaveBeenCalled();
    await click("Use recording");
    expect(complete).toHaveBeenCalledWith(41, { file: {
      fileName: expect.stringMatching(/\.webm$/), contentType: "audio/webm", bytes: [1, 2, 3],
    } });
  });
});
