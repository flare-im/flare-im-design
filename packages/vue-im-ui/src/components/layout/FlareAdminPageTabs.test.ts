// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareAdminPageTabs from "./FlareAdminPageTabs.vue";

const tabs = [
  { key: "home", label: "工作台", fixed: true },
  { key: "roles", label: "角色", pinned: true },
  { key: "users", label: "用户" },
  { key: "logs", label: "日志" },
];

describe("FlareAdminPageTabs", () => {
  it("selects another tab and never reports the active one again", async () => {
    const bar = mount(FlareAdminPageTabs, { props: { tabs, active: "users" } });
    const nodes = bar.findAll('[role="tab"]');
    expect(nodes.map((n) => n.attributes("aria-selected"))).toEqual(["false", "false", "true", "false"]);
    await nodes[2].trigger("click");
    await nodes[3].trigger("keydown", { key: "Enter" });
    expect(bar.emitted("select")).toEqual([["logs"]]);
    bar.unmount();
  });

  it("closes only open tabs: fixed and pinned tabs have no close button and ignore a middle click", async () => {
    const bar = mount(FlareAdminPageTabs, { props: { tabs, active: "home" } });
    expect(bar.findAll(".flare-admin-page-tabs__close")).toHaveLength(2);
    expect(bar.findAll(".flare-admin-page-tabs__pin")).toHaveLength(1);
    const nodes = bar.findAll('[role="tab"]');
    await nodes[0].trigger("auxclick", { button: 1 });
    await nodes[1].trigger("auxclick", { button: 1 });
    await nodes[3].trigger("auxclick", { button: 1 });
    await bar.findAll(".flare-admin-page-tabs__close")[0].trigger("click");
    expect(bar.emitted("close")).toEqual([["logs"], ["users"]]);
    expect(bar.emitted("select")).toBeUndefined();
    bar.unmount();
  });

  it("reorders only within a group and never drags the fixed tab", async () => {
    const bar = mount(FlareAdminPageTabs, { props: { tabs, active: "home" } });
    const nodes = bar.findAll('[role="tab"]');
    expect(nodes[0].attributes("draggable")).toBe("false");
    await nodes[3].trigger("dragstart");
    await nodes[1].trigger("drop"); // open → pinned: refused
    await nodes[3].trigger("dragstart");
    await nodes[2].trigger("drop");
    expect(bar.emitted("reorder")).toEqual([["logs", "users"]]);
    bar.unmount();
  });

  it("reports a reload of the active page when it is refreshable", async () => {
    const plain = mount(FlareAdminPageTabs, { props: { tabs, active: "users" } });
    expect(plain.findAll("button").length).toBe(4); // two arrows + two close buttons
    plain.unmount();
    const bar = mount(FlareAdminPageTabs, { props: { tabs, active: "users", refreshable: true } });
    const reload = bar.findAll("button").find((b) => b.attributes("aria-label")?.includes("刷新") || b.attributes("aria-label") === "Reload page");
    await reload!.trigger("click");
    expect(bar.emitted("refresh")).toEqual([["users"]]);
    bar.unmount();
  });
});
