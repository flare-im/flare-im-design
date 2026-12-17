// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareSteps from "./FlareSteps.vue";

const items = [{ title: "Inspect" }, { title: "Upload" }, { title: "Verify" }];

describe("FlareSteps", () => {
  it("marks steps before current done, current in progress and the rest waiting", () => {
    const wrapper = mount(FlareSteps, { props: { items, current: 1 } });
    expect(wrapper.findAll(".flare-steps__marker")).toHaveLength(items.length);
    const steps = wrapper.findAll("li");
    expect(steps.map((s) => s.classes().find((c) => c.startsWith("is-")))).toEqual(["is-finish", "is-process", "is-wait"]);
    expect(steps[1].attributes("aria-current")).toBe("step");
    expect(steps[0].get(".flare-steps__state").text()).toBe("（已完成）");
  });

  it("shows bars without numbered markers and keeps the spoken progress through completion", async () => {
    const wrapper = mount(FlareSteps, { props: { items, current: 1, variant: "bar", label: "发布进度" } });
    expect(wrapper.classes()).toContain("flare-steps--bar");
    expect(wrapper.attributes("aria-label")).toBe("发布进度");
    expect(wrapper.find(".flare-steps__marker").exists()).toBe(false);
    expect(wrapper.findAll("li").map((item) => item.text())).toEqual(["Inspect（已完成）", "Upload（进行中）", "Verify（未开始）"]);
    expect(wrapper.get('[aria-current="step"]').text()).toContain("Upload");
    await wrapper.setProps({ status: "error" });
    expect(wrapper.get('[aria-current="step"]').text()).toBe("Upload（出错）");
    await wrapper.setProps({ current: items.length });
    expect(wrapper.find("[aria-current]").exists()).toBe(false);
    expect(wrapper.findAll(".is-finish")).toHaveLength(items.length);
  });

  it("shows a failed current step", () => {
    const wrapper = mount(FlareSteps, { props: { items, current: 2, status: "error" } });
    expect(wrapper.findAll("li")[2].classes()).toContain("is-error");
  });

  it("draws the content slot under a step", () => {
    const wrapper = mount(FlareSteps, { props: { items, current: 1, orientation: "vertical" }, slots: { content: `<template #content="{ index }"><em v-if="index === 1">42%</em></template>` } });
    expect(wrapper.classes()).toContain("flare-steps--vertical");
    expect(wrapper.findAll("em").map((e) => e.text())).toEqual(["42%"]);
  });
});
