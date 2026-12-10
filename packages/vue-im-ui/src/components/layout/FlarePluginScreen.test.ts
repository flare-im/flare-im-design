// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { h, nextTick } from "vue";
import { expect, it, vi } from "vitest";
import FlareButton from "../general/FlareButton.vue";
import FlarePluginScreen from "./FlarePluginScreen.vue";

it("switches at the measured pane thresholds and keeps phone actions reachable", async () => {
  let resize: (entries: Array<{ contentRect: { width: number } }>) => void = () => {};
  vi.stubGlobal("ResizeObserver", class {
    constructor(callback: typeof resize) { resize = callback; }
    observe() {}
    disconnect() {}
  });
  const wrapper = mount(FlarePluginScreen, {
    props: { title: "Transactions", phoneFooter: true, safeArea: { bottom: 28 } },
    slots: { footer: () => h(FlareButton, { label: "Filter" }) },
  });
  try {
    expect(wrapper.get<HTMLElement>("main").element.style.getPropertyValue("--flare-screen-safe-bottom")).toBe("28px");
    for (const [width, mode] of [[679, "singlePane"], [680, "dualPane"], [979, "dualPane"], [980, "triplePane"]] as const) {
      resize([{ contentRect: { width } }]);
      await nextTick();
      expect(wrapper.attributes("data-pane-mode")).toBe(mode);
      expect(wrapper.find("footer").exists()).toBe(width < 680);
    }
    await wrapper.get("header button").trigger("click");
    expect(wrapper.emitted("back")).toHaveLength(1);
  } finally {
    wrapper.unmount();
    vi.unstubAllGlobals();
  }
});
