// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { afterEach, expect, it, vi } from "vitest";
import { h, nextTick } from "vue";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import FlareEphemeralViewer from "./FlareEphemeralViewer.vue";
import type { FlareEphemeralContent } from "./useEphemeralViewerViewModel";

const hosts: ReturnType<typeof mount>[] = [];
function viewer(consume: () => Promise<FlareEphemeralContent | null>, photo = false) {
  const host = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { locale: "en-US" },
    slots: { default: () => h(FlareEphemeralViewer, { consume, photo }) },
  });
  hosts.push(host);
  return host.getComponent(FlareEphemeralViewer);
}
afterEach(() => {
  hosts.splice(0).forEach((host) => host.unmount());
  vi.useRealTimers();
  vi.restoreAllMocks();
});

it("C126 revokes the temporary image on blur and never commits a late response", async () => {
  const create = vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:once");
  const release = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  const grant = { image: new Blob(["x"]), remainingMs: 50_000 };
  const first = viewer(async () => grant, true);
  await flushPromises();
  expect(document.querySelector('img[src="blob:once"]')?.getAttribute("draggable")).toBe("false");
  window.dispatchEvent(new Event("blur"));
  await nextTick();
  expect(first.emitted("close")).toHaveLength(1);
  expect(release).toHaveBeenCalledWith("blob:once");
  expect(document.querySelector('img[src="blob:once"]')).toBeNull();
  const second = viewer(async () => grant, true);
  window.dispatchEvent(new Event("pagehide"));
  await flushPromises();
  expect(second.emitted("close")).toHaveLength(1);
  expect(create).toHaveBeenCalledTimes(1);
});

it.each([[15_000, 10_000], [2450, 2450]])("C127 uses the smaller of ten seconds and %i ms", async (remainingMs, limit) => {
  vi.useFakeTimers();
  const view = viewer(async () => ({ text: "temporary text", remainingMs }));
  await flushPromises();
  expect(document.body.textContent).toContain("temporary text");
  expect(document.querySelector('[role="timer"]')?.textContent).toContain(String(Math.ceil(limit / 1000)));
  await vi.advanceTimersByTimeAsync(limit - 1);
  expect(view.emitted("close")).toBeUndefined();
  await vi.advanceTimersByTimeAsync(1);
  expect(view.emitted("close")).toHaveLength(1);
  expect(document.body.textContent).not.toContain("temporary text");
});

it("C128 renders an expired or failed result without retrying or displaying exception contents", async () => {
  const consume = vi.fn().mockResolvedValueOnce(null).mockRejectedValueOnce(new Error("private"));
  viewer(consume);
  await flushPromises();
  expect(document.body.textContent).toContain("Expired");
  viewer(consume);
  await flushPromises();
  expect(document.body.textContent).toContain("Unable to open");
  expect(document.body.textContent).not.toContain("private");
  expect(consume).toHaveBeenCalledTimes(2);
});
