// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { mount, flushPromises } from "@vue/test-utils";
import { defineComponent, h, ref, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveProvider } from "../../composables/useAdaptiveMode";
import FlareGroupDetail from "./FlareGroupDetail.vue";
import FlareFormSheet from "../general/FlareFormSheet.vue";
import FlareInput from "../general/FlareInput.vue";
import FlareSettingsList from "../profile/FlareSettingsList.vue";
import FlareGroupMemberGrid from "./FlareGroupMemberGrid.vue";
import FlareButton from "../general/FlareButton.vue";
import type { VueWrapper } from "@vue/test-utils";

/** The page's settings lists, without the closing action rows (report, leave). */
function pageSettings(wrapper: VueWrapper) {
  return wrapper.findAllComponents(FlareSettingsList).filter((list) => !list.classes().includes("flare-group-detail__foot"));
}
/** The labels of the closing action rows. */
function footLabels(wrapper: VueWrapper) {
  return [...wrapper.element.querySelectorAll(".flare-group-detail__foot .flare-settings__row")].map((row) => row.textContent?.trim());
}
import FlareRadioGroup from "../form/FlareRadioGroup.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
let host: ReturnType<typeof mount>;
/** What a group owner may manage, as the host's permission source answers it. */
const OWNER = { canManageInfo: true, canManageJoinSettings: true, canManageJoinRequests: true, canInvite: true, canDissolve: true };
const EVERY_ACTION = { canRemove: true, canMute: true, canChangeRole: true, canTransferOwner: true };
afterEach(() => { host?.unmount(); document.body.innerHTML = ""; });
it("keeps failed group edits, blocks empty names, and awaits a successful retry", async () => {
  let resolveSave: () => void = () => {};
  const submitEdit = vi.fn().mockRejectedValueOnce(new Error("Unavailable"))
    .mockImplementationOnce(() => new Promise<void>((resolve) => { resolveSave = resolve; }));
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      submitEdit, model: { groupId: "g", name: "Team", members: [], memberCount: 0,
        ownerId: "me", adminIds: [], mutedIds: [], capabilities: OWNER, memberActions: {}, discoverable: false },
    });
  } }), { attachTo: document.body });
  // 改名是管理者自己的一行「修改群名称」(和 iOS 一样);成员栅格的头部只写群名。
  await host.findAll(".flare-settings__row").find((row) => row.text().includes("修改群名称"))!.trigger("click");
  await flushPromises();
  const form = host.findComponent(FlareFormSheet);
  const input = host.findComponent(FlareInput);
  input.vm.$emit("update:modelValue", "   ");
  await flushPromises();
  expect(form.props("confirmDisabled")).toBe(true);
  form.vm.$emit("confirm");
  await flushPromises();
  expect(submitEdit).not.toHaveBeenCalled();
  input.vm.$emit("update:modelValue", "New team");
  await flushPromises();
  form.vm.$emit("confirm");
  await flushPromises();
  expect(form.props("open")).toBe(true);
  expect(form.props("error")).toBe("Unavailable");
  expect(input.props("modelValue")).toBe("New team");
  form.vm.$emit("confirm");
  await flushPromises();
  expect(form.props("busy")).toBe(true);
  form.vm.$emit("confirm");
  expect(submitEdit).toHaveBeenCalledTimes(2);
  resolveSave();
  await flushPromises();
  expect(form.props("open")).toBe(false);
});
it("emits openChat with positional (userIds, name) like the native onOpenChat", async () => {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [{ id: "a", name: "A" }, { id: "b", name: "B" }], memberCount: 2,
        ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false },
      onOpenChat: () => {},
    });
  } }), { attachTo: document.body });
  await flushPromises();
  await host.find(".flare-group-detail__actions button").trigger("click");
  const detail = host.findComponent(FlareGroupDetail);
  expect(detail.emitted("openChat")?.[0]).toEqual([["a", "b"], "Team"]);
});
it("picks invitees through checkbox rows and invites exactly the picked ids", async () => {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [{ id: "a", name: "A" }], memberCount: 1,
        ownerId: "a", adminIds: [], mutedIds: [], capabilities: OWNER, memberActions: {}, discoverable: false },
      invitableContacts: [{ id: "a", name: "A" }, { id: "b", name: "Bea" }, { id: "c", name: "Cai" }],
    });
  } }), { attachTo: document.body });
  await flushPromises();
  host.findComponent(FlareGroupMemberGrid).vm.$emit("addMember");
  await flushPromises();
  // Members already in the group are not offered; every row is one named checkbox.
  const boxes = () => [...document.body.querySelectorAll<HTMLElement>(".flare-contact-list [role=checkbox]")];
  expect(boxes().map((box) => box.getAttribute("aria-label"))).toEqual(["Bea", "Cai"]);
  (document.body.querySelector(".flare-contact-item__name") as HTMLElement).click();
  await flushPromises();
  boxes()[1].click();
  await flushPromises();
  boxes()[1].click();
  await flushPromises();
  expect(boxes().map((box) => box.getAttribute("aria-checked"))).toEqual(["true", "false"]);
  host.findComponent(FlareGroupDetail).findAllComponents(FlareButton).find((b) => b.text() === "邀请成员")!.vm.$emit("click");
  expect(host.findComponent(FlareGroupDetail).emitted("inviteMembers")).toEqual([[["b"]]]);
});

