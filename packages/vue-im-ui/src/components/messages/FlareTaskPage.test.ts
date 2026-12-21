// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, ref } from "vue";
import { flareAppMessagesZhCN, registerFlareMessages, useFlareI18nProvider } from "../../shared/i18n";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";
import FlareDrawer from "../general/FlareDrawer.vue";
import FlareTaskPage from "./FlareTaskPage.vue";
import {
  FLARE_TASK_DRAWER_WIDTHS,
  flareTaskDrawerWidth,
  type FlareTaskLayoutState,
  type FlareTaskRow,
} from "./task-page";

function setWindowSize(width: number, height: number) {
  Object.defineProperty(window, "innerWidth", { configurable: true, value: width });
  Object.defineProperty(window, "innerHeight", { configurable: true, value: height });
  window.dispatchEvent(new Event("resize"));
}

afterEach(() => {
  setWindowSize(1024, 768);
  document.body.innerHTML = "";
  document.body.style.overflow = "";
});

function makeRow(overrides: Partial<FlareTaskRow> = {}): FlareTaskRow {
  return {
    taskId: "t1",
    title: "Review",
    status: "overdue",
    viewerAction: "complete",
    canManage: true,
    version: 2,
    deadlineMs: Date.UTC(2026, 8, 20, 10, 0),
    attachments: [{ fileId: "a", name: "Meet.txt", contentType: "text/plain", sizeBytes: 1 }],
    historyCount: 1,
    history: [{
      version: 2,
      actorId: "Lin",
      atMs: 1,
      changes: [{ field: "title", before: "Old", after: "Review", added: [], removed: [] }],
      recipients: [{ userId: "Tim", kind: "keep" }],
    }],
    description: "Checklist",
    creatorId: "Lin",
    assigneeIds: ["Tim", "Lin"],
    doneCount: 1,
    assigneeCount: 2,
    done: [{ userId: "Lin" }],
    pending: [{ userId: "Tim" }],
    ...overrides,
  };
}

it("keeps status and detail navigation usable while the viewer's completion action waits for a connection", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const command = vi.fn(), filter = vi.fn(), create = vi.fn();
  const state = reactive({ offline: true });
  const row = makeRow({ taskId: "t" });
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

it("renders single-column card detail in drawer mode with no filters, list, or recent updates", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  setWindowSize(1440, 900);
  const layouts: FlareTaskLayoutState[] = [];
  const back = vi.fn();
  const row = makeRow({ taskId: "card-1", title: "Card task" });
  const state = reactive({ status: "all" });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareTaskPage, {
      drawer: true,
      taskId: "card-1",
      focused: row,
      viewerId: "Tim",
      status: state.status,
      title: "Design",
      list: {
        items: [row],
        updates: [{ taskId: "card-1", version: 2, actorId: "Lin", kind: "keep", atMs: 2 }],
        total: 1,
        outstanding: 1,
        overdue: 1,
        available: true,
      },
      onBack: back,
      onLayoutChange: value => layouts.push(value),
    });
  } }));
  await nextTick();
  expect(layouts.at(-1)).toBe("detail");
  expect(wrapper.get(".task-page").attributes("data-task-layout")).toBe("detail");
  expect(wrapper.find(".rail").exists()).toBe(false);
  expect(wrapper.findAll("[role=tab]")).toHaveLength(0);
  expect(wrapper.text()).not.toContain("近期更新");
  expect(wrapper.text()).toContain("Card task");
  expect(wrapper.text()).toContain("Meet.txt");
  expect(wrapper.find("[data-task-edit]").exists()).toBe(true);
  expect(wrapper.find("[data-task-command]").exists()).toBe(true);
  // Status prop changes never wipe a card detail entry.
  state.status = "open";
  await nextTick();
  expect(wrapper.text()).toContain("Card task");
  // History returns to the same task detail; next back closes.
  await wrapper.get("[data-task-history]").trigger("click");
  expect(wrapper.text()).toContain("Old");
  await wrapper.get(".flare-screen__back").trigger("click");
  expect(wrapper.text()).toContain("Card task");
  expect(back).not.toHaveBeenCalled();
  await wrapper.get(".flare-screen__back").trigger("click");
  expect(back).toHaveBeenCalledOnce();
  wrapper.unmount();
});

