// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, shallowRef } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { flareMePage, type FlareMeServices } from "../../utils/meMenu";
import FlareServiceCenter from "./FlareServiceCenter.vue";
import FlareServiceManagement from "./FlareServiceManagement.vue";

const entries = (["assets", "collaboration", "activity", "identity", "other", "assets"] as const)
  .map((category, index) => ({ id: String(index), category }));
const names = ["钱包", "日程", "投票", "认证", "行程", "账单"];
const menu = { items: entries.map(({ id }, i) => ({
  id, kind: "plugin", title: names[i], upgrade: i === 1 ? { minBuild: 2 } : null,
})) };
function project(pinnedIds: string[], hidden: string[] = []) {
  return flareMePage(menu, undefined, undefined, "zh-CN", {
    visible: entries.filter(row => !hidden.includes(row.id)), hidden: entries.filter(row => hidden.includes(row.id)), pinnedIds,
  }).services!;
}
let host: ReturnType<typeof mount>;
afterEach(() => host.unmount());

function center(initial: FlareMeServices) {
  const services = shallowRef<FlareMeServices | null>(initial);
  const events: string[] = [];
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareServiceCenter, {
      services: services.value, onOpen: item => events.push(item.key), onPermissions: () => events.push("permissions"),
    });
  } }), { attachTo: document.body });
  return { services, events };
}

describe("service center", () => {
  it("X101–102 reopens recent rows in history order using only today's visible labels", async () => {
    const clearing = ref(true);
    host = mount(defineComponent({ setup() {
      useFlareI18nProvider("zh-CN");
      const services = project(["0"], ["3"]);
      return () => h(FlareServiceCenter, { services, recentIds: ["4", "3", "2"], clearingRecent: clearing.value });
    } }));
    const view = host.getComponent(FlareServiceCenter);
    const rows = host.findAll(".flare-settings__row");
    expect(rows.slice(0, 2).map(row => row.text())).toEqual(["行程", "投票"]);
    await rows[0].trigger("click");
    expect(view.emitted("open")?.[0][0]).toMatchObject({ key: "4" });
    const clear = host.findAll("button").find(button => button.text() === "清除")!;
    expect(clear.attributes("disabled")).toBeDefined();
    clearing.value = false;
    await nextTick();
    await clear.trigger("click");
    expect(view.emitted("clearRecent")).toHaveLength(1);
    await host.get("input").setValue("钱包");
    expect(host.text()).not.toContain("最近使用");
  });
  it("appends twenty at a time, loads visible subtitles and searches beyond the batch", async () => {
    const item = (index: number) => ({ key: String(index), label: "服务" + index });
    let reads = 0;
    const services = project([]);
    services.catalog = Array.from({ length: 42 }, (_, i) => item(i));
    services.groups = new Map();
    services.summaries = new Map([["21", async () => { reads++; return "今日已签到"; }]]);
    center(services);
    const more = () => host.findAll("button").find(b => b.text() === "加载更多");
    const count = () => host.findAll(".flare-settings__row").length - 1;
    expect(count()).toBe(20);
    expect(reads).toBe(0);
    await more()!.trigger("click");
    await nextTick();
    expect(count()).toBe(40);
    expect(host.text()).toContain("今日已签到");
    await host.get("input").setValue("服务41");
    expect(count()).toBe(1);
    await host.get("input").setValue("");
    expect(count()).toBe(20);
    await more()!.trigger("click");
    await more()!.trigger("click");
    expect(count()).toBe(42);
    expect(reads).toBe(1);
    expect(more()).toBeUndefined();
  });

  it("shows four pins in SDK order, groups the whole directory, searches across tabs and keeps permissions", async () => {
    const { services, events } = center(project(["3", "1", "4", "0"]));
    const pins = host.findAll(".flare-quick-tiles__item");
    expect(pins.map(row => row.text())).toEqual(["认证", "日程需更新", "行程", "钱包"]);
    expect(host.findAll("h2").map(row => row.text())).toEqual(["我的常用", "资产与记录", "协作", "个人活动", "身份与安全", "其他"]);
    await pins[1].trigger("click");
    const rows = () => host.findAll(".flare-settings__row");
    expect(rows().slice(0, 2).map(row => row.text())).toEqual(["钱包", "账单"]);
    await rows()[0].trigger("click");
    const tabs = host.findAll('[role="tab"]');
    expect(tabs.map(tab => tab.text())).toEqual(["全部", "资产与记录", "协作", "个人活动"]);
    await tabs[1].trigger("click");
    expect(host.find(".flare-quick-tiles").exists()).toBe(false);
    expect(rows()).toHaveLength(3);
    const input = host.get("input");
    await input.setValue(" 日程 ");
    expect(rows().map(row => row.text())).toEqual(["日程需更新", "服务权限本机"]);
    expect(host.find('[role="tab"]').exists()).toBe(false);
    services.value = project([], ["1"]);
    await nextTick();
    expect(host.text()).toContain("没有匹配的服务");
    await rows()[0].trigger("click");
    expect(events).toEqual(["1", "0", "permissions"]);
    await input.setValue("");
    expect(host.get('[aria-selected="true"]').text()).toBe("资产与记录");
    await host.get('[role="tab"]').trigger("click");
    expect(host.text()).not.toContain("我的常用");
    services.value = project([], entries.map(row => row.id));
    await nextTick();
    expect(host.text()).toContain("换个关键词，或在「管理」恢复隐藏的服务。");
    expect(rows().map(row => row.text())).toEqual(["服务权限本机"]);
  });

  it("offers every category in the overflow sheet and falls back to all if that group disappears", async () => {
    const { services } = center(project(["0"]));
    await host.get('[aria-label="全部分类"]').trigger("click");
    const modal = document.querySelector('[role="dialog"]')!;
    const options = Array.from(modal.querySelectorAll<HTMLButtonElement>(".flare-settings__row"));
    expect(options.map(row => row.textContent?.trim())).toEqual(["全部", "资产与记录", "协作", "个人活动", "身份与安全", "其他"]);
    // X098: the current category carries the check, as Flutter's select rows do.
    expect(options.map(row => Boolean(row.querySelector(".flare-icon, svg")))).toEqual([true, false, false, false, false, false]);
    options[5].click();
    await nextTick();
    expect(host.findAll("h2").map(row => row.text())).toEqual(["其他"]);
    services.value = project(["0"], ["4"]);
    await nextTick();
    expect(host.get('[aria-selected="true"]').text()).toBe("全部");
    expect(host.get(".flare-quick-tiles").text()).toBe("钱包");
  });
});

