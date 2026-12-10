// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { expect, it } from "vitest";
import FlareAmountInput from "./FlareAmountInput.vue";

it("keeps exact decimal text with a currency prefix and an accessible trailing action", async () => {
  const wrapper = mount(FlareAmountInput, { props: { modelValue: "245.80", currencySymbol: "¥", actionLabel: "All", maxLength: 32 } });
  const input = wrapper.get("input");
  expect(input.attributes("inputmode")).toBe("decimal");
  expect(input.attributes("maxlength")).toBe("32");
  expect(wrapper.get(".flare-input__prefix").text()).toBe("¥");
  expect(wrapper.text()).not.toContain("/32");
  await input.setValue("0.01");
  expect(wrapper.emitted("update:modelValue")).toEqual([["0.01"]]);
  const all = wrapper.get("button");
  expect(all.element.closest("[aria-hidden='true']")).toBeNull();
  await all.trigger("click");
  expect(wrapper.emitted("action")).toHaveLength(1);
  await wrapper.setProps({ actionDisabled: true });
  expect(all.attributes("disabled")).toBeDefined();
});
