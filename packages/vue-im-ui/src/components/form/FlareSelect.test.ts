// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { NSelect } from "naive-ui";
import { afterEach, describe, expect, it } from "vitest";
import { h, nextTick } from "vue";
import FlareSelect from "./FlareSelect.vue";

const hosts: { unmount(): void }[] = [];
afterEach(() => hosts.splice(0).forEach((host) => host.unmount()));
const settle = async () => {
  for (let i = 0; i < 4; i++) await nextTick();
};

describe("FlareSelect", () => {
  it("draws its menu in a body layer, outside a clipping container", async () => {
    const picked: unknown[] = [];
    const host = mount(
      { render: () => h("div", { class: "clip", style: "overflow: hidden; height: 40px" }, [h(FlareSelect, { options: [{ value: "a", label: "Alpha" }, { value: "b", label: "Beta" }], modelValue: "", "onUpdate:modelValue": (v: unknown) => picked.push(v) })]) },
      { attachTo: document.body },
    );
    hosts.push(host);
    host.getComponent(NSelect).vm.$emit("update:show", true);
    await settle();
    const options = [...document.querySelectorAll<HTMLElement>(".n-base-select-option")];
    expect(options.map((o) => o.textContent)).toEqual(["Alpha", "Beta"]);
    expect(options.every((o) => !host.get(".clip").element.contains(o))).toBe(true);
    options[1].click();
    await settle();
    expect(picked).toEqual(["b"]);
  });

  it("names NSelect's tab stop from the title and reports the popup state there", async () => {
    const wrapper = mount(FlareSelect, { props: { title: "Brand theme", options: [{ value: "violet", label: "Violet" }], modelValue: "violet" } });
    const stop = () => wrapper.get('[role="combobox"]');
    expect(stop().attributes("tabindex")).toBe("0");
    expect(stop().attributes("aria-label")).toBe("Brand theme");
    expect(stop().attributes("aria-haspopup")).toBe("listbox");
    expect(stop().attributes("aria-expanded")).toBe("false");
    wrapper.getComponent(NSelect).vm.$emit("update:show", true);
    await nextTick();
    expect(stop().attributes("aria-expanded")).toBe("true");
  });

  it("joins a field label and the shown value as its name", () => {
    const wrapper = mount(FlareSelect, { props: { id: "theme", options: [{ value: "violet", label: "Violet" }], modelValue: "violet", ariaDescribedby: "theme-hint" } });
    const stop = wrapper.get('[role="combobox"]');
    expect(stop.attributes("id")).toBe("theme");
    expect(stop.attributes("aria-describedby")).toBe("theme-hint");
    expect(wrapper.get("#theme-value").text()).toBe("Violet");
  });

  it("keeps a hover tooltip apart from the accessible name", () => {
    const wrapper = mount(FlareSelect, { props: { options: [{ value: 1, label: "One" }], modelValue: 1, tooltip: "Pick a number", ariaLabel: "Number" } });
    expect(wrapper.attributes("title")).toBe("Pick a number");
    expect(wrapper.get('[role="combobox"]').attributes("aria-label")).toBe("Number");
  });

  it("hands option groups to NSelect and keeps non-string values", async () => {
    const groups = [{ value: 1, label: "One" }, { type: "group" as const, key: "more", label: "More", children: [{ value: 2, label: "Two" }, { value: 3, label: "Three", disabled: true }] }];
    const wrapper = mount(FlareSelect, { props: { options: groups, modelValue: 1, size: "sm" } });
    const select = wrapper.getComponent(NSelect);
    expect(select.props("options")).toEqual(groups);
    expect(select.props("value")).toBe(1);
    expect(select.props("size")).toBe("small");
    select.vm.$emit("update:value", 2);
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([2]);
    expect(wrapper.emitted("change")?.[0]).toEqual([2]);
  });

  it("passes arrays with multiple", () => {
    const wrapper = mount(FlareSelect, { props: { options: [{ value: 1, label: "One" }, { value: 2, label: "Two" }], modelValue: [1], multiple: true } });
    const select = wrapper.getComponent(NSelect);
    expect(select.props("multiple")).toBe(true);
    expect(select.props("value")).toEqual([1]);
    select.vm.$emit("update:value", [1, 2]);
    expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([[1, 2]]);
  });

  it("clears a string value to empty and an array to []", () => {
    const single = mount(FlareSelect, { props: { options: [{ value: "a", label: "A" }], modelValue: "a", clearable: true } });
    single.getComponent(NSelect).vm.$emit("update:value", null);
    single.getComponent(NSelect).vm.$emit("clear");
    expect(single.emitted("update:modelValue")?.[0]).toEqual([""]);
    expect(single.emitted("clear")).toHaveLength(1);
    const many = mount(FlareSelect, { props: { options: [{ value: "a", label: "A" }], modelValue: ["a"], clearable: true, multiple: true } });
    many.getComponent(NSelect).vm.$emit("update:value", null);
    expect(many.emitted("update:modelValue")?.[0]).toEqual([[]]);
  });

  it("types to filter only when filterable, and creates values only with tag", () => {
    const plain = mount(FlareSelect, { props: { options: [{ value: "a", label: "Alpha" }], modelValue: "", tag: true } });
    expect(plain.getComponent(NSelect).props("tag")).toBe(false);
    const tagged = mount(FlareSelect, { props: { options: [{ value: "a", label: "Alpha" }], modelValue: "", filterable: true, tag: true } });
    expect(plain.getComponent(NSelect).props("filterable")).toBe(false);
    expect(tagged.getComponent(NSelect).props("tag")).toBe(true);
    expect(tagged.getComponent(NSelect).props("filterable")).toBe(true);
  });

  it("says it is loading on its focus input", () => {
    const wrapper = mount(FlareSelect, { props: { options: [], modelValue: "", loading: true } });
    expect(wrapper.get('[role="combobox"]').attributes("aria-busy")).toBe("true");
    expect(wrapper.getComponent(NSelect).props("loading")).toBe(true);
  });

  it("takes Escape for its open menu so the surface around it does not close", async () => {
    const wrapper = mount(FlareSelect, { props: { options: [{ value: "a", label: "A" }], modelValue: "" }, attachTo: document.body });
    hosts.push(wrapper);
    wrapper.getComponent(NSelect).vm.$emit("update:show", true);
    await nextTick();
    const event = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true });
    wrapper.get('[role="combobox"]').element.dispatchEvent(event);
    await nextTick();
    expect(event.defaultPrevented).toBe(true);
    expect(wrapper.getComponent(NSelect).props("show")).toBe(false);
  });
});
