// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { defineComponent, h, type Component } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import FlareMessageBatchToolbar from "./FlareMessageBatchToolbar.vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";

const wrappers: ReturnType<typeof mount>[] = [];

function setup(props: Record<string, unknown> = {}) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareMessageBatchToolbar as Component, props);
    },
  }), { attachTo: document.body });
  wrappers.push(host);
  return host.findComponent(FlareMessageBatchToolbar);
}

const everything = { forwardEach: true, forwardMerged: true, pin: true, pinSelf: true, delete: true };

afterEach(() => wrappers.splice(0).forEach(wrapper => wrapper.unmount()));

describe("FlareMessageBatchToolbar", () => {
  const capabilities = { forwardEach: true, forwardMerged: true, delete: true };
  const selection = {
    selectedIds: ["a"], total: 3, capabilities,
    reviewSummary: (id: string) => `消息 ${id}`, onRemove: () => undefined,
  };

  it("replaces the chat header, keeps three separate actions, and explains disabled merge", async () => {
    const headerTarget = document.createElement("div");
    document.body.append(headerTarget);
    try {
      const bar = setup({ ...selection, headerTarget });
      await flushPromises();
      expect([...headerTarget.querySelectorAll("button")].map((b) => b.textContent?.trim()))
        .toEqual(["取消", "已选 1 条", "全选"]);
      const actions = bar.findAll(".flare-batch-toolbar__actions button");
      expect(actions.map((b) => b.text())).toEqual(["逐条转发", "合并转发", "删除"]);
      expect(actions[1].attributes("disabled")).toBeDefined();
      expect(actions[1].attributes("aria-description")).toContain("至少选择 2 条可转发消息");
      expect(actions.every((b) => b.find(".flare-icon").exists())).toBe(true);
      expect(bar.text()).not.toContain("清除选择");
    } finally { headerTarget.remove(); }
  });

  it("returns keyboard focus from a teleported Cancel button to the opener", async () => {
    const opener = document.createElement("button");
    const headerTarget = document.createElement("div");
    document.body.append(opener, headerTarget);
    try {
      opener.focus();
      const bar = setup({ ...selection, headerTarget, onExit: () => undefined });
      await flushPromises();
      const cancel = headerTarget.querySelector("button")!;
      cancel.focus();
      expect(document.activeElement).toBe(cancel);
      cancel.click();
      await flushPromises();
      expect(bar.emitted("exit")).toHaveLength(1);
      wrappers.pop()!.unmount();
      expect(document.activeElement).toBe(opener);
    } finally {
      headerTarget.remove();
      opener.remove();
    }
  });

  it("reviews the picked messages in order, reports one removal, and clears without exiting", async () => {
    const bar = setup({ ...selection, selectedIds: ["c", "a"], unforwardableIds: ["a"] });
    await bar.get('[aria-haspopup="dialog"]').trigger("click");
    await flushPromises();
    const dialog = document.querySelector('[role="dialog"]')!;
    const rows = [...dialog.querySelectorAll<HTMLButtonElement>(".flare-batch-review__row")];
    expect(rows.map((b) => b.textContent?.trim())).toEqual(["消息 c", expect.stringContaining("消息 a")]);
    expect(rows[1].textContent).toContain("不可转发");
    rows[0].click();
    expect(bar.emitted("remove")).toEqual([["c"]]);
    dialog.querySelector<HTMLButtonElement>('[aria-label="清空选择"]')!.click();
    await flushPromises();
    expect(bar.emitted("clearSelection")).toHaveLength(1);
    expect(bar.emitted("exit")).toBeUndefined();
  });

  it("Cmd/Ctrl+A selects eligible rows without taking over an editor", () => {
    const bar = setup({ ...selection, onExit: () => undefined, onSelectAll: () => undefined });
    const shortcut = (target: EventTarget, ctrlKey: boolean) => target.dispatchEvent(new KeyboardEvent(
      "keydown", { key: "a", ctrlKey, metaKey: !ctrlKey, bubbles: true, cancelable: true },
    ));
    shortcut(window, true);
    shortcut(window, false);
    const editor = document.createElement("textarea");
    document.body.append(editor);
    try { expect(shortcut(editor, true)).toBe(true); } finally { editor.remove(); }
    expect(bar.emitted("selectAll")).toHaveLength(2);
  });

  it("the empty count is static and only a full selection offers clear in the header", async () => {
    const empty = setup({ ...selection, selectedIds: [] });
    expect(empty.get(".flare-batch-header").text()).toContain("选择消息");
    expect(empty.find("[aria-haspopup]").exists()).toBe(false);
    const full = setup({ ...selection, total: 1 });
    expect(full.get(".flare-batch-header").text()).toContain("清空");
    await full.get('[aria-label="清空选择"]').trigger("click");
    expect(full.emitted("clearSelection")).toHaveLength(1);
    expect(full.emitted("exit")).toBeUndefined();
  });

  it("owns the floating presentation and draws the actions the host declares, in the contract's order", () => {
    const wrapper = setup({ selectedIds: ["a", "b"], total: 4, floating: true, capabilities: everything });

    expect(wrapper.classes()).toContain("flare-batch-toolbar--floating");
    expect(wrapper.findAll(".flare-batch-toolbar__actions .flare-batch-btn").map((b) => b.attributes("aria-label")))
      .toEqual(["逐条转发", "合并转发", "置顶", "仅自己置顶", "删除"]);

    const fewer = setup({ selectedIds: ["a"], total: 4, capabilities: { forwardEach: true, delete: true } });
    expect(fewer.text()).not.toContain("置顶");
    expect(fewer.text()).not.toContain("合并转发");
  });

  it("reports one action with the ids it was given", async () => {
    const wrapper = setup({ selectedIds: ["a", "b"], total: 4, capabilities: everything });

    await wrapper.get('[aria-label="置顶"]').trigger("click");
    await wrapper.get('[aria-label="合并转发"]').trigger("click");
    expect(wrapper.emitted("action")).toEqual([
      [{ action: "pin", ids: ["a", "b"] }],
      [{ action: "forwardMerged", ids: ["a", "b"] }],
    ]);
    expect(wrapper.emitted("pin")).toBeUndefined();
  });

  it("leaves the unforwardable ids out of the forward keys and says how many there are", async () => {
    const wrapper = setup({ selectedIds: ["c", "a", "b"], unforwardableIds: ["a", "z"], total: 4, capabilities: everything });
    expect(wrapper.get(".flare-batch-toolbar__hint").text()).toBe("1 条不支持转发");
    await wrapper.get('[aria-label="逐条转发"]').trigger("click");
    await wrapper.get('[aria-label="合并转发"]').trigger("click");
    await wrapper.get('[aria-label="删除"]').trigger("click");
    expect(wrapper.emitted("action")).toEqual([
      [{ action: "forwardEach", ids: ["c", "b"] }],
      [{ action: "forwardMerged", ids: ["c", "b"] }],
      [{ action: "delete", ids: ["c", "a", "b"] }],
    ]);

    const one = setup({ selectedIds: ["a", "b"], unforwardableIds: ["a"], total: 4, capabilities: everything });
    expect(one.get('[aria-label="合并转发"]').attributes("disabled")).toBeDefined();
    expect(one.get('[aria-label="逐条转发"]').attributes("disabled")).toBeUndefined();

    const none = setup({ selectedIds: ["a", "b"], total: 4, capabilities: everything });
    expect(none.find(".flare-batch-toolbar__hint").exists()).toBe(false);
  });

  it("keeps selecting and clearing the selection separate from the actions", async () => {
    const wrapper = setup({ selectedIds: ["a"], total: 4, capabilities: everything });
    await wrapper.get('[aria-label="全选"]').trigger("click");
    const full = setup({ selectedIds: ["a"], total: 1, capabilities: everything });
    await full.get('[aria-label="清空选择"]').trigger("click");
    await wrapper.get('[aria-label="退出多选"]').trigger("click");
    expect(wrapper.emitted("selectAll")).toHaveLength(1);
    expect(full.emitted("clearSelection")).toHaveLength(1);
    expect(wrapper.emitted("exit")).toHaveLength(1);
    expect(wrapper.emitted("action")).toBeUndefined();
  });

  // 工具条挂着 = 多选这层活着:它自己收 Escape。但只在宿主真的听 @exit 时 —— 没人听的工具条
  // 既不吞键也不认领返回,不会变成键盘陷阱。
  it("owns Escape while a host listens for exit, and stays silent otherwise", () => {
    const escape = () => {
      const event = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true });
      window.dispatchEvent(event);
      return event;
    };
    const listened = setup({ selectedIds: ["a"], total: 4, capabilities: everything, onExit: () => undefined });
    expect(escape().defaultPrevented).toBe(true);
    expect(listened.emitted("exit")).toHaveLength(1);
    listened.vm.$.appContext.app.unmount();
    wrappers.splice(0).forEach((wrapper) => wrapper.unmount());

    const silent = setup({ selectedIds: ["a"], total: 4, capabilities: everything });
    expect(escape().defaultPrevented).toBe(false);
    expect(silent.emitted("exit")).toBeUndefined();

    const busy = setup({ selectedIds: ["a"], total: 4, capabilities: everything, busy: true, onExit: () => undefined });
    expect(escape().defaultPrevented).toBe(true);
    expect(busy.emitted("exit")).toBeUndefined();
  });

  it("keeps Cancel in the header even when floating", () => {
    const wrapper = setup({ ...selection, floating: true });
    const exit = wrapper.get(".flare-batch-header button:first-child");
    expect(exit.attributes("aria-label")).toBe("退出多选");
    expect(exit.attributes("aria-keyshortcuts")).toBe("Escape");
    expect(wrapper.get(".flare-batch-toolbar__count [aria-live]").attributes("aria-live")).toBe("polite");
    expect(wrapper.findAll('[aria-label="退出多选"]')).toHaveLength(1);
  });

  it("disables what the selection or a running batch does not allow, and still draws it", () => {
    const one = setup({ selectedIds: ["a"], total: 4, capabilities: everything });
    expect(one.get('[aria-label="合并转发"]').attributes("disabled")).toBeDefined();
    expect(one.get('[aria-label="逐条转发"]').attributes("disabled")).toBeUndefined();

    const busy = setup({ selectedIds: ["a", "b"], total: 4, busy: true, capabilities: everything });
    for (const label of ["逐条转发", "合并转发", "置顶", "仅自己置顶", "删除", "全选", "退出多选"]) {
      expect(busy.get(`[aria-label="${label}"]`).attributes("disabled"), label).toBeDefined();
    }

    const empty = setup({ selectedIds: [], total: 0, capabilities: everything });
    expect(empty.get('[aria-label="全选"]').attributes("disabled")).toBeDefined();
    expect(empty.get('[aria-label="删除"]').attributes("disabled")).toBeDefined();
  });
});
