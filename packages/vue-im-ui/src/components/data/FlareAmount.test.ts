// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { nextTick } from "vue";
import { expect, it, vi } from "vitest";
import FlareAmount from "./FlareAmount.vue";

it("keeps the exact amount accessible when a narrow container needs a compact value", async () => {
  let measure = () => {};
  vi.stubGlobal("ResizeObserver", class {
    constructor(callback: () => void) { measure = callback; }
    observe() {}
    disconnect() {}
  });
  const wrapper = mount(FlareAmount, { props: { minor: "-1234567890123", currency: "CNY", scale: 2, size: "hero" } });
  try {
    let width = 500;
    Object.defineProperty(wrapper.element, "clientWidth", { get: () => width });
    wrapper.findAll(".flare-amount__measure").forEach((node, index) => {
      Object.defineProperty(node.element, "offsetWidth", { value: index === 0 ? 420 : 220 });
    });
    measure();
    expect(wrapper.get(".flare-amount__value").text()).toBe("−¥12,345,678,901.23");
    width = 300;
    measure();
    await nextTick();
    expect(wrapper.attributes("data-fit")).toBe("body");
    width = 160;
    measure();
    await nextTick();
    const toggle = wrapper.get("button");
    expect(toggle.attributes("aria-label")).toBe("−¥12,345,678,901.23");
    expect(toggle.text()).not.toBe(toggle.attributes("aria-label"));
    expect(toggle.text()).toBe("−¥123.5亿");
    await toggle.trigger("click");
    expect(toggle.attributes("aria-expanded")).toBe("true");
    expect(wrapper.get(".flare-amount__value").text()).toBe("−¥12,345,678,901.23");
  } finally {
    wrapper.unmount();
    vi.unstubAllGlobals();
  }
});