it("names the target role and mute state in member intents", async () => {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", memberCount: 2, ownerId: "me", adminIds: ["ivy"], mutedIds: [], capabilities: OWNER, memberActions: { ivy: EVERY_ACTION }, discoverable: false,
        members: [{ id: "me", name: "Me" }, { id: "ivy", name: "Ivy" }] },
    });
  } }), { attachTo: document.body });
  const grid = host.findComponent(FlareGroupMemberGrid);
  const detail = host.findComponent(FlareGroupDetail);
  const pick = async (label: string) => {
    grid.vm.$emit("select", "ivy");
    await flushPromises();
    const button = host.findAllComponents(FlareButton).find((b) => b.text() === label);
    if (!button) throw new Error(`no ${label} button`);
    await button.trigger("click");
  };
  await pick("Remove admin");
  await pick("Mute");
  expect(detail.emitted("promoteMember")).toEqual([["ivy", false]]);
  expect(detail.emitted("muteMember")).toEqual([["ivy", true]]);
});

it("offers the message button only to a host that opens the chat, and places host content in its slots", async () => {
  const model = { groupId: "g", name: "Team", members: [{ id: "a", name: "A" }], memberCount: 1,
    ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false, joinPolicy: null };
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model }, {
      "after-info": () => h("p", { class: "read-bar" }, "12 read"),
      footer: () => h("button", { type: "button", class: "report" }, "Report group"),
    });
  } }), { attachTo: document.body });
  await flushPromises();
  expect(footLabels(host)).toEqual(["退出群聊"]);
  // The read bar sits between the group information and the viewer's own settings.
  const lists = pageSettings(host);
  expect(lists).toHaveLength(2);
  // The rows are flat (R7): untitled groups, the first one the group's information.
  const first = lists[0]!.props("sections") as Array<{ title?: string; items: Array<{ key: string }> }>;
  expect(first.map((section) => section.title)).toEqual([undefined]);
  expect(first[0]!.items.map((item) => item.key)).toContain("announcement");
  expect(host.find(".flare-settings .flare-section-title").exists()).toBe(false);
  // 比的是**顺序**，不是完整 class 串：FlareSettingsList 现在还带一个形态类
  // （flare-settings--card / --flush），把整串拿来相等比，加个变体就会红。
  const order = [...host.element.querySelectorAll(".flare-settings, .read-bar, .flare-group-detail__foot, .report")]
    .map((node) => node.classList.contains("flare-group-detail__foot") ? "flare-group-detail__foot" : node.className.split(/\s+/)[0]);
  expect(order).toEqual(["flare-settings", "read-bar", "flare-settings", "flare-group-detail__foot", "report"]);
});

