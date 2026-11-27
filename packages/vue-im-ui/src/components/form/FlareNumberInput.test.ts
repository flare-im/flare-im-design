// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareNumberInput from "./FlareNumberInput.vue";

describe("FlareNumberInput", () => {
  it("is a spinbutton carrying its value and bounds", () => {
    const wrapper = mount(FlareNumberInput, { props: { modelValue: 5, min: 0, max: 10, ariaLabel: "Weight" } });
    const input = wrapper.get("input");
    expect(input.attributes("role")).toBe("spinbutton");
    expect(input.attributes("aria-valuenow")).toBe("5");
    expect(input.attributes("aria-valuemin")).toBe("0");
    expect(input.attributes("aria-valuemax")).toBe("10");
    expect(input.attributes("aria-label")).toBe("Weight");
  });

  it("steps with the arrow keys inside the bounds", async () => {
    const wrapper = mount(FlareNumberInput, { props: { modelValue: 9, max: 10, step: 1 } });
    await wrapper.get("input").trigger("keydown", { key: "ArrowUp" });
    await wrapper.get("input").trigger("keydown", { key: "ArrowUp" });
    expect(wrapper.emitted("update:modelValue")).toEqual([[10]]);
    await wrapper.get("input").trigger("keydown", { key: "ArrowDown" });
    expect(wrapper.emitted("update:modelValue")?.[1]).toEqual([9]);
  });

  it("rounds to precision and clamps when the field is left", async () => {
    const wrapper = mount(FlareNumberInput, { props: { modelValue: 1, min: 0, max: 100, precision: 1 } });
    await wrapper.get("input").setValue("3.14159");
    await wrapper.get("input").trigger("blur");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([3.1]);
    await wrapper.get("input").setValue("500");
    await wrapper.get("input").trigger("blur");
    expect(wrapper.emitted("update:modelValue")?.[1]).toEqual([100]);
  });

  it("reads an empty field as null and an invalid entry as the last good value", async () => {
    const wrapper = mount(FlareNumberInput, { props: { modelValue: 4 } });
    await wrapper.get("input").setValue("abc");
    await wrapper.get("input").trigger("blur");
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
    expect((wrapper.get("input").element as HTMLInputElement).value).toBe("4");
    await wrapper.get("input").setValue("");
    await wrapper.get("input").trigger("blur");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([null]);
  });

  it("refuses steps while readonly", async () => {
    const wrapper = mount(FlareNumberInput, { props: { modelValue: 1, readonly: true } });
    await wrapper.get("input").trigger("keydown", { key: "ArrowUp" });
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
  });
});
