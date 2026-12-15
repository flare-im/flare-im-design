// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareContactDetail from "./FlareContactDetail.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; });

const contact = { id: "u_lin", name: "林夏", remark: "", presence: "online" as const };

function mountDetail(props: Record<string, unknown>) {
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareContactDetail as Component, { contact, ...props });
    },
  }));
  return host;
}

describe("FlareContactDetail", () => {
  it("centres the identity with 账号　<id> and puts the keys after the rows, then the host's after content", () => {
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareContactDetail as Component, { contact: { ...contact, flareId: "zhouyu", signature: "在路上" }, onRemarkAndTags: () => {}, onMessage: () => {} }, { after: () => h("p", { class: "host-after" }, "关系") });
      },
    }));
    expect(host.get(".flare-contact-detail__account").text()).toBe("账号\u3000zhouyu");
    expect(host.getComponent({ name: "FlareAvatar" }).props("size")).toBe(86);
    expect(host.get(".flare-contact-detail__context").text()).toBe("在路上");
    expect(host.text()).not.toContain("IM ID");
    const order = Array.from((host.element as HTMLElement).querySelectorAll<HTMLElement>(".flare-contact-detail__card, .flare-contact-detail__actions, .host-after")).map((node) => node.className);
    expect(order).toEqual([expect.stringContaining("flare-contact-detail__card"), expect.stringContaining("flare-contact-detail__actions"), "host-after"]);
    expect(host.get('[data-contact-action="message"]').classes()).toContain("is-block");
  });

  it("S016 clears the signature on a revoked grant and keeps the host context", async () => {
    const profile = ref({ ...contact, signature: "Private" });
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareContactDetail as Component, { contact: profile.value, contextLines: ["Context"] });
      },
    }));
    expect(host.findAll(".flare-contact-detail__context").map(row => row.text())).toEqual(["Private", "Context"]);
    profile.value.signature = "";
    await nextTick();
    expect(host.findAll(".flare-contact-detail__context").map(row => row.text())).toEqual(["Context"]);
  });

  it("draws the host's context lines under the 账号 line, dropping empty ones, and none by default", () => {
    const wrapper = mountDetail({ contact: { ...contact, flareId: "lin" }, contextLines: ["这是我", "  ", "由 周屿 推荐"] });
    const identity = wrapper.get(".flare-contact-detail__identity");
    expect(identity.findAll(".flare-contact-detail__context").map((line) => line.text())).toEqual(["这是我", "由 周屿 推荐"]);
    const order = Array.from(identity.element.children).map((node) => node.className.split(" ")[0]);
    expect(order.indexOf("flare-contact-detail__account")).toBeLessThan(order.indexOf("flare-contact-detail__context"));
    host?.unmount();
    expect(mountDetail({}).find(".flare-contact-detail__context").exists()).toBe(false);
  });

  it("offers only the intents the host handles, so a stranger gets no friend-only rows", () => {
    const view = mountDetail({ onMessage: () => {} });
    expect(view.findAll(".flare-contact-detail__actions button").map((button) => button.text())).toEqual(["发消息"]);
    expect(view.find(".flare-contact-detail__foot").exists()).toBe(false);
    // No public handle: the account id is internal and never shown.
    expect(view.find(".flare-contact-detail__card").exists()).toBe(false);
    expect(view.find(".flare-contact-detail__account").exists()).toBe(false);
    expect(view.text()).not.toContain("u_lin");
  });

  it("gives a friend the 备注与标签, 朋友的动态 and 朋友权限 rows and the danger zone", async () => {
    const events: string[] = [];
    const view = mountDetail({
      contact: { ...contact, flareId: "linxia" },
      onMessage: () => events.push("message"), onCall: () => events.push("call"),
      onRemarkAndTags: () => events.push("remarkAndTags"), onMoments: () => events.push("moments"), onPermissions: () => events.push("permissions"),
      onBlock: () => events.push("block"), onRemove: () => events.push("remove"),
      extraActions: [{ id: "report", label: "举报" }],
      disabledActions: ["call"],
    });
    const actions = view.findAll(".flare-contact-detail__actions button");
    expect(actions.map((button) => button.text())).toEqual(["发消息", "语音通话"]);
    expect(actions[1].attributes("disabled")).toBeDefined();
    const rows = view.findAll(".flare-settings__row");
    expect(rows.map((row) => row.get(".flare-settings__label").text())).toEqual(["备注与标签", "朋友的动态", "朋友权限"]);
    for (const row of rows) await row.trigger("click");
    const foot = view.findAll(".flare-contact-detail__foot button");
    expect(foot.map((button) => button.text())).toEqual(["举报", "加入黑名单", "删除好友"]);
    await foot[2].trigger("click");
    expect(events).toEqual(["remarkAndTags", "moments", "permissions", "remove"]);
  });
});