it("reads an unknown join policy as not set and only saves a picked one", async () => {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [], memberCount: 0, ownerId: "me", adminIds: [], mutedIds: [],
        capabilities: OWNER, memberActions: {}, discoverable: false, joinPolicy: null },
    });
  } }), { attachTo: document.body });
  await flushPromises();
  const list = pageSettings(host).at(-1)!;
  const manage = (list.props("sections") as Array<{ items: Array<{ key: string; detail?: string }> }>)
    .flatMap((section) => section.items).find((item) => item.key === "joinPolicy");
  expect(manage?.detail).toBe("未设置");
  list.vm.$emit("select", { key: "joinPolicy" });
  await flushPromises();
  const save = host.findAllComponents(FlareButton).find((button) => button.text() === "保存");
  expect(save?.props("disabled")).toBe(true);
  const radio = host.findComponent(FlareRadioGroup);
  expect(radio.props("modelValue")).toBe("");
  radio.vm.$emit("update:modelValue", "approval");
  await flushPromises();
  const detail = host.findComponent(FlareGroupDetail);
  save?.vm.$emit("click");
  await flushPromises();
  expect(detail.emitted("setJoinPolicy")).toEqual([["approval"]]);
});
it("emits the requested public-search state from the discoverability switch", async () => {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [], memberCount: 1, ownerId: "me", adminIds: [], mutedIds: [],
        capabilities: OWNER, memberActions: {}, discoverable: false },
    });
  } }), { attachTo: document.body });
  const list = pageSettings(host).at(-1)!;
  const discoverable = (list.props("sections") as Array<{ items: Array<{ key: string; value?: boolean }> }>)
    .flatMap((section) => section.items).find((item) => item.key === "discoverable");
  expect(discoverable).toMatchObject({ value: false });
  list.vm.$emit("toggle", { key: "discoverable" }, true);
  expect(host.findComponent(FlareGroupDetail).emitted("toggleDiscoverable")).toEqual([[true]]);
});
it("previews the first members and opens everyone, searchable, from the grid header", async () => {
  const members = Array.from({ length: 30 }, (_, index) => ({ id: `u${index}`, name: index === 25 ? "林夏" : `成员${index}` }));
  const bigGroup = { groupId: "g", name: "Big team", members, memberCount: 30, ownerId: "u0", adminIds: [], mutedIds: [], capabilities: OWNER, memberActions: {}, discoverable: false };
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model: bigGroup });
  } }), { attachTo: document.body });
  // Nineteen people and the add key are the preview; the line draws the ones that fit.
  expect(host.findComponent(FlareGroupMemberGrid).findAll(".flare-member-grid__cell:not(.flare-member-grid__add)")).toHaveLength(19);
  // 完整名单从成员栅格的头部进去:「群成员 / N 名成员」那一行已经去掉了
  // (人数在同一屏上不写两遍),头部自己带上了陈述入口的 chevron。
  expect(host.findAll(".flare-settings__row").some((row) => row.text().includes("群成员"))).toBe(false);
  // The heading shows the way in (the user's 12-16 report overrides R16): the group's name, the whole group's count
  // and a chevron, no 群成员 title; a tap anywhere on it, the chevron included, opens the roster.
  const head = host.get(".flare-member-grid__head");
  expect(head.get(".flare-member-grid__title").text()).toBe("Big team");
  expect(head.get(".flare-member-grid__count").text()).toBe("30 名成员");
  expect(head.find(".flare-member-grid__chev").exists()).toBe(true);
  expect(head.classes()).toContain("is-interactive");
  expect(head.attributes("aria-label")).toBe("Big team，群成员（30）");
  await head.get(".flare-member-grid__chev").trigger("click");
  await flushPromises();
  expect(document.body.textContent).toContain("群成员（30）");
  const search = document.body.querySelector<HTMLInputElement>(".flare-group-detail__sheet input[type=search]");
  expect(search).not.toBeNull();
  search!.value = "林";
  search!.dispatchEvent(new Event("input"));
  await flushPromises();
  const names = [...document.body.querySelectorAll(".flare-group-detail__members .flare-contact-item__name")].map((node) => node.textContent);
  expect(names).toEqual(["林夏"]);
});
it("emits host-backed member searches without filtering the loaded rows locally", async () => {
  const searchMembers = vi.fn();
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [{ id: "a", name: "Alice" }], memberCount: 20,
        ownerId: "a", adminIds: [], mutedIds: [], capabilities: OWNER, memberActions: {}, discoverable: false },
      onSearchMembers: searchMembers,
    });
  } }), { attachTo: document.body });
  await host.get(".flare-member-grid__head").trigger("click");
  await flushPromises();
  const search = document.body.querySelector<HTMLInputElement>(".flare-group-detail__sheet input[type=search]");
  search!.value = "林";
  search!.dispatchEvent(new Event("input"));
  await flushPromises();
  expect(searchMembers).toHaveBeenCalledWith("林");
  const names = [...document.body.querySelectorAll(".flare-group-detail__members .flare-contact-item__name")].map((node) => node.textContent);
  expect(names).toEqual(["Alice"]);
});
it("counts the whole group in the member line heading and keeps long names inside their keys", async () => {
  const members = Array.from({ length: 30 }, (_, index) => ({ id: `u${index}`, name: index === 1 ? "产品体验与用户研究中心华东区负责人" : `成员${index}` }));
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model: { groupId: "g", name: "Big team", members, memberCount: 30, ownerId: "u0", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false } });
  } }), { attachTo: document.body });
  const grid = host.findComponent(FlareGroupMemberGrid);
  // The preview draws 20 keys; the heading counts all 30.
  expect(grid.get(".flare-member-grid__count").text()).toBe("30 名成员");
  expect(grid.props("total")).toBe(30);
  // One line of keys with an owner badge.
  expect(grid.findAll(".flare-member-grid__line")).toHaveLength(1);
  expect(grid.get(".flare-member-grid__badge").text()).toBe("主");
  expect(grid.findAll(".flare-member-grid__cell")[1].attributes("title")).toBe("产品体验与用户研究中心华东区负责人");
});
it("shows a loading state until the model arrives, and the unavailable state only without one", async () => {
  host = mount(defineComponent({ props: { loading: Boolean }, setup(props) {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model: null, loading: props.loading });
  } }), { props: { loading: true }, attachTo: document.body });
  expect(host.text()).toContain("加载中");
  await host.setProps({ loading: false });
  expect(host.text()).not.toContain("加载中");
  expect(host.find(".flare-group-detail__empty").exists()).toBe(true);
});
it("draws a host action as a row with its icon, then leaving as a centred red key after a band", async () => {
  const model = { groupId: "g", name: "Team", members: [], memberCount: 1,
    ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false };
  const chosen: string[] = [];
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model, extraActions: [{ id: "report", label: "举报群聊", icon: "report" }], onExtraAction: (id: string) => chosen.push(id) });
  } }), { attachTo: document.body });
  await flushPromises();
  expect(footLabels(host)).toEqual(["举报群聊", "退出群聊"]);
  const [report, leave] = host.findAll(".flare-group-detail__foot .flare-settings__row");
  expect(report!.classes()).toContain("has-icon");
  expect(leave!.classes()).toEqual(expect.arrayContaining(["is-centered", "is-danger"]));
  expect(leave!.element.closest(".flare-settings__section")!.classList).toContain("is-separated");
  await report!.trigger("click");
  expect(chosen).toEqual(["report"]);
});
it.each([
  { announcement: "", expected: "未设置" },
  { announcement: "周五评审", expected: "周五评审" },
])("opens a read-only announcement for members, showing $expected", async ({ announcement, expected }) => {
  const model = { groupId: "g", name: "Team", announcement, members: [], memberCount: 3,
    ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false };
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model });
  } }), { attachTo: document.body });
  const row = host.findAll("button.flare-settings__row").find((item) => item.text().includes("群公告"))!;
  expect(row.get(".flare-settings__detail").text()).toBe(expected);
  await row.trigger("click");
  await flushPromises();
  const viewer = document.querySelector('[role="dialog"][aria-label="群公告"]');
  expect(viewer?.querySelector(".flare-group-detail__announcement")?.textContent).toBe(expected);
  expect(viewer?.textContent).not.toContain("编辑群公告");
  expect(host.getComponent(FlareFormSheet).props("open")).toBe(false);
});
it("gives the rows the viewer can change a chevron and leaves the rest as values", async () => {
  const model = { groupId: "g", name: "Team", announcement: "", members: [], memberCount: 3,
    ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false, myNickname: "" };
  const chevrons = () => Object.fromEntries(host.findAll(".flare-settings__row")
    .map((row) => [row.get(".flare-settings__label").text(), row.find(".flare-settings__chev").exists()]));
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model });
  } }), { attachTo: document.body });
  // 群成员不在设置列表里:成员栅格的头部(群名)就是名单入口。群公告总能打开公告页,所以总带箭头(D12)。
  expect(chevrons()).toMatchObject({ 群公告: true, 我的群昵称: false });
  expect(Object.keys(chevrons())).not.toContain("群名称");
  expect(Object.keys(chevrons())).not.toContain("群成员");
  // 不能管理的人没有改名入口。群名是成员栅格头部的标签,头部打开名单。
  expect(host.get(".flare-member-grid__title").text()).toBe("Team");
  expect(Object.keys(chevrons())).not.toContain("修改群名称");
  pageSettings(host).at(-1)!.vm.$emit("select", { key: "myNickname" });
  await flushPromises();
  expect(host.findComponent(FlareFormSheet).props("open")).toBe(false);
  host.unmount();

  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model: { ...model, capabilities: OWNER }, onUpdateMyNickname: () => {} });
  } }), { attachTo: document.body });
  expect(chevrons()).toMatchObject({ 群公告: true, 我的群昵称: true, 进群方式: true });
  // 能管理的人有自己的一行「修改群名称」。
  expect(chevrons()).toMatchObject({ 修改群名称: true });
  await host.findAll("button.flare-settings__row").find((item) => item.text().includes("群公告"))!.trigger("click");
  expect(host.getComponent(FlareFormSheet).props()).toMatchObject({ open: true, title: "编辑群公告" });
  host.unmount();

  // 手机页同样平铺(R7):没有头像和大号群名,群名是成员栅格头部的标签,改名走「修改群名称」一行。
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    useFlareAdaptiveProvider("h5");
    return () => h(FlareGroupDetail as Component, { model: { ...model, capabilities: OWNER }, onUpdateMyNickname: () => {} });
  } }), { attachTo: document.body });
  expect(host.find(".im-avatar--group").exists()).toBe(false);
  // 手机页的头部同样带人数和箭头,点开名单。
  expect(host.get(".flare-member-grid__title").text()).toBe("Team");
  expect(host.find(".flare-member-grid__head .flare-member-grid__chev").exists()).toBe(true);
  expect(chevrons()).toMatchObject({ 修改群名称: true });
  host.unmount();

  // A host that persists through submitEdit instead of the event can edit its nickname too.
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model, submitEdit: async () => {} });
  } }), { attachTo: document.body });
  expect(chevrons()).toMatchObject({ 我的群昵称: true });
});
it("claims no state for my notification and pin settings when they could not be read", async () => {
  const onToggleMyMuted = vi.fn();
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      onToggleMyMuted,
      model: { groupId: "g", name: "Team", members: [], memberCount: 3, ownerId: "o", adminIds: [], mutedIds: [],
        capabilities: {}, memberActions: {}, discoverable: false, notifyMode: null, myPinned: null },
    });
  } }), { attachTo: document.body });
  await flushPromises();
  const sections = pageSettings(host).at(-1)!.props("sections") as Array<{ items: Array<{ key: string; kind?: string; detail?: string }> }>;
  const items = sections.flatMap((section) => section.items);
  expect(items.find((item) => item.key === "notif")).toMatchObject({ kind: "value", detail: "暂时无法读取" });
  expect(items.find((item) => item.key === "pin")).toMatchObject({ kind: "value", detail: "暂时无法读取" });
  expect(host.findAll('[role="switch"]')).toHaveLength(0);
});
it("opens the rename editor, never the member roster, from the rename row", async () => {
  // 窄屏上的旧现场:点改名弹出来的是「群成员」名单。改名现在是自己的一行,和名单入口(头部)分开。
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h("div", [h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", memberCount: 30, ownerId: "me", adminIds: [], mutedIds: [],
        capabilities: OWNER, memberActions: {}, discoverable: false,
        members: Array.from({ length: 30 }, (_, index) => ({ id: `u${index}`, name: `成员${index}` })) },
    })]);
  } }), { attachTo: document.body });
  await flushPromises();
  const rename = host.findAll(".flare-settings__row").find((row) => row.text().includes("修改群名称"))!;
  expect(rename.element.closest(".flare-member-grid")).toBeNull();
  await rename.trigger("click");
  await flushPromises();
  const form = host.findComponent(FlareFormSheet);
  expect(form.props("open")).toBe(true);
  expect(form.props("title")).toBe("修改群名称");
  expect(host.findComponent(FlareInput).props("modelValue")).toBe("Team");
  expect(document.body.textContent).not.toContain("群成员（30）");
  expect(document.body.querySelector(".flare-group-detail__members")).toBeNull();
});
it("offers each member only the actions the host allows for that member", async () => {
  const emitted: unknown[][] = [];
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlareGroupDetail as Component, {
      // An admin who may only mute: the host answered mute for the plain member and nothing for the peer admin.
      model: { groupId: "g", name: "Team", memberCount: 3, ownerId: "own", adminIds: ["me", "peer"], mutedIds: [],
        capabilities: {}, memberActions: { kim: { canMute: true }, peer: {} }, discoverable: false,
        members: [{ id: "own", name: "Owner" }, { id: "peer", name: "Peer" }, { id: "kim", name: "Kim" }] },
      onMuteMember: (...args: unknown[]) => emitted.push(args),
    });
  } }), { attachTo: document.body });
  const grid = host.findComponent(FlareGroupMemberGrid);
  const sheetLabels = () => [...document.body.querySelectorAll(".flare-group-detail__member-actions button")].map((b) => b.textContent?.trim());
  grid.vm.$emit("select", "kim");
  await flushPromises();
  expect(sheetLabels()).toEqual(["Mute"]);
  const mute = host.findAllComponents(FlareButton).find((b) => b.text() === "Mute");
  await mute!.trigger("click");
  expect(emitted).toEqual([["kim", true]]);
  // The peer admin and the owner have no answer that allows anything: no sheet opens.
  for (const id of ["peer", "own"]) {
    grid.vm.$emit("select", id);
    await flushPromises();
    expect(sheetLabels(), id).toEqual([]);
  }
});