it("drives drawer list -> split -> switch -> history -> back to narrow list from one layout state", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  setWindowSize(1440, 900);
  const t1 = makeRow({ taskId: "t1", title: "Alpha task", status: "open" });
  const t2 = makeRow({ taskId: "t2", title: "Beta task", status: "open", description: "Beta notes", history: [{
    version: 2, actorId: "Lin", atMs: 2,
    changes: [{ field: "title", before: "Beta old", after: "Beta task", added: [], removed: [] }],
    recipients: [{ userId: "Tim", kind: "keep" }],
  }] });
  const status = ref("open");
  const layout = ref<FlareTaskLayoutState>("list");
  const closed = vi.fn();
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    useFlarePlatformProvider({ capabilities: { bottomSheet: false } });
    return () => h(FlareDrawer, {
      open: true,
      title: "我的群任务",
      width: flareTaskDrawerWidth(layout.value),
      contentPadding: "none",
      onClose: closed,
    }, {
      default: () => h(FlareTaskPage, {
        drawer: true,
        viewerId: "Tim",
        status: status.value,
        title: "Design",
        list: {
          items: [t1, t2],
          updates: [{ taskId: "t1", version: 2, actorId: "Lin", kind: "add", atMs: 1 }],
          total: 2,
          outstanding: 2,
          overdue: 0,
          available: true,
        },
        onFilter: next => { status.value = next; },
        onLayoutChange: next => { layout.value = next; },
        onBack: closed,
      }),
    });
  } }), { attachTo: document.body });
  await nextTick();
  const dialog = document.body.querySelector('[role="dialog"]') as HTMLElement;
  // Single header owned by FlareScreen; no duplicate drawer header.
  expect(dialog.querySelector(".flare-drawer__header")).toBeNull();
  expect(layout.value).toBe("list");
  expect(dialog.style.getPropertyValue("--flare-drawer-width")).toBe(FLARE_TASK_DRAWER_WIDTHS.narrow);
  expect(dialog.textContent).not.toContain("近期更新");
  expect(dialog.querySelector(".selected-detail")).toBeNull();
  expect(dialog.querySelector(".placeholder")).toBeNull();
  // Select first task -> same drawer widens to split.
  (dialog.querySelector('[data-task-open="t1"]') as HTMLButtonElement).click();
  await nextTick();
  expect(layout.value).toBe("split");
  expect(dialog.style.getPropertyValue("--flare-drawer-width")).toBe(FLARE_TASK_DRAWER_WIDTHS.split);
  expect(dialog.querySelector('[data-task-open="t1"]')?.getAttribute("aria-current")).toBe("true");
  expect(dialog.querySelector(".selected-detail")?.textContent).toContain("Alpha task");
  // Switch directly to second task -> stays split and updates detail.
  (dialog.querySelector('[data-task-open="t2"]') as HTMLButtonElement).click();
  await nextTick();
  expect(layout.value).toBe("split");
  expect(dialog.querySelector('[data-task-open="t2"]')?.getAttribute("aria-current")).toBe("true");
  expect(dialog.querySelector(".selected-detail")?.textContent).toContain("Beta notes");
  // Open history on second task, then press Escape step-by-step: history -> detail -> list -> close.
  (dialog.querySelector("[data-task-history]") as HTMLButtonElement).click();
  await nextTick();
  expect(dialog.textContent).toContain("Beta old");
  document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
  await nextTick();
  expect(dialog.querySelector(".selected-detail")?.textContent).toContain("Beta notes");
  expect(layout.value).toBe("split");
  document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
  await nextTick();
  expect(layout.value).toBe("list");
  expect(status.value).toBe("open");
  expect(dialog.style.getPropertyValue("--flare-drawer-width")).toBe(FLARE_TASK_DRAWER_WIDTHS.narrow);
  expect(closed).not.toHaveBeenCalled();
  document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
  await nextTick();
  expect(closed).toHaveBeenCalledOnce();
  wrapper.unmount();
});

it("falls back to step-by-step detail on narrow or short desktop windows and upgrades on resize", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  setWindowSize(700, 760);
  const row = makeRow({ taskId: "t1", title: "Narrow task" });
  const layout = ref<FlareTaskLayoutState>("list");
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareTaskPage, {
      drawer: true,
      viewerId: "Tim",
      status: "open",
      title: "Design",
      list: { items: [row], updates: [], total: 1, outstanding: 1, overdue: 0, available: true },
      onLayoutChange: next => { layout.value = next; },
    });
  } }));
  await nextTick();
  expect(layout.value).toBe("list");
  await wrapper.get('[data-task-open="t1"]').trigger("click");
  expect(layout.value).toBe("detail");
  // Resize to wide + tall -> upgrades to split.
  setWindowSize(1440, 900);
  await nextTick();
  expect(layout.value).toBe("split");
  // Resize to short desktop (wide width, short height) -> degrades back to step-by-step detail.
  setWindowSize(1280, 500);
  await nextTick();
  expect(layout.value).toBe("detail");
  await wrapper.get(".flare-screen__back").trigger("click");
  expect(layout.value).toBe("list");
  wrapper.unmount();
});

it("preserves default page mode rail, updates, placeholder, and full-screen history across viewports", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  setWindowSize(844, 390);
  const row = makeRow({ taskId: "t1", title: "Landscape page task" });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareTaskPage, {
      viewerId: "Tim",
      status: "all",
      title: "Design",
      list: {
        items: [row],
        updates: [{ taskId: "t1", version: 2, actorId: "Lin", kind: "keep", atMs: 2 }],
        total: 1,
        outstanding: 1,
        overdue: 0,
        available: true,
      },
    });
  } }));
  await nextTick();
  expect(wrapper.get(".task-page").attributes("data-task-mode")).toBe("page");
  expect(wrapper.text()).toContain("近期更新");
  expect(wrapper.find(".placeholder").exists()).toBe(true);
  await wrapper.get('[data-task-open="t1"]').trigger("click");
  await wrapper.get("[data-task-history]").trigger("click");
  expect(wrapper.find(".columns").exists()).toBe(false);
  expect(wrapper.text()).toContain("Old");
  await wrapper.get(".flare-screen__back").trigger("click");
  expect(wrapper.find(".columns").exists()).toBe(true);
  expect(wrapper.text()).toContain("Landscape page task");
  wrapper.unmount();
});