function management() {
  const services = shallowRef(project(["3", "1", "2", "0"], ["5"]));
  const busy = ref(false);
  const error = ref("");
  const events: string[] = [];
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareServiceManagement, {
      services: services.value, busy: busy.value, error: error.value,
      onAction: (action, id) => events.push(`${action}:${id}`),
    });
  } }), { attachTo: document.body });
  return { services, events, busy, error };
}
const button = (label: string) => host.get(`button[aria-label="${label}"]`);

describe("service management", () => {
  it("keeps the pin limit actionable, names the count and actions, and only sends intents", async () => {
    const { services, events, busy, error } = management();
    expect(host.get(".flare-settings-notice").text()).toBe("最多固定 4 项。点星标固定，点箭头排序。");
    expect(host.findAll("h2").map(row => row.text())).toEqual(["常用 4/4", "其他服务", "已隐藏"]);
    expect(host.get("h2").attributes("aria-label")).toBe("已固定 4 项，最多 4 项");
    expect(button("取消固定日程").attributes("aria-pressed")).toBe("true");
    const rows = host.findAll(".flare-service-management__row");
    const actions = (i: number) => rows[i].findAll("button").map(key => key.attributes("aria-label"));
    expect(actions(0)).toEqual(["取消固定认证", "下移认证", "隐藏认证"]);
    expect(actions(1)).toEqual(["取消固定日程", "上移日程", "下移日程", "隐藏日程"]);
    expect(rows[1].text()).toContain("协作");
    expect(actions(3)).toEqual(["取消固定钱包", "上移钱包", "隐藏钱包"]);
    expect(actions(4)).toEqual(["固定行程", "隐藏行程"]);
    expect(actions(5)).toEqual(["恢复账单"]);
    expect(button("固定行程").attributes("aria-pressed")).toBe("false");
    await button("固定行程").trigger("click");
    expect(rows[4].element.nextElementSibling?.textContent).toBe("最多固定 4 项，请先取消一项");
    expect(events).toEqual([]);
    await button("取消固定日程").trigger("click");
    expect(host.get("h2").text()).toBe("常用 4/4");
    services.value = project(["3", "2", "0"], ["5"]);
    await nextTick();
    expect(host.text()).not.toContain("请先取消一项");
    await button("固定行程").trigger("click");
    await button("隐藏认证").trigger("click");
    await button("恢复账单").trigger("click");
    expect(events).toEqual(["unpin:1", "pin:4", "hide:3", "restore:5"]);
    busy.value = true;
    await nextTick();
    expect(host.findAll("button:not(:disabled)")).toHaveLength(0);
    busy.value = false;
    error.value = "服务设置未保存，请重试。";
    services.value = project([]);
    await nextTick();
    expect(host.get('[role="alert"]').text()).toBe(error.value);
    expect(host.findAll("h2").map(row => row.text())).toEqual(["常用 0/4", "其他服务"]);
  });

  it("keeps focus on the same move action or the opposite at a boundary, with keyboard alternatives", async () => {
    const { services, events, busy } = management();
    await button("上移投票").trigger("click");
    busy.value = true;
    await nextTick();
    services.value = project(["3", "2", "1", "0"]);
    busy.value = false;
    await nextTick();
    expect(document.activeElement).toBe(button("上移投票").element);
    await button("上移投票").trigger("keydown", { altKey: true, key: "ArrowUp" });
    services.value = project(["2", "3", "1", "0"]);
    await nextTick();
    expect(document.activeElement).toBe(button("下移投票").element);
    await button("下移日程").trigger("click");
    services.value = project(["2", "3", "0", "1"]);
    await nextTick();
    expect(document.activeElement).toBe(button("上移日程").element);
    expect(events).toEqual(["movePinUp:2", "movePinUp:2", "movePinDown:1"]);
  });
});

