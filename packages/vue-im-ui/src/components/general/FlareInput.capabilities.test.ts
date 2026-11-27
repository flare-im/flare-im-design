// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareInput from "./FlareInput.vue";
import FlareInputGroup from "./FlareInputGroup.vue";
import FlareButton from "./FlareButton.vue";

describe("FlareInput capabilities", () => {
  it("counts and limits user-perceived characters with countBy grapheme", async () => {
    const family = "\u{1F468}‍\u{1F469}‍\u{1F467}";
    const wrapper = mount(FlareInput, { props: { modelValue: `${family}a`, maxLength: 2, countBy: "grapheme" } });
    expect(wrapper.get(".flare-input__count").text()).toBe("2/2");
    expect(wrapper.get("input").attributes("maxlength")).toBeUndefined();
    const input = wrapper.get("input");
    (input.element as HTMLInputElement).value = `${family}ab`;
    await input.trigger("input");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([`${family}a`]);
  });

  it("counts and cuts code points with countBy codepoint", async () => {
    // One family emoji is 5 code points and 8 UTF-16 units.
    const family = "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}";
    const wrapper = mount(FlareInput, { props: { modelValue: family, maxLength: 6, countBy: "codepoint" } });
    expect(wrapper.get(".flare-input__count").text()).toBe("5/6");
    expect(wrapper.get("input").attributes("maxlength")).toBeUndefined();
    const input = wrapper.get("input");
    (input.element as HTMLInputElement).value = `${family}\u{1F600}b`;
    await input.trigger("input");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([`${family}\u{1F600}`]);
  });

  it("keeps the code-unit count by default", () => {
    const wrapper = mount(FlareInput, { props: { modelValue: "ab", maxLength: 4 } });
    expect(wrapper.get(".flare-input__count").text()).toBe("2/4");
    expect(wrapper.get("input").attributes("maxlength")).toBe("4");
  });

  it("maps readonly, required and status onto the native field", () => {
    const wrapper = mount(FlareInput, { props: { modelValue: "x", readonly: true, required: true, status: "error", clearable: true } });
    const input = wrapper.get("input");
    expect(input.attributes("readonly")).toBeDefined();
    expect(input.attributes("required")).toBeDefined();
    expect(input.attributes("aria-required")).toBe("true");
    expect(input.attributes("aria-invalid")).toBe("true");
    expect(wrapper.find(".flare-input__clear").exists()).toBe(false);
  });

  it("paints warning without marking the field invalid", () => {
    const wrapper = mount(FlareInput, { props: { status: "warning" } });
    expect(wrapper.get(".flare-input__field").classes()).toContain("is-warning");
    expect(wrapper.get("input").attributes("aria-invalid")).toBeUndefined();
  });

  it("starts an autosize textarea at minRows and stops the manual resize handle", () => {
    const wrapper = mount(FlareInput, { props: { multiline: true, autosize: { minRows: 4, maxRows: 14 } } });
    expect(wrapper.get("textarea").attributes("rows")).toBe("4");
    expect(wrapper.get(".flare-input__field").classes()).toContain("is-autosize");
  });

  it("groups an input and a button as one named row", () => {
    const wrapper = mount(FlareInputGroup, { props: { label: "Icon" }, slots: { default: () => [mountless(FlareInput), mountless(FlareButton, { label: "Pick" })] } });
    expect(wrapper.attributes("role")).toBe("group");
    expect(wrapper.attributes("aria-label")).toBe("Icon");
    expect(wrapper.find(".flare-input").exists()).toBe(true);
    expect(wrapper.find(".flare-button").exists()).toBe(true);
  });
});

import { h, type Component } from "vue";
function mountless(component: Component, props: Record<string, unknown> = {}) {
  return h(component, props);
}
