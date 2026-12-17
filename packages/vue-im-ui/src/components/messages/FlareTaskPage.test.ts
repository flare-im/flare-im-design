// @vitest-environment happy-dom
import { expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive } from "vue";
import { flareAppMessagesZhCN, registerFlareMessages, useFlareI18nProvider } from "../../shared/i18n";
import FlareTaskPage from "./FlareTaskPage.vue";

it("keeps status and detail navigation usable while the viewer's completion action waits for a connection", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const command = vi.fn(), filter = vi.fn(), create = vi.fn();
  const state = reactive({ offline: true });
  const row = { taskId: "t", title: "Review", status: "overdue", viewerAction: "complete", canManage: true, version: 2, attachments: [{ fileId:"a", name:"Meet.txt", contentType:"text/plain", sizeBytes:1 }],
    historyCount: 1, history: [{version:2, actorId:"Lin", atMs:1, changes:[{field:"title", before:"Old", after:"Review", added:[], removed:[]}], recipients:[{ userId:"Tim", kind:"keep" }]}],
    description: "Checklist", creatorId: "Lin", assigneeIds: ["Tim", "Lin"], doneCount: 1, assigneeCount: 2,
    done: [{ userId: "Lin" }], pending: [{ userId: "Tim" }] };
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareTaskPage, { ...state, viewerId: "Tim", status: "all", title: "Design",
      list: { items: [row], updates: [], total: 1, outstanding: 1, overdue: 1, available: true },
      onCommand: command, onFilter: filter, onCreate: create, canCreate: true });
  } }));
  expect(wrapper.get("[data-task-create]").attributes("disabled")).toBeDefined();
  expect(wrapper.get("[role=checkbox]").classes()).toContain("is-round");
  state.offline = false;
  await nextTick();
  await wrapper.get("[data-task-create]").trigger("click");
  expect(create).toHaveBeenCalledOnce();
  state.offline = true;
  await nextTick();
  const tabs = wrapper.findAll("[role=tab]");
  expect(tabs.map(tab => tab.text())).toEqual(["全部", "进行中", "已逾期", "已完成", "已取消"]);
  await tabs[2].trigger("click");
  expect(filter).toHaveBeenCalledWith("overdue");
  await wrapper.get("[data-task-open]").trigger("click");
  for (const word of ["Checklist", "Lin创建", "Tim（我）", "待完成", "1 / 2 已完成"]) expect(wrapper.text()).toContain(word);
  expect(wrapper.get("[data-task-edit]").attributes("disabled")).toBeDefined();
  expect(wrapper.text()).toContain("Meet.txt");
  await wrapper.get("[data-task-history]").trigger("click");
  expect(wrapper.text()).toContain("Old");
  expect(wrapper.text()).toContain("通知范围");
  await wrapper.get(".flare-screen__back").trigger("click");
  expect(wrapper.get("[data-task-command]").attributes("disabled")).toBeDefined();
  state.offline = false;
  await nextTick();
  await wrapper.get("[data-task-command]").trigger("click");
  expect(command).toHaveBeenCalledWith("t", "complete");
  wrapper.unmount();
});

it("shows assignment and deadline updates alongside an edit of the same task version", () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const updates = [
    { taskId: "one", version: 1, actorId: "Lin", kind: "add", atMs: 1 },
    { taskId: "one", version: 2, actorId: "Lin", kind: "keep", atMs: 2 },
    { taskId: "one", version: 2, actorId: "", kind: "dueSoon", atMs: 3 },
  ];
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareTaskPage, {
      viewerId: "Tim", status: "all", title: "Design",
      list: { items: [], updates, total: 0, outstanding: 0, overdue: 0, available: true },
    });
  } }));
  expect(wrapper.get("h3").text()).toBe("近期更新");
  for (const text of ["你有一项新任务", "更新了你负责的任务", "你负责的任务将在 1 小时内到期"]) {
    expect(wrapper.text()).toContain(text);
  }
  wrapper.unmount();
});
