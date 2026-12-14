// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareProfilePanel from "./FlareProfilePanel.vue";
import FlareScreen from "../layout/FlareScreen.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; });

describe("FlareProfilePanel", () => {
  it("keeps identity and QR outside the named sidebar navigation and delegates the current entry", async () => {
    const actions: string[] = [];
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider('zh-CN');
      return () => h(FlareProfilePanel, { user: { id: 'u', name: '林夏', flareId: 'lin' }, layout: 'sidebar',
        sections: [{ title: '账号', items: [{ key: 'privacy', label: '隐私与安全', current: true }] }],
        onQr: () => actions.push('qr'), onAction: item => actions.push(item.key),
      });
    } }));
    const navigation = host.get('[role="navigation"]');
    expect(navigation.attributes('aria-labelledby')).toBe(host.get('.flare-profile__meta').attributes('id'));
    expect(navigation.find('.flare-profile__hdr').exists()).toBe(false);
    expect(navigation.find('.flare-profile__qr').exists()).toBe(false);
    const current = navigation.get('[aria-current="true"]');
    await current.trigger('click');
    await host.get('.flare-profile__qr').trigger('click');
    expect(actions).toEqual(['privacy', 'qr']);
  });

  it("retains menu nodes and selection when restoring the identity on the page layout", async () => {
    const layout = ref<"page" | "sidebar">('sidebar');
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider('en-US');
      return () => h(FlareScreen, { title: 'Me' }, {
        default: () => h(FlareProfilePanel, {
          user: { id: 'u', name: 'Lin' }, layout: layout.value, showIdentity: layout.value === 'page',
          sections: [{ title: 'Account', items: [{ key: 'profile', label: 'Profile', current: true }] }],
        }),
      });
    } }));
    const panel = host.getComponent(FlareProfilePanel);
    const row = panel.get('[aria-current="true"]').element;
    expect(panel.get('[role="navigation"]').attributes('aria-label')).toBe('Me');
    expect(panel.get('[role="navigation"]').attributes('aria-labelledby')).toBeUndefined();
    expect(panel.find('.flare-profile__hdr').exists()).toBe(false);
    layout.value = 'page';
    await nextTick();
    expect(panel.find('[role="navigation"]').exists()).toBe(false);
    expect(panel.get('[aria-current="true"]').element).toBe(row);
    expect(panel.find('.flare-profile__hdr').exists()).toBe(true);
  });

  it("does not leave a heading or blank card for unavailable empty sections", () => {
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider('zh-CN');
      return () => h(FlareProfilePanel, { user: { id: 'u', name: '林夏' }, sections: [
        { title: '未提供的服务', items: [] },
        { title: '常用功能', items: [{ key: 'moments', label: '圈子' }] },
      ] });
    } }));
    expect(host.findAll('h2').map(heading => heading.text())).toEqual(['常用功能']);
    expect(host.findAll('.flare-profile__section')).toHaveLength(1);
    expect(host.findAll('.flare-profile__list')).toHaveLength(1);
  });
  it("shows the identity as content and no QR button when the host handles neither", () => {
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareProfilePanel as Component, { user: { id: "u_lin", name: "林夏" } });
      },
    }));
    expect(host.get(".flare-profile__identity").element.tagName).toBe("DIV");
    expect(host.find(".flare-profile__qr").exists()).toBe(false);
    expect(host.find(".flare-profile__chev").exists()).toBe(false);
    host.unmount();
    host = undefined;
  });

  it("opens the editor and the QR code from two separate, named buttons", async () => {
    const events: string[] = [];
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareProfilePanel as Component, {
          user: { id: "u_lin", name: "林夏", signature: "产品设计" },
          onEdit: () => events.push("edit"),
          onQr: () => events.push("qr"),
        });
      },
    }));
    const identity = host.get(".flare-profile__identity");
    const qr = host.get(".flare-profile__qr");
    expect(identity.element.tagName).toBe("BUTTON");
    expect(identity.attributes("aria-label")).toBe("林夏，编辑资料");
    expect(host.get(".flare-profile__meta .flare-profile__sig").text()).toBe("产品设计");
    expect(identity.element.contains(qr.element)).toBe(false);
    expect(qr.attributes("aria-label")).toBe("我的二维码");
    await qr.trigger("click");
    await identity.trigger("click");
    expect(events).toEqual(["qr", "edit"]);
  });

  // The Flutter panel draws a title per section; the Vue one dropped them, so a grouped profile center had none.
  it("draws each section's title above its card and names the card by it, and the footer under it", () => {
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareProfilePanel as Component, {
          user: { id: "u_lin", name: "林夏" },
          sections: [
            { title: "服务", items: [{ key: "wallet", label: "钱包" }], footer: "余额与账单" },
            { items: [{ key: "settings", label: "设置" }] },
          ],
        });
      },
    }));
    const titles = host.findAll(".flare-profile__section-title");
    expect(titles.map((title) => title.text())).toEqual(["服务"]);
    expect(host.findAll(".flare-profile__section")).toHaveLength(2);
    const cards = host.findAll(".flare-profile__list");
    expect(cards).toHaveLength(2);
    expect(cards[0].attributes("role")).toBe("group");
    expect(cards[0].attributes("aria-labelledby")).toBe(titles[0].attributes("id"));
    expect(cards[1].attributes("role")).toBeUndefined();
    expect(host.get(".flare-profile__section-footer").text()).toBe("余额与账单");
    expect(host.text()).toContain("钱包");
  });
});