describe("FlareContactDetail primary action", () => {
  it("leads the action row with the host's primary action for a stranger, Message following as a secondary key", async () => {
    const events: string[] = [];
    const view = mountDetail({
      primaryActionLabel: "添加到通讯录",
      onPrimaryAction: () => events.push("primary"),
      onMessage: () => events.push("message"),
      extraActions: [{ id: "report", label: "举报" }],
    });
    const actions = view.findAll(".flare-contact-detail__actions button");
    expect(actions.map((button) => button.text())).toEqual(["添加到通讯录", "发消息"]);
    expect(actions[0].classes()).toContain("flare-button--primary");
    expect(actions.every((action) => action.classes().includes("flare-button--lg"))).toBe(true);
    expect(actions[1].classes()).not.toContain("flare-button--primary");
    expect(view.findAll(".flare-contact-detail__foot button").map((button) => button.text())).toEqual(["举报"]);
    await actions[0].trigger("click");
    expect(events).toEqual(["primary"]);
  });

  it("draws nothing without both the label and the listener, and busy disables it", () => {
    expect(mountDetail({ primaryActionLabel: "添加到通讯录" }).find(".flare-contact-detail__actions").exists()).toBe(false);
    expect(mountDetail({ onPrimaryAction: () => {} }).find(".flare-contact-detail__actions").exists()).toBe(false);
    const busy = mountDetail({ primaryActionLabel: "添加到通讯录", onPrimaryAction: () => {}, busy: true });
    const only = busy.get('[data-contact-action="primary"]');
    expect(only.attributes("disabled")).toBeDefined();
    expect(only.classes()).toContain("flare-button--primary");
  });

  it("primaryActionBusy spins and locks the primary key alone, and lets go when the host clears it", async () => {
    const events: string[] = [];
    const busy = ref(true);
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareContactDetail as Component, {
          contact,
          primaryActionLabel: "添加到通讯录",
          primaryActionBusy: busy.value,
          onPrimaryAction: () => events.push("primary"),
          onMessage: () => events.push("message"),
          extraActions: [{ id: "report", label: "举报" }],
        });
      },
    }));
    const view = host;
    const primary = view.get('[data-contact-action="primary"]');
    expect(primary.attributes("disabled")).toBeDefined();
    expect(primary.attributes("aria-busy")).toBe("true");
    expect(primary.find(".flare-button__spinner").exists()).toBe(true);
    expect(primary.text()).toBe("添加到通讯录");
    await primary.trigger("click");
    const message = view.get('[data-contact-action="message"]');
    expect(message.attributes("disabled")).toBeUndefined();
    expect(message.attributes("aria-busy")).toBe("false");
    await message.trigger("click");
    const extra = view.get(".flare-contact-detail__foot button");
    expect(extra.attributes("disabled")).toBeUndefined();
    expect(events).toEqual(["message"]);

    busy.value = false;
    await nextTick();
    expect(primary.attributes("disabled")).toBeUndefined();
    expect(primary.attributes("aria-busy")).toBe("false");
    expect(primary.find(".flare-button__spinner").exists()).toBe(false);
    await primary.trigger("click");
    expect(events).toEqual(["message", "primary"]);
  });
});