it("shows each management row only for the capability that names it", async () => {
  const rowsFor = (capabilities: Record<string, boolean>) => {
    host?.unmount();
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      return () => h(FlareGroupDetail as Component, {
        model: { groupId: "g", name: "Team", memberCount: 1, ownerId: "own", adminIds: [], mutedIds: [], capabilities, memberActions: {},
          discoverable: false, members: [{ id: "own", name: "Owner" }] },
      });
    } }), { attachTo: document.body });
    const sections = pageSettings(host).flatMap(list => list.props("sections")) as { title: string; items: { key: string }[] }[];
    return {
      rows: sections.slice(2).flatMap((section) => section.items.map((item) => item.key)),
      add: host.findComponent(FlareGroupMemberGrid).props("showAdd"),
      leave: footLabels(host).at(-1),
    };
  };
  // An admin with the join permission alone sees the join requests and nothing else to manage.
  expect(rowsFor({ canManageJoinRequests: true })).toEqual({ rows: ["joinRequests"], add: false, leave: "Leave group" });
  // A member of a group that lets members share its card may invite: the invite link and the add tile.
  expect(rowsFor({ canInvite: true })).toEqual({ rows: ["inviteLink"], add: true, leave: "Leave group" });
  // The info permission edits the switches but not the join policy or discoverability.
  expect(rowsFor({ canManageInfo: true }).rows).toEqual(["muteAll", "atAll", "pinPerm", "shareCard"]);
  expect(rowsFor({ canManageJoinSettings: true }).rows).toEqual(["discoverable", "joinPolicy"]);
  // Only the capability to dissolve turns leaving into dissolving.
  expect(rowsFor({ canDissolve: true }).leave).toBe("Dissolve group");
  expect(rowsFor({}).rows).toEqual([]);
});