it("names the identity destination supplied by the host without conflating the QR intent", async () => {
  const events: string[] = [];
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareProfilePanel as Component, {
        user: { id: "u_lin", name: "林夏" }, identityActionLabel: "个人中心",
        onEdit: () => events.push("profile"), onQr: () => events.push("qr"),
      });
    },
  }));
  expect(host.get(".flare-profile__identity").attributes("aria-label")).toBe("个人中心");
  await host.get(".flare-profile__qr").trigger("click");
  expect(events).toEqual(["qr"]);
  await host.get(".flare-profile__identity").trigger("click");
  expect(events).toEqual(["qr", "profile"]);
});

describe("the 我 page's identity and services", () => {
  const wallet = { key: "plugin:w", label: "钱包", icon: "wallet" };
  const schedule = { key: "plugin:s", label: "日程", icon: "calendar" };
  function panel(services: unknown, events: string[] = []) {
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareProfilePanel as Component, {
        user: { id: "u_lin", name: "林夏", flareId: "lin" }, services,
        sections: [{ items: [{ key: "settings", label: "设置" }] }],
        onEdit: () => events.push("edit"), onAction: (item: { key: string }) => events.push(item.key), onAllServices: () => events.push("all"),
        onManageServices: () => events.push("manage"),
      });
    } }));
    return host;
  }

  it("draws the identity avatar at the meIdentityAvatarSize token (64) and the account as Flare ID · id", () => {
    const wrapper = panel(null);
    expect(wrapper.getComponent({ name: "FlareAvatar" }).props("size")).toBe(64);
    expect(wrapper.get(".flare-profile__id").text()).toBe("Flare ID · lin");
  });

  it("leaves the services out when there are none", () => {
    const wrapper = panel(null);
    expect(wrapper.find(".flare-profile__services").exists()).toBe(false);
    expect(wrapper.text()).not.toContain("常用服务");
  });

  it("allows direct access and management of a sole unpinned service", async () => {
    const events: string[] = [];
    const wrapper = panel({ items: [], catalog: [wallet], heading: false, all: false }, events);
    expect(wrapper.text()).not.toContain("常用服务");
    expect(wrapper.text()).not.toContain("全部服务");
    await wrapper.findAll(".flare-settings__row").find((row) => row.text().includes("钱包"))!.trigger("click");
    await wrapper.get('[aria-label="管理服务"]').trigger("click");
    expect(events).toEqual(["plugin:w", "manage"]);
  });

  it.each([
    { catalog: [wallet, schedule], all: true, label: "全部服务", event: "all" },
    { catalog: [], all: false, label: "管理隐藏服务", event: "manage" },
  ])("keeps $label reachable when nothing is pinned", async ({ catalog, all, label, event }) => {
    const events: string[] = [];
    const wrapper = panel({ items: [], catalog, all, heading: false }, events);
    expect(wrapper.find(".flare-quick-tiles").exists()).toBe(false);
    const row = wrapper.get(".flare-settings__row");
    expect(row.text()).toBe(label);
    await row.trigger("click");
    expect(events).toEqual([event]);
  });

  it("heads several services 常用服务 with a 全部服务 link and their shortcuts side by side", async () => {
    const events: string[] = [];
    const wrapper = panel({ items: [wallet, { ...schedule, tag: "需更新" }], catalog: [wallet, schedule], heading: true, all: true }, events);
    const section = wrapper.get(".flare-profile__services");
    expect(section.get("h2").text()).toBe("常用服务");
    expect(section.attributes("aria-labelledby")).toBe(section.get(".flare-section-title").attributes("id"));
    expect(section.findAll(".flare-icon-tile--quick").map((tile) => tile.attributes("data-tile-tone"))).toEqual(["green", "orange"]);
    const shortcuts = section.findAll(".flare-quick-tiles__item");
    expect(shortcuts.map((button) => button.text())).toEqual(["钱包", "日程需更新"]);
    await shortcuts[1]!.trigger("click");
    await section.get(".flare-profile__services-all").trigger("click");
    expect(section.get(".flare-profile__services-all").text()).toBe("全部服务");
    expect(events).toEqual(["plugin:s", "all"]);
  });
});
