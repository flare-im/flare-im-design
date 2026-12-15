// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, ref, withDirectives } from "vue";
import { afterEach, expect, it, vi } from "vitest";
import { vFlareMotion, motionTiming, useReducedMotion } from "./motion";

function preference() {
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  return (matches: boolean) => {
    media.matches = matches;
    media.dispatchEvent(new Event("change"));
  };
}
afterEach(() => vi.unstubAllGlobals());

it("reads timing and curve together from the current token, or settles without a token", () => {
  const el = document.createElement("div");
  document.body.append(el);
  expect(motionTiming(el, "fast").duration).toBe(0);
  el.style.setProperty("--flare-transition-fast", "117ms cubic-bezier(0.2, 1, 0.4, 1)");
  expect(motionTiming(el, "fast")).toEqual({ duration: 117, easing: "cubic-bezier(0.2, 1, 0.4, 1)" });
  el.remove();
});

it("keeps one interactive subtree, cancels prior targets, and never replays on preference changes", async () => {
  const reduce = preference();
  const current = ref("a");
  const renderCount = ref(0);
  const cancel = vi.fn();
  const animate = vi.fn(() => ({ cancel, addEventListener: vi.fn() }));
  const wrapper = mount(defineComponent({
    setup() {
      const reduced = useReducedMotion();
      return () => withDirectives(h("div", {
        style: "--flare-transition-fast: 150ms ease;",
        "data-reduced": reduced.value,
      }, [h("input", { key: current.value, title: String(renderCount.value) })]), [
        [vFlareMotion, { key: current.value, kind: "peer" }],
      ]);
    },
  }), { attachTo: document.body });
  Object.assign(wrapper.element, { animate });
  const first = wrapper.get("input").element;
  first.focus();
  renderCount.value++;
  await wrapper.vm.$nextTick();
  expect(wrapper.get("input").element).toBe(first);
  expect(animate).not.toHaveBeenCalled();
  current.value = "b";
  await wrapper.vm.$nextTick();
  expect(first.isConnected).toBe(false);
  expect(wrapper.findAll("input")).toHaveLength(1);
  expect(animate).toHaveBeenCalledOnce();
  current.value = "c";
  await wrapper.vm.$nextTick();
  expect(cancel).toHaveBeenCalledOnce();
  reduce(true);
  expect(cancel).toHaveBeenCalledTimes(2);
  current.value = "d";
  await wrapper.vm.$nextTick();
  expect(wrapper.attributes("data-reduced")).toBe("true");
  reduce(false);
  await wrapper.vm.$nextTick();
  expect(animate).toHaveBeenCalledTimes(2);
  current.value = "e";
  await wrapper.vm.$nextTick();
  wrapper.unmount();
  expect(cancel).toHaveBeenCalledTimes(3);
});