it("retries a failed member search with its query intact and clears an unmatched search directly", async () => {
  const searchError = ref<string>();
  const roster = ref([{ id: "ivy", name: "Ivy" }]);
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail, { model: { groupId: "g", name: "Team", members: roster.value, memberCount: 1, ownerId: "ivy", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false, notifyMode: null, myPinned: null, joinPolicy: null, muteAll: false, onlyAdminCanAtAll: false, onlyAdminCanPin: false, shareCardPermission: false }, memberSearchError: searchError.value, onSearchMembers: () => {} });
  } }), { attachTo: document.body });
  host.getComponent(FlareGroupMemberGrid).vm.$emit("viewAll"); await flushPromises();
  host.getComponent(FlareSearchBar).vm.$emit("update:modelValue", "Ivy"); await flushPromises();
  const detail = host.getComponent(FlareGroupDetail);
  searchError.value = "Offline"; await flushPromises();
  const error = host.getComponent(FlareEmptyState);
  expect(error.props("actionText")).toBe("重试");
  error.vm.$emit("action"); await flushPromises();
  expect(detail.emitted("searchMembers")?.at(-1)).toEqual(["Ivy"]);
  expect(host.getComponent(FlareSearchBar).props("modelValue")).toBe("Ivy");
  searchError.value = undefined; roster.value = []; await flushPromises();
  host.getComponent(FlareEmptyState).vm.$emit("action"); await flushPromises();
  expect(detail.emitted("searchMembers")?.at(-1)).toEqual([""]);
});
it("draws 查找聊天记录 under the announcement only for a host that opens the history search (I6)", async () => {
  const model = { groupId: "g", name: "Team", members: [], memberCount: 1, ownerId: "a", adminIds: [], mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false };
  const labels = () => (pageSettings(host)[0]!.props("sections") as Array<{ items: Array<{ label: string }> }>)[0]!.items.map((item) => item.label);
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model });
  } }), { attachTo: document.body });
  expect(labels()).toEqual(["群公告"]);
  host.unmount();
  const onSearchHistory = vi.fn();
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, { model, onSearchHistory });
  } }), { attachTo: document.body });
  expect(labels()).toEqual(["群公告", "查找聊天记录"]);
  pageSettings(host)[0]!.vm.$emit("select", { key: "searchHistory" });
  expect(onSearchHistory).toHaveBeenCalledTimes(1);
});

it("P194 offers three notification modes, P097 shows retry instead of an empty request list", async () => {
  const choose = vi.fn();
  const load = vi.fn();
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareGroupDetail as Component, {
      model: { groupId: "g", name: "Team", members: [], memberCount: 0, ownerId: "me", adminIds: [], mutedIds: [],
        capabilities: OWNER, memberActions: {}, discoverable: false, joinPolicy: null, notifyMode: "all" },
      joinRequestsError: "Read failed", onSetNotifyMode: choose, onLoadJoinRequests: load,
    });
  } }), { attachTo: document.body });
  await flushPromises();
  const list = pageSettings(host).at(-1)!;
  list.vm.$emit("select", { key: "notif" }); await flushPromises();
  const options = document.querySelectorAll<HTMLButtonElement>('button[role="radio"]');
  expect(options).toHaveLength(3);
  options[1].click(); await flushPromises();
  expect(choose).toHaveBeenCalledWith("mentions");
  list.vm.$emit("select", { key: "joinRequests" }); await flushPromises();
  expect(document.body.textContent).toContain("Read failed");
  const retry = Array.from(document.querySelectorAll("button")).find(button => button.textContent?.includes("重试"));
  retry?.click();
  expect(load).toHaveBeenCalledTimes(2);
});
