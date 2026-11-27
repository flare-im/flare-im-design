// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import FlareSelect from "./FlareSelect.vue";

describe("FlareSelect", () => {
  it("exposes the field title and popup state on its trigger", async () => {
    const wrapper = mount(FlareSelect, {
      props: {
        title: "Brand theme",
        options: [{ value: "violet", label: "Violet" }],
        modelValue: "violet",
      },
    });

    const trigger = wrapper.get("button.flare-select__trigger");
    expect(trigger.attributes("aria-label")).toBe("Brand theme");
    expect(trigger.attributes("aria-expanded")).toBe("false");
    await trigger.trigger("click");
    expect(trigger.attributes("aria-expanded")).toBe("true");
  });
});

describe("FlareSelect capabilities", () => {
  const groups = [
    { value: 1, label: "One" },
    { type: "group" as const, key: "more", label: "More", children: [{ value: 2, label: "Two" }, { value: 3, label: "Three", disabled: true }] },
  ];

  it("keeps a hover tooltip apart from the accessible name", () => {
    const wrapper = mount(FlareSelect, { props: { options: groups, modelValue: 1, tooltip: "Pick a number", ariaLabel: "Number" } });
    const trigger = wrapper.get("button.flare-select__trigger");
    expect(trigger.attributes("title")).toBe("Pick a number");
    expect(trigger.attributes("aria-label")).toBe("Number");
  });

  it("draws option groups and keeps non-string values", async () => {
    const wrapper = mount(FlareSelect, { props: { options: groups, modelValue: 1 } });
    await wrapper.get("button.flare-select__trigger").trigger("click");
    expect(wrapper.get(".flare-select__group").text()).toBe("More");
    const two = wrapper.findAll("button.flare-select__option").find((o) => o.text() === "Two")!;
    await two.trigger("click");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([2]);
  });

  it("toggles values into an array with multiple and stays open", async () => {
    const wrapper = mount(FlareSelect, { props: { options: groups, modelValue: [1], multiple: true } });
    await wrapper.get("button.flare-select__trigger").trigger("click");
    expect(wrapper.get(".flare-select__list").attributes("aria-multiselectable")).toBe("true");
    const two = wrapper.findAll("button.flare-select__option").find((o) => o.text() === "Two")!;
    await two.trigger("click");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([[1, 2]]);
    expect(wrapper.get("button.flare-select__trigger").attributes("aria-expanded")).toBe("true");
  });

  it("clears a string value to empty and an array to []", async () => {
    const single = mount(FlareSelect, { props: { options: [{ value: "a", label: "A" }], modelValue: "a", clearable: true } });
    await single.get("button.flare-select__clear").trigger("click");
    expect(single.emitted("update:modelValue")?.[0]).toEqual([""]);
    expect(single.emitted("clear")).toHaveLength(1);
    const many = mount(FlareSelect, { props: { options: [{ value: "a", label: "A" }], modelValue: ["a"], clearable: true, multiple: true } });
    await many.get("button.flare-select__clear").trigger("click");
    expect(many.emitted("update:modelValue")?.[0]).toEqual([[]]);
  });

  it("filters by label and offers a typed value with tag", async () => {
    const wrapper = mount(FlareSelect, { props: { options: [{ value: "a", label: "Alpha" }, { value: "b", label: "Beta" }], modelValue: "", filterable: true, tag: true } });
    await wrapper.get("button.flare-select__trigger").trigger("click");
    await wrapper.get("input.flare-select__search").setValue("gam");
    expect(wrapper.findAll("button.flare-select__option").map((o) => o.text())).toEqual(["添加「gam」"]);
    await wrapper.get("button.flare-select__option.is-create").trigger("click");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual(["gam"]);
  });

  it("says it is loading on the trigger and in the menu", async () => {
    const wrapper = mount(FlareSelect, { props: { options: [], modelValue: "", loading: true } });
    const trigger = wrapper.get("button.flare-select__trigger");
    expect(trigger.attributes("aria-busy")).toBe("true");
    await trigger.trigger("click");
    expect(wrapper.get(".flare-select__note").attributes("role")).toBe("status");
  });
});
