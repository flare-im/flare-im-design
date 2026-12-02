// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareTree from "./FlareTree.vue";
import type { FlareTreeNode } from "./tree";

const nodes: FlareTreeNode[] = [
  { key: "app", label: "App", children: [{ key: "app.home", label: "Home" }, { key: "app.settings", label: "Settings", disabled: true }] },
  { key: "docs", label: "Docs" },
];

describe("FlareTree", () => {
  it("is a tree with one tab stop that folds with the arrow keys", async () => {
    const wrapper = mount(FlareTree, { props: { nodes }, attachTo: document.body });
    expect(wrapper.get("ul").attributes("role")).toBe("tree");
    expect(wrapper.findAll("li").map((li) => li.attributes("data-key"))).toEqual(["app", "docs"]);
    expect(wrapper.findAll("li[tabindex='0']")).toHaveLength(1);
    await wrapper.get("li[data-key='app']").trigger("keydown", { key: "ArrowRight" });
    expect(wrapper.emitted("update:expandedKeys")?.[0]).toEqual([["app"]]);
    wrapper.unmount();
  });

  it("selects a leaf and only folds a parent without checks", async () => {
    const wrapper = mount(FlareTree, { props: { nodes, expandedKeys: ["app"] } });
    const parent = wrapper.get("li[data-key='app']");
    await parent.trigger("click");
    expect(parent.attributes("aria-expanded")).toBe("false");
    expect(wrapper.find("li[data-key='app.home']").exists()).toBe(false);
    expect(wrapper.emitted("update:expandedKeys")).toEqual([[[]]]);
    expect(wrapper.emitted("update:selectedKey")).toBeUndefined();

    await parent.trigger("click");
    expect(parent.attributes("aria-expanded")).toBe("true");
    expect(wrapper.emitted("update:expandedKeys")?.at(-1)).toEqual([["app"]]);
    await wrapper.get("li[data-key='app.home']").trigger("click");
    expect(wrapper.emitted("update:selectedKey")?.[0]).toEqual(["app.home"]);
    expect(wrapper.emitted("select")?.[0]?.[0]).toBe("app.home");
    await wrapper.get("li[data-key='app.settings']").trigger("click");
    expect(wrapper.emitted("update:selectedKey")).toHaveLength(1);
  });

  it("checks a parent's enabled leaves and reads it as mixed", async () => {
    const wrapper = mount(FlareTree, { props: { nodes, expandedKeys: ["app"], checkable: true, checkedKeys: [] } });
    await wrapper.get("li[data-key='app']").trigger("click");
    expect(wrapper.emitted("update:checkedKeys")?.[0]).toEqual([["app.home"]]);
    await wrapper.setProps({ checkedKeys: ["app.home"] });
    expect(wrapper.get("li[data-key='app']").attributes("aria-checked")).toBe("mixed");
  });

  it("keeps matches of a filter with their ancestors open", () => {
    const wrapper = mount(FlareTree, { props: { nodes, filter: "home" } });
    expect(wrapper.findAll("li").map((li) => li.attributes("data-key"))).toEqual(["app", "app.home"]);
  });
});
