// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { h } from "vue";
import { expect, it } from "vitest";
import FlareListRow from "./FlareListRow.vue";

it("keeps status text visible and gives the row and its trailing action distinct targets", async () => {
  const wrapper = mount(FlareListRow, {
    props: { title: "Front", subtitle: "Uploaded", statusIcon: "check", statusFilled: true, tone: "success", selectable: true, selected: true },
    slots: { trailing: () => h("button", "View") },
  });
  expect(wrapper.get(".flare-list-row__icon").attributes("aria-hidden")).toBe("true");
  expect(wrapper.get(".flare-list-row__icon").classes()).toContain("is-filled");
  expect(wrapper.get(".flare-list-row__subtitle").text()).toBe("Uploaded");
  const main = wrapper.get("button[aria-current='true']");
  const trailing = wrapper.get(".flare-list-row__trailing button");
  expect(main.element.contains(trailing.element)).toBe(false);
  await trailing.trigger("click");
  expect(wrapper.emitted("select")).toBeUndefined();
  await main.trigger("click");
  expect(wrapper.emitted("select")).toHaveLength(1);
});
