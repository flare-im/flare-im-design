// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { afterEach, expect, it, vi } from "vitest";
import FlareSkeleton from "./FlareSkeleton.vue";
import FlarePinInput from "../form/FlarePinInput.vue";
import { readFileSync } from "node:fs";
const accessibility = readFileSync("src/design-system/styles/accessibility.css", "utf8");

const controls = import.meta.glob<string>(["./Flare*.vue", "../form/Flare*.vue", "../layout/Flare*.vue"], {
  eager: true, query: "?raw", import: "default",
});
afterEach(() => vi.unstubAllGlobals());

it("removes transitions and loops, including pseudo-elements, immediately", () => {
  expect(accessibility).toMatch(/prefers-reduced-motion: reduce[\s\S]*\*::after[\s\S]*animation: none !important/);
  expect(accessibility).toContain("transition: none !important");
});

it.each(["FlareButton", "FlareIconButton"])("applies %s press immediately and animates release", name => {
  const source = controls[`./${name}.vue`];
  expect(source).toMatch(/:active:not\(:disabled\)\s*\{[^}]*transition: none/);
  expect(source).toContain("transform var(--flare-transition-fast)");
});

it("takes control timings from the shared tokens", () => {
  const local = Object.entries(controls)
    .filter(([name]) => !/Flare(ActionMenu|FilterTabs|Modal|BottomSheet|Drawer)/.test(name))
    .filter(([, source]) => /(?:animation|transition):[^;{}]*\d(?:ms|s)\b/.test(source))
    .map(([name]) => name);
  expect(local).toEqual([]);
});

it("stops the skeleton when it leaves the viewport or page and disconnects", async () => {
  let visible!: (entries: { isIntersecting: boolean }[]) => void;
  const disconnect = vi.fn();
  vi.stubGlobal("IntersectionObserver", class {
    constructor(callback: typeof visible) { visible = callback; }
    observe() {}
    disconnect = disconnect;
  });
  const wrapper = mount(FlareSkeleton);
  visible([{ isIntersecting: false }]);
  await wrapper.vm.$nextTick();
  expect(wrapper.classes()).toContain("is-still");
  visible([{ isIntersecting: true }]);
  await wrapper.vm.$nextTick();
  expect(wrapper.classes()).not.toContain("is-still");
  const hidden = vi.spyOn(document, "hidden", "get").mockReturnValue(true);
  document.dispatchEvent(new Event("visibilitychange"));
  await wrapper.vm.$nextTick();
  expect(wrapper.classes()).toContain("is-still");
  hidden.mockRestore();
  wrapper.unmount();
  expect(disconnect).toHaveBeenCalledOnce();
});

it("ends PIN feedback on animation cancellation without scheduling a timer", async () => {
  const pin = mount(FlarePinInput, { props: { modelValue: "123", label: "PIN" } });
  await pin.setProps({ error: true });
  await pin.trigger("animationcancel");
  expect(pin.classes()).not.toContain("is-shaking");
  expect(pin.emitted("update:modelValue")).toEqual([[""]]);
  pin.unmount();
});
