// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareContactDetail from "./FlareContactDetail.vue";
import FlareScreen from "../layout/FlareScreen.vue";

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
  it("draws the host's after rows under the profile card, before the action row", () => {
    host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareContactDetail as Component, { contact, onEdit: () => {}, onMessage: () => {} }, { after: () => h("p", { class: "host-after" }, "朋友的动态") });
      },
    }));
    const order = Array.from((host.element as HTMLElement).querySelectorAll<HTMLElement>(".flare-contact-detail__card, .host-after, .flare-contact-detail__actions")).map((node) => node.className);
    expect(order).toEqual([expect.stringContaining("flare-contact-detail__card"), "host-after", expect.stringContaining("flare-contact-detail__actions")]);
  });

  it("draws the host's context lines under the signature, dropping empty ones, and none by default", () => {
    const wrapper = mountDetail({ contact: { ...contact, signature: "在路上" }, contextLines: ["这是我", "  ", "由 周屿 推荐"] });
    const identity = wrapper.get(".flare-contact-detail__identity");
    expect(identity.findAll(".flare-contact-detail__context").map((line) => line.text())).toEqual(["这是我", "由 周屿 推荐"]);
    const order = Array.from(identity.element.children).map((node) => node.className.split(" ")[0]);
    expect(order.indexOf("flare-contact-detail__sig")).toBeLessThan(order.indexOf("flare-contact-detail__context"));
    host?.unmount();
    expect(mountDetail({}).find(".flare-contact-detail__context").exists()).toBe(false);
  });

  it("offers only the intents the host handles, so a stranger gets no friend-only actions", () => {
    const view = mountDetail({ onMessage: () => {} });
    expect(view.findAll(".flare-contact-detail__actions button").map((button) => button.text())).toEqual(["发消息"]);
    expect(view.find(".flare-contact-detail__foot").exists()).toBe(false);
    // No public handle: the account id is internal and never shown.
    expect(view.find(".flare-contact-detail__card").exists()).toBe(false);
    expect(view.text()).not.toContain("u_lin");
    expect(view.find('[role="switch"]').exists()).toBe(false);
  });

  it("gives a friend editable remark and description rows, the star switch and the danger zone", async () => {
    const events: string[] = [];
    const view = mountDetail({
      contact: { ...contact, remark: "设计评审", flareId: "linxia" }, description: "响应快",
      onMessage: () => events.push("message"), onCall: () => events.push("call"),
      onEdit: () => events.push("edit"), onEditDescription: () => events.push("editDescription"),
      onToggleStar: () => events.push("star"), onBlock: () => events.push("block"), onRemove: () => events.push("remove"),
      disabledActions: ["call"],
    });
    const actions = view.findAll(".flare-contact-detail__actions button");
    expect(actions.map((button) => button.text())).toEqual(["发消息", "语音通话"]);
    expect(actions[1].attributes("disabled")).toBeDefined();
    const rows = view.findAll(".flare-settings__row");
    expect(rows.map((row) => row.get(".flare-settings__label").text())).toEqual(["IM ID", "备注", "描述", "星标好友"]);
    expect(rows[0].find(".flare-settings__chev").exists()).toBe(false);
    expect(rows[1].find(".flare-settings__chev").exists()).toBe(true);
    await rows[1].trigger("click");
    await rows[3].trigger("click");
    const foot = view.findAll(".flare-contact-detail__foot button");
    expect(foot.map((button) => button.text())).toEqual(["加入黑名单", "删除好友"]);
    await foot[1].trigger("click");
    expect(events).toEqual(["edit", "star", "remove"]);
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
    expect(view.findAll(".flare-contact-detail__extra button").map((button) => button.text())).toEqual(["举报"]);
    expect(view.element.lastElementChild?.className).toContain("flare-contact-detail__actions");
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
    const extra = view.get(".flare-contact-detail__extra button");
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

it("adapts to the detail reading column without changing profile or action intents", async () => {
  const layout = ref<"page" | "detail">("detail");
  const message = () => {};
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareScreen, { layout: layout.value }, () => h(FlareContactDetail, { contact, onMessage: message }));
  } }));
  const detail = host.getComponent(FlareContactDetail);
  const identity = host.get(".flare-contact-detail__name").element;
  expect(detail.classes()).toContain("is-detail");
  expect(host.get('[data-contact-action="message"]').classes()).not.toContain("is-block");
  await host.get('[data-contact-action="message"]').trigger("click");
  layout.value = "page"; await nextTick();
  expect(host.get(".flare-contact-detail__name").element).toBe(identity);
  expect(host.get('[data-contact-action="message"]').classes()).toContain("is-block");
  await host.get('[data-contact-action="message"]').trigger("click");
  expect(detail.emitted("message")).toEqual([[], []]);
});