describe("service motion", () => {
  const played: { el: HTMLElement; from: Keyframe; duration: number; cancel: ReturnType<typeof vi.fn> }[] = [];
  const media = Object.assign(new EventTarget(), { matches: false });
  const style = document.createElement("style");
  style.textContent = ".flare-settings,.flare-service-management__row,.flare-service-management button { --flare-transition-fast: 126ms ease; }";
  let tall: string;
  beforeEach(() => {
    media.matches = false;
    tall = "";
    played.length = 0;
    document.head.append(style);
    vi.stubGlobal("matchMedia", () => media);
    vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
      const rows = Array.from(document.querySelectorAll(".flare-service-management__row"));
      return { top: rows.indexOf(this) * 52, height: this.getAttribute("aria-label") === tall ? 76 : 52 } as DOMRect;
    });
    Object.defineProperty(HTMLElement.prototype, "animate", { configurable: true, value(this: HTMLElement, frames: Keyframe[], options: KeyframeAnimationOptions) {
      const cancel = vi.fn();
      played.push({ el: this, from: frames[0], duration: Number(options.duration), cancel });
      return Object.assign(new EventTarget(), { cancel });
    } });
  });
  afterEach(() => {
    style.remove();
    Reflect.deleteProperty(HTMLElement.prototype, "animate");
    vi.restoreAllMocks();
    vi.unstubAllGlobals();
  });

  it("fades the chosen directory once, never on search, reselect or refresh", async () => {
    const { services } = center(project(["0"]));
    const category = host.findAll('[role="tab"]')[1];
    await category.trigger("click");
    expect(played.map(a => a.duration)).toEqual([126]);
    expect(played[0].el.matches(".flare-settings")).toBe(true);
    await category.trigger("click");
    await host.get("input").setValue("日");
    await host.get("input").setValue("");
    services.value = project(["0"]);
    await nextTick();
    expect(played).toHaveLength(1);
  });

  it("moves only an equal adjacent confirmed pair, stopping both on live reduction", async () => {
    const { services, events } = management();
    await button("上移投票").trigger("click");
    expect(played).toHaveLength(0);
    services.value = project(["3", "2", "1", "0"], ["5"]);
    await nextTick();
    expect(played.map(a => a.from.translate).sort()).toEqual(["0 -52px", "0 52px"]);
    expect(played.map(a => a.duration)).toEqual([126, 126]);
    expect(document.activeElement).toBe(button("上移投票").element);
    media.matches = true;
    media.dispatchEvent(new Event("change"));
    expect(played.every(a => a.cancel.mock.calls.length === 1)).toBe(true);
    await button("上移投票").trigger("click");
    services.value = project(["2", "3", "1", "0"], ["5"]);
    await nextTick();
    media.matches = false;
    media.dispatchEvent(new Event("change"));
    expect(played).toHaveLength(2);
    expect(events).toEqual(["movePinUp:2", "movePinUp:2"]);
  });

  it("moves focus to the projected star alone and suppresses unequal and bulk swaps", async () => {
    const { services } = management();
    tall = "投票";
    await button("上移投票").trigger("click");
    services.value = project(["3", "2", "1", "0"], ["5"]);
    await nextTick();
    await button("上移投票").trigger("click");
    services.value = project(["2", "3", "0", "1"], ["5"]);
    await nextTick();
    expect(played).toHaveLength(0);
    await button("取消固定投票").trigger("click");
    services.value = project(["3", "0", "1"], ["5"]);
    await nextTick();
    expect(played.map(a => a.el)).toEqual([button("固定投票").element]);
    expect(document.activeElement).toBe(button("固定投票").element);
    expect(played[0].from).toEqual({ opacity: "var(--flare-opacity-peer)" });
  });
});
