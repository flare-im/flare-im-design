// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareSwitch from "./FlareSwitch.vue";

describe("FlareSwitch", () => {
  it("flips and reports the change with the native event", async () => {
    const control = mount(FlareSwitch, { props: { modelValue: false } });
    await control.trigger("click");
    expect(control.emitted("update:modelValue")?.[0]).toEqual([true]);
    const [value, event] = control.emitted("change")![0] as [boolean, Event];
    expect(value).toBe(true);
    expect(event).toBeInstanceOf(Event);
    expect(control.emitted("click")).toHaveLength(1);
  });

  it("ignores activation while loading and says it is busy", async () => {
    const control = mount(FlareSwitch, { props: { modelValue: false, loading: true } });
    expect(control.attributes("aria-busy")).toBe("true");
    expect(control.find(".flare-switch__spinner").exists()).toBe(true);
    await control.trigger("click");
    expect(control.emitted("update:modelValue")).toBeUndefined();
  });

  it("draws the words for the current state from the checked / unchecked slots", async () => {
    const control = mount(FlareSwitch, { props: { modelValue: true }, slots: { checked: "On", unchecked: "Off" } });
    expect(control.get(".flare-switch__text").text()).toBe("On");
    await control.setProps({ modelValue: false });
    expect(control.get(".flare-switch__text").text()).toBe("Off");
    expect(control.classes()).toContain("has-text");
  });
});
