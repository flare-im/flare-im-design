// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareDynamicTags from "./FlareDynamicTags.vue";

describe("FlareDynamicTags", () => {
  it("adds a typed value on Enter and skips a duplicate", async () => {
    const wrapper = mount(FlareDynamicTags, { props: { modelValue: ["a.example"], label: "Domains" }, attachTo: document.body });
    await wrapper.get("button.flare-dynamic-tags__add").trigger("click");
    const input = wrapper.get(".flare-dynamic-tags__field input");
    await input.setValue("b.example");
    await input.trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([["a.example", "b.example"]]);
    await wrapper.setProps({ modelValue: ["a.example", "b.example"] });
    await input.setValue("a.example");
    await input.trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("update:modelValue")).toHaveLength(1);
    wrapper.unmount();
  });

  it("removes a value from its tag's remove key", async () => {
    const wrapper = mount(FlareDynamicTags, { props: { modelValue: ["a", "b"] } });
    await wrapper.findAll("button.flare-tag__close")[0].trigger("click");
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([["b"]]);
  });

  it("keeps a refused value in the field with the host's message", async () => {
    const wrapper = mount(FlareDynamicTags, { props: { modelValue: [], validate: (v: string) => (v.includes(" ") ? "No spaces" : null) }, attachTo: document.body });
    await wrapper.get("button.flare-dynamic-tags__add").trigger("click");
    const input = wrapper.get(".flare-dynamic-tags__field input");
    await input.setValue("a b");
    await input.trigger("keydown", { key: "Enter" });
    expect(wrapper.emitted("update:modelValue")).toBeUndefined();
    expect(wrapper.get("[role=alert]").text()).toBe("No spaces");
    wrapper.unmount();
  });

  it("hides the add key at max", () => {
    const wrapper = mount(FlareDynamicTags, { props: { modelValue: ["a", "b"], max: 2 } });
    expect(wrapper.find("button.flare-dynamic-tags__add").exists()).toBe(false);
  });
});
