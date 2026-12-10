// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, reactive } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareCapabilityConsent from "./FlareCapabilityConsent.vue";
import FlareDocumentCapture from "./FlareDocumentCapture.vue";

enableAutoUnmount(afterEach);
afterEach(() => {
  document.body.innerHTML = "";
});

function render(component: unknown, props: Record<string, unknown>, slots: Record<string, () => unknown> = {}) {
  return mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(component as never, props, slots);
    },
  }), { attachTo: document.body });
}
const click = (selector: string) => (document.body.querySelector(selector) as HTMLButtonElement).click();

describe("FlareCapabilityConsent", () => {
  it("names the plugin and the capability and hands back the choice", async () => {
    const decisions: string[] = [];
    render(FlareCapabilityConsent, { open: true, pluginName: "Realname", capability: "documentCapture", purpose: "Verify who you are", onDecide: (d: string) => decisions.push(d) });
    await flushPromises();
    const text = document.body.textContent ?? "";
    expect(text).toContain("“Realname” wants to use");
    expect(text).toContain("The camera, to photograph a document");
    expect(text).toContain("Verify who you are");
    click("[data-consent=always]");
    click("[data-consent=once]");
    click("[data-consent=deny]");
    expect(decisions).toEqual(["always", "once", "deny"]);
  });

  it("asks a one-time location every time: no always", async () => {
    render(FlareCapabilityConsent, { open: true, pluginName: "Check-in", capability: "locationOnce", params: { precision: "fine" } });
    await flushPromises();
    expect(document.body.querySelector("[data-consent=always]")).toBeNull();
    expect(document.body.textContent).toContain("Your precise location, this time only");
  });

  it("never shows an unknown capability's raw name", async () => {
    render(FlareCapabilityConsent, { open: true, pluginName: "X", capability: "teleport" });
    await flushPromises();
    expect(document.body.querySelector("[data-consent-label]")?.textContent).toBe("A capability of this device");
  });
});

describe("FlareDocumentCapture", () => {
  it("locks repeated picking, recovers rejected pickers, and ignores a result for a closed side", async () => {
    let resolve!: (file: Blob | null) => void;
    const pick = vi.fn().mockRejectedValueOnce(new Error("picker failed"))
      .mockImplementationOnce(() => new Promise<Blob | null>(done => {resolve = done;}));
    const done = vi.fn();
    const state = reactive({open: true, side: "front", maxBytes: 1000000, pickPhoto: pick, onDone: done});
    render(FlareDocumentCapture, state);
    await flushPromises(); click("[data-doc-album]"); await flushPromises();
    expect(document.body.querySelector("[data-doc-error]")).not.toBeNull();
    click("[data-doc-album]"); click("[data-doc-album]"); await flushPromises();
    expect(pick).toHaveBeenCalledTimes(2);
    state.open = false; state.side = "back"; await flushPromises();
    resolve(new Blob(["late photo"], {type: "image/png"})); await flushPromises();
    state.open = true; await flushPromises();
    expect(document.body.querySelector("[data-doc-error]")).toBeNull();
    expect(document.body.querySelector("[data-doc-review]")).toBeNull();
    expect(done).not.toHaveBeenCalled();
  });
  it("frames the side with the host's preview and offers the album when the camera is out", async () => {
    render(FlareDocumentCapture, { open: true, side: "holding", maxBytes: 1_000_000, cameraUnavailable: true, capture: async () => null, pickPhoto: async () => null }, { preview: () => h("video", { "data-host-preview": "true" }) });
    await flushPromises();
    expect(document.body.querySelector("[data-host-preview]")).not.toBeNull();
    expect((document.body.querySelector("[data-doc-frame]") as HTMLElement).style.aspectRatio).toMatch(/^0\.75( \/ 1)?$/);
    expect(document.body.querySelector("[data-doc-shoot]")).toBeNull();
    expect(document.body.querySelector("[data-doc-album]")).not.toBeNull();
    expect(document.body.textContent).toContain("Camera unavailable — choose from album");
  });

  it("says when the input does not take a JPEG and hands nothing on", async () => {
    const done: unknown[] = [];
    render(FlareDocumentCapture, { open: true, side: "front", maxBytes: 1_000_000, accept: ["image/png"], capture: async () => new Blob([new Uint8Array([1])], { type: "image/jpeg" }), onDone: (f: unknown) => done.push(f) });
    await flushPromises();
    click("[data-doc-shoot]");
    await flushPromises();
    expect(document.body.querySelector("[data-doc-error]")?.textContent).toContain("Photos are not accepted here");
    expect(done).toEqual([]);
  });

  // §6.4 (round 2): phone full screen on the media stage, PC 560 dialog with "Choose file" and the shutter first.
  function mockViewport(narrow: boolean) {
    vi.stubGlobal("matchMedia", (query: string) => ({ matches: narrow && query.includes("max-width"), media: query, addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {} }));
  }
  afterEach(() => vi.unstubAllGlobals());

  it("is a full-screen stage on a narrow viewport even without a provider", async () => {
    mockViewport(true);
    render(FlareDocumentCapture, { open: true, side: "front", maxBytes: 1_000_000, capture: async () => null, pickPhoto: async () => null });
    await flushPromises();
    expect(document.body.querySelector(".flare-doc-capture.is-fullscreen")).not.toBeNull();
    expect(document.body.querySelector("[data-doc-album]")?.textContent).toContain("Album");
  });

  it("is the dialog on a wide viewport: Choose file, and the shutter takes the opening focus for Space", async () => {
    mockViewport(false);
    render(FlareDocumentCapture, { open: true, side: "front", maxBytes: 1_000_000, capture: async () => null, pickPhoto: async () => null });
    await flushPromises();
    expect(document.body.querySelector(".flare-doc-capture.is-fullscreen")).toBeNull();
    expect(document.body.querySelector("[data-doc-album]")?.textContent).toContain("Choose file");
    const keys = [...document.body.querySelectorAll(".flare-doc-capture__actions button")];
    expect(keys[0]?.hasAttribute("data-doc-shoot")).toBe(true);
    expect(keys[0]?.getAttribute("title")).toContain("(Space)");
  });
});
