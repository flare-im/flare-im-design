// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { afterEach, expect, it } from "vitest";
import type { FlarePluginPageViewModel } from "../../shared/contracts/plugin-ui";
import FlarePluginPage from "./FlarePluginPage.vue";

enableAutoUnmount(afterEach);
const money = (minor: string) => ({ kind: "money", minor, scale: 2, currency: "CNY" } as const);
const records = (sent: boolean): FlarePluginPageViewModel => ({
  available: true, title: "红包记录", fields: [], actions: [],
  blocks: [
    { kind: "hero", label: sent ? "今年共发出" : "今年共收到", value: "123.45", format: money("12345"), amount: true, tone: "neutral" },
    { kind: "fields", fields: [{ label: "红包个数", value: "37", format: { kind: "count", count: 37 } }] },
    { kind: "rows", source: sent ? "plugin.redpacket.ui.sent" : "plugin.redpacket.ui.received", icon: "red-packet",
      columns: ["金额", "标题", "时间", "状态"].map(label => ({ label, format: label === "时间" ? "time" : "text" })),
      actions: [{ id: "packet", label: "查看", target: { kind: "page", page: "packet" } }],
      rows: [{ key: "p", actions: [{ id: "packet", input: { packetId: "p" } }],
        cells: [{ text: "8.89", format: money("889") }, sent ? { text: "普通红包" } : { text: "u", format: { kind: "person", userId: "u" } },
          { text: "", timeMs: 1797465600000 }, { text: "已领完" }] }] },
  ],
});

it("keeps annual and row amounts out of hidden markup and remasks on tab, blur, background and navigation", async () => {
  const page = { pluginId: "plugin.redpacket", page: "received" };
  const wrapper = mount(FlarePluginPage, { props: { page, view: records(false), resolveUser: () => ({ name: "林夏" }) } });
  await flushPromises();
  const masked = () => {
    expect(wrapper.html()).not.toMatch(/123\.45|8\.89/);
    expect(wrapper.text()).toContain("••••");
  };
  const reveal = async () => {
    await wrapper.get("[data-packet-reveal]").trigger("click");
    expect(wrapper.text()).toContain("123.45");
    expect(wrapper.text()).toContain("8.89");
  };
  masked();
  expect(wrapper.text()).toContain("林夏");
  expect(wrapper.text()).toContain("37");
  await reveal();
  window.dispatchEvent(new Event("blur"));
  await flushPromises();
  masked();
  await reveal();
  await wrapper.setProps({ visible: false });
  await wrapper.setProps({ visible: true });
  masked();
  await reveal();
  await wrapper.setProps({ page: { ...page, page: "sent" }, view: records(true) });
  masked();
  expect(wrapper.text()).toContain("普通红包");
  expect(wrapper.text()).toContain("已退回");
  await reveal();
  await wrapper.get("[data-packet-record] button").trigger("click");
  masked();
  expect(wrapper.emitted("action")?.[0]).toEqual(["packet", { page: { ...page, page: "sent" }, row: { key: "p", input: { packetId: "p" } } }]);
});

it("remasks on a viewer change and prevents navigating a stale or unbound row", async () => {
  const page = { pluginId: "plugin.redpacket", page: "received" };
  const wrapper = mount(FlarePluginPage, { props: { page, view: records(false), viewerId: "first" } });
  await wrapper.get("[data-packet-reveal]").trigger("click");
  expect(wrapper.text()).toContain("123.45");
  await wrapper.setProps({ viewerId: "second", refreshing: true });
  expect(wrapper.html()).not.toMatch(/123\.45|8\.89/);
  await wrapper.get("[data-packet-record] button").trigger("click");
  await wrapper.setProps({ refreshing: false, view: { ...records(false), unavailableReason: "unbound_copy" } });
  await wrapper.get("[data-packet-record] button").trigger("click");
  expect(wrapper.emitted("action")).toBeUndefined();
});
