// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick } from "vue";
import { describe, expect, it, vi } from "vitest";
import FlareContactItem from "./FlareContactItem.vue";
import FlareContactList from "./FlareContactList.vue";
import { contactIndexVisibleLetters } from "../../utils/contactIndex";

const people = [
  { id: "u1", name: "Ann", signature: "Design" },
  { id: "u2", name: "Bob" },
];

const FOCUSABLE = "button, [href], input, select, textarea, [tabindex]:not([tabindex='-1'])";

describe("FlareContactList selection", () => {
  it("P003 bounds 10,000 names, keeps the reading ID across insertions and reaches offscreen contacts", async () => {
    const items = Array.from({ length: 10000 }, (_, i) => ({ id: String(i), name: "B" + String(i).padStart(5, "0") }));
    const measure = vi.spyOn(HTMLElement.prototype, "offsetHeight", "get")
      .mockImplementation(function (this: HTMLElement) { return this.hasAttribute("data-contact-id") ? 52 : 34; });
    const wrapper = mount(FlareContactList, { props: { items, onSelect: () => {} }, attachTo: document.body });
    const list = wrapper.get(".flare-contact-list__scroll");
    Object.defineProperty(list.element, "clientHeight", { value: 520 });
    await nextTick();
    measure.mockRestore();
    expect(wrapper.findAll("[data-contact-id]").length).toBeLessThan(40);
    list.element.scrollTop = 34 + 52 * 400 + 9;
    await list.trigger("scroll");
    expect(wrapper.findAll("[data-contact-id]").map(row => row.attributes("data-contact-id"))).toContain("400");
    const more = [{ id: "a", name: "A" }, { id: "b", name: "B" }, ...items];
    await wrapper.setProps({ items: more });
    await nextTick();
    expect(list.element.scrollTop).toBe(68 + 52 * 402 + 9);
    expect(wrapper.vm.focusLast()).toBe(true);
    await nextTick();
    expect(document.activeElement?.closest("[data-contact-id]")?.getAttribute("data-contact-id")).toBe("9999");
    expect(wrapper.vm.focusFirst()).toBe(true);
    await nextTick();
    expect(document.activeElement?.closest("[data-contact-id]")?.getAttribute("data-contact-id")).toBe("a");
    wrapper.unmount();
  });
  it("restores a populated list and publishes only the scroll offset", async () => {
    const wrapper = mount(FlareContactList, { props: { items: people, scrollOffset: 0 } });
    const list = wrapper.get(".flare-contact-list__scroll");
    Object.defineProperty(list.element, "clientHeight", { value: 120 });
    await wrapper.setProps({ scrollOffset: 80 });
    expect(list.element.scrollTop).toBe(80);
    list.element.scrollTop = 32;
    await list.trigger("scroll");
    expect(wrapper.emitted("update:scrollOffset")?.at(-1)).toEqual([32]);
    wrapper.unmount();
  });
  it("moves between row controls without selecting and leaves trailing actions alone", async () => {
    const wrapper = mount(FlareContactList, {
      props: { items: people, indexed: false, onSelect: () => {} },
      slots: { trailing: () => h("button", { class: "remove" }, "Remove") },
      attachTo: document.body,
    });
    const rows = wrapper.findAll("button.flare-contact-item__main");
    expect(wrapper.vm.focusFirst()).toBe(true);
    expect(document.activeElement).toBe(rows[0].element);
    await rows[0].trigger("keydown", { key: "ArrowDown" });
    expect(document.activeElement).toBe(rows[1].element);
    await rows[1].trigger("keydown", { key: "Home" });
    expect(document.activeElement).toBe(rows[0].element);
    await rows[0].trigger("keydown", { key: "ArrowUp" });
    expect(wrapper.emitted("focusSearch")).toEqual([[]]);
    expect(wrapper.emitted("select")).toBeUndefined();
    expect(wrapper.vm.focusContact("u2")).toBe(true);
    expect(document.activeElement).toBe(rows[1].element);
    expect(wrapper.vm.focusContact("missing")).toBe(false);
    const trailing = wrapper.findAll("button.remove")[0];
    (trailing.element as HTMLElement).focus();
    await trailing.trigger("keydown", { key: "ArrowDown" });
    expect(document.activeElement).toBe(trailing.element);
    wrapper.unmount();
  });

  it("supports picker keyboard navigation without toggling checkboxes", async () => {
    const wrapper = mount(FlareContactList, { props: { items: people, selectable: true, indexed: false }, attachTo: document.body });
    const boxes = wrapper.findAll("[role=checkbox]");
    wrapper.vm.focusLast();
    expect(document.activeElement).toBe(boxes[1].element);
    await boxes[1].trigger("keydown", { key: "ArrowUp", isComposing: true });
    expect(document.activeElement).toBe(boxes[1].element);
    await boxes[1].trigger("keydown", { key: "ArrowUp" });
    expect(document.activeElement).toBe(boxes[0].element);
    await boxes[0].trigger("keydown", { key: "End" });
    expect(document.activeElement).toBe(boxes[1].element);
    expect(wrapper.emitted("toggleSelect")).toBeUndefined();
    wrapper.unmount();
  });

  it("renders each selectable row as one checkbox named by the contact and toggles from anywhere on the row", async () => {
    const wrapper = mount(FlareContactList, {
      props: { items: people, indexed: false, selectable: true, selectedIds: ["u2"], onSelect: () => {} },
      attachTo: document.body,
    });
    const rows = wrapper.findAll(".flare-contact-item");
    expect(rows).toHaveLength(2);
    for (const row of rows) {
      // The checkbox is the row's only focus stop.
      expect(row.element.querySelectorAll(FOCUSABLE)).toHaveLength(1);
    }
    const boxes = wrapper.findAll("[role=checkbox]");
    expect(boxes.map((box) => box.attributes("aria-label"))).toEqual(["Ann", "Bob"]);
    expect(boxes.map((box) => box.attributes("aria-checked"))).toEqual(["false", "true"]);

    // A tap on the name (not the box) toggles through the row label; `select` stays silent.
    await rows[0].get(".flare-contact-item__name").trigger("click");
    await boxes[1].trigger("click");
    expect(wrapper.emitted("toggleSelect")).toEqual([["u1"], ["u2"]]);
    expect(wrapper.emitted("select")).toBeUndefined();
    // The host owns the selection: nothing flips until selectedIds changes.
    expect(wrapper.findAll("[role=checkbox]").map((box) => box.attributes("aria-checked"))).toEqual(["false", "true"]);
    await wrapper.setProps({ selectedIds: ["u1"] });
    expect(wrapper.findAll("[role=checkbox]").map((box) => box.attributes("aria-checked"))).toEqual(["true", "false"]);
    wrapper.unmount();
  });

  it("keeps trailing content focusable and its clicks away from the row", async () => {
    const rowClick = vi.fn();
    const action = vi.fn();
    const wrapper = mount(FlareContactList, {
      props: { items: people, indexed: false, onSelect: () => {} },
      slots: {
        trailing: ({ item }: { item: { id: string; name: string } }) => h("button", { class: "remove", onClick: () => action(item.id) }, `Remove ${item.name}`),
      },
      attachTo: document.body,
    });
    const firstRow = wrapper.get(".flare-contact-item");
    firstRow.element.addEventListener("click", rowClick);
    const remove = firstRow.get("button.remove");
    expect(remove.text()).toBe("Remove Ann");
    // Row button + trailing button: two separate focus stops.
    expect(firstRow.element.querySelectorAll(FOCUSABLE)).toHaveLength(2);

    await remove.trigger("click");
    expect(action).toHaveBeenCalledWith("u1");
    expect(rowClick).not.toHaveBeenCalled();
    expect(wrapper.emitted("select")).toBeUndefined();

    await firstRow.get("button.flare-contact-item__main").trigger("click");
    expect(wrapper.emitted("select")).toEqual([[people[0]]]);
    wrapper.unmount();
  });

  it("renders display-only rows when nobody handles select", () => {
    const wrapper = mount(FlareContactList, { props: { items: people, indexed: false } });
    expect(wrapper.find("button").exists()).toBe(false);
    expect(wrapper.findAll(".flare-contact-item__main")).toHaveLength(2);
    wrapper.unmount();
  });

  it("toggles a standalone selectable item without a payload", async () => {
    const wrapper = mount(FlareContactItem, {
      props: { item: people[0], selectable: true, selected: true, showPresence: true },
      attachTo: document.body,
    });
    const box = wrapper.get("[role=checkbox]");
    expect(box.attributes("aria-checked")).toBe("true");
    await wrapper.get(".flare-contact-item__name").trigger("click");
    expect(wrapper.emitted("toggleSelect")).toEqual([[]]);
    expect(wrapper.emitted("select")).toBeUndefined();
    wrapper.unmount();
  });
});

describe("FlareContactList index", () => {
  const contacts = [
    { id: "c1", name: "周屿" }, { id: "c2", name: "Ann" }, { id: "c3", name: "林夏" },
    { id: "c4", name: "8号机" }, { id: "c5", name: "陆遥" }, { id: "c6", name: "李" },
  ];

  it("groups Chinese names by pinyin initial, A to Z with # last, names in pinyin order", () => {
    const wrapper = mount(FlareContactList, { props: { items: contacts } });
    const heads = wrapper.findAll(".flare-contact-list__head").map((head) => head.text());
    expect(heads).toEqual(["A", "L", "Z", "#"]);
    const lGroup = wrapper.findAll('[role="group"]')[1];
    expect(lGroup.findAll(".flare-contact-item__name").map((name) => name.text())).toEqual(["李", "林夏", "陆遥"]);
    wrapper.unmount();
  });

  it("offers the index as named buttons that scroll within this list only", async () => {
    const page = mount(defineComponent({
      render: () => h("div", [h(FlareContactList, { items: contacts, class: "first" }), h(FlareContactList, { items: contacts, class: "second" })]),
    }), { attachTo: document.body });
    const [first, second] = page.findAllComponents(FlareContactList);
    const index = first.get("nav.flare-contact-list__idx");
    expect(index.attributes("aria-label")).toBe("联系人索引");
    const buttons = index.findAll("button");
    expect(buttons.map((button) => button.attributes("aria-label"))).toEqual(["跳到 A", "跳到 L", "跳到 Z", "跳到 #"]);
    const ids = page.findAll(".flare-contact-list__head").map((head) => head.attributes("id"));
    expect(new Set(ids).size).toBe(ids.length);
    const list = first.get<HTMLElement>(".flare-contact-list__scroll").element;
    const other = second.get<HTMLElement>(".flare-contact-list__scroll").element;
    first.get('[data-index-letter="Z"]').element.parentElement!.getBoundingClientRect = () => new DOMRect(0, 160, 340, 60);
    Object.defineProperties(list, { scrollHeight: { value: 560 }, clientHeight: { value: 300 } });
    await buttons[2].trigger("click");
    expect(list.scrollTop).toBe(160);
    expect(other.scrollTop).toBe(0);
    page.unmount();
  });

  it("interrupts a timed tap on reversal, manual input or a live motion preference", async () => {
    const media = Object.assign(new EventTarget(), { matches: false });
    vi.stubGlobal("matchMedia", () => media);
    const wrapper = mount(FlareContactList, { props: { items: contacts }, attachTo: document.body });
    try {
      const list = wrapper.get<HTMLElement>(".flare-contact-list__scroll").element;
      const animate = vi.fn(() => ({ cancel: vi.fn(), effect: { getComputedTiming: () => ({ progress: 0.5 }) } }));
      Object.defineProperties(list, { scrollHeight: { value: 800 }, clientHeight: { value: 300 }, animate: { value: animate } });
      list.style.setProperty("--flare-transition-normal", "200ms ease-out");
      wrapper.findAll("[data-index-letter]").forEach((head, i) => {
        head.element.parentElement!.getBoundingClientRect = () => new DOMRect(0, i * 100 - list.scrollTop, 300, 100);
      });
      const keys = wrapper.findAll("nav button");
      await keys[2].trigger("click");
      expect(animate).toHaveBeenCalledWith([], { duration: 200, easing: "ease-out" });
      await keys[0].trigger("click");
      expect(animate.mock.results[0].value.cancel).toHaveBeenCalledOnce();
      await keys[2].trigger("click");
      list.dispatchEvent(new Event("wheel"));
      expect(animate.mock.results[1].value.cancel).toHaveBeenCalledOnce();
      await keys[3].trigger("click");
      media.matches = true;
      media.dispatchEvent(new Event("change"));
      await nextTick();
      expect(list.scrollTop).toBe(300);
      expect(animate.mock.results[2].value.cancel).toHaveBeenCalledOnce();
      media.matches = false;
      media.dispatchEvent(new Event("change"));
      await nextTick();
      expect(animate).toHaveBeenCalledTimes(3);
    } finally { wrapper.unmount(); vi.unstubAllGlobals(); }
  });

  it("keeps the index inside the list content when a classic scrollbar appears or disappears", async () => {
    let resize!: () => void;
    vi.stubGlobal("ResizeObserver", class {
      constructor(private notify: () => void) {}
      observe(el: Element) {
        if (el.matches(".flare-contact-list__scroll")) resize = this.notify;
      }
      disconnect() {}
    });
    const wrapper = mount(FlareContactList, { props: { items: [] } });
    try {
      await wrapper.setProps({ items: contacts });
      const list = wrapper.get(".flare-contact-list__scroll").element;
      const index = wrapper.get<HTMLElement>(".flare-contact-list__idx").element;
      let width = 308;
      Object.defineProperties(list, { offsetWidth: { value: 319 }, clientWidth: { get: () => width } });
      resize();
      await nextTick();
      expect(index.style.insetInlineEnd).toBe("11px");
      width = 319;
      resize();
      await nextTick();
      expect(index.style.insetInlineEnd).toBe("0px");
    } finally {
      wrapper.unmount();
      vi.unstubAllGlobals();
    }
  });

  it("uses the visible letter on a folded tap when the nav captures pointerup", async () => {
    const items = Array.from("ABCDEFGHIJKLMNOPQRSTUVWXYZ#", id => ({ id, name: id }));
    const wrapper = mount(FlareContactList, { props: { items }, attachTo: document.body });
    try {
      const nav = wrapper.get("nav");
      nav.element.getBoundingClientRect = () => new DOMRect(0, 0, 44, 308);
      Object.defineProperty(nav.get("button").element, "offsetHeight", { value: 44 });
      const list = wrapper.get<HTMLElement>(".flare-contact-list__scroll").element;
      Object.defineProperties(list, { scrollHeight: { value: 3200 }, clientHeight: { value: 308 } });
      await wrapper.setProps({ items: [...items] }); await nextTick(); await nextTick();
      wrapper.findAll("[data-index-letter]").forEach((head, i) => {
        head.element.parentElement!.getBoundingClientRect = () => new DOMRect(0, i * 100 - list.scrollTop, 300, 100);
      });
      const keys = nav.findAll("button:not(.is-folded)");
      expect(keys.map(key => key.text())).toEqual(["A", "E", "J", "N", "R", "W", "#"]);
      for (const [index, offset] of [[6, 2600], [0, 0]]) {
        const point = { pointerId: 3, clientY: 44 * index + 22 };
        await keys[index].trigger("pointerdown", point);
        await nav.trigger("pointerup", point);
        expect(list.scrollTop).toBe(offset);
      }
    } finally { wrapper.unmount(); }
  });

  // P4-7: a drag over the index reaches every letter, the folded ones included.
  it("jumps to the letter under a drag over the index", async () => {
    const wrapper = mount(FlareContactList, { props: { items: contacts }, attachTo: document.body });
    const nav = wrapper.get("nav.flare-contact-list__idx");
    (nav.element as HTMLElement).getBoundingClientRect = () => ({ top: 0, height: 400, left: 0, width: 44, right: 44, bottom: 400, x: 0, y: 0, toJSON: () => ({}) });
    const list = wrapper.get<HTMLElement>(".flare-contact-list__scroll").element;
    Object.defineProperties(list, { scrollHeight: { value: 960 }, clientHeight: { value: 300 } });
    wrapper.findAll("[data-index-letter]").forEach((head, i) => {
      head.element.parentElement!.getBoundingClientRect = () => new DOMRect(0, i * 140 - list.scrollTop, 340, 140);
    });
    await nav.trigger("pointerdown", { pointerId: 1, clientY: 10 });
    await nav.trigger("pointermove", { pointerId: 1, clientY: 250 });
    expect(list.scrollTop).toBe(280);
    await nav.trigger("pointermove", { pointerId: 1, clientY: 110 });
    expect(list.scrollTop).toBe(140);
    await nav.trigger("pointercancel", { pointerId: 1, clientY: 260 });
    await nav.trigger("pointermove", { pointerId: 1, clientY: 390 });
    expect(list.scrollTop).toBe(140);
    wrapper.unmount();
  });
});

describe("contactIndexVisibleLetters", () => {
  const letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ#".split("");
  it("draws every letter when they fit", () => {
    expect([...contactIndexVisibleLetters(letters, 27)]).toEqual(letters);
    expect([...contactIndexVisibleLetters(letters, Number.POSITIVE_INFINITY)]).toEqual(letters);
  });
  it("keeps the first and the last and spaces the rest when they do not", () => {
    const shown = [...contactIndexVisibleLetters(letters, 7)];
    expect(shown).toHaveLength(7);
    expect(shown[0]).toBe("A");
    expect(shown.at(-1)).toBe("#");
    expect(shown).toEqual(["A", "E", "J", "N", "R", "W", "#"]);
    expect([...contactIndexVisibleLetters(letters, 1)]).toEqual(["A", "#"]);
  });
});

describe("FlareContactList empty slot", () => {
  it("announces first loading instead of a blank scroller or an empty result, and keeps rows during refresh", async () => {
    const wrapper = mount(FlareContactList, { props: { items: [], loading: true }, slots: { empty: '<p class="host-empty">No matches</p>' } });
    expect(wrapper.attributes("aria-busy")).toBe("true");
    expect(wrapper.find('[role="status"]').exists()).toBe(true);
    expect(wrapper.text()).toContain("加载中");
    expect(wrapper.find('.host-empty').exists()).toBe(false);
    await wrapper.setProps({ items: people });
    expect(wrapper.findAll('.flare-contact-item')).toHaveLength(2);
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
    await wrapper.setProps({ loading: false });
    expect(wrapper.attributes("aria-busy")).toBe("false");
    wrapper.unmount();
  });

  it("draws the kit's own empty state when the host gives none", () => {
    const wrapper = mount(FlareContactList, { props: { items: [] } });
    expect(wrapper.find(".flare-empty").exists()).toBe(true);
    wrapper.unmount();
  });

  it("lets the host replace it, for a directory that is empty for a reason only the host knows", () => {
    const wrapper = mount(FlareContactList, {
      props: { items: [] },
      slots: { empty: '<p class="host-empty">没有匹配的联系人，换个筛选条件试试</p>' },
    });
    expect(wrapper.find(".host-empty").text()).toContain("换个筛选条件");
    expect(wrapper.find(".flare-empty").exists()).toBe(false);
    wrapper.unmount();
  });

  it("shows neither once there is someone to list", () => {
    const wrapper = mount(FlareContactList, {
      props: { items: people },
      slots: { empty: '<p class="host-empty">nothing</p>' },
    });
    expect(wrapper.find(".host-empty").exists()).toBe(false);
    expect(wrapper.find(".flare-empty").exists()).toBe(false);
    wrapper.unmount();
  });
});

it("keeps selected identities visible across filtered and empty pages, removing by stable id", async () => {
  const selected = [{ id: "ivy", name: "Ivy" }, { id: "kim", name: "Kim" }];
  const wrapper = mount(FlareContactList, { props: { items: [selected[0]], indexed: false, selectable: true, selectedIds: ["ivy", "kim"], selectedItems: selected } });
  expect(wrapper.findAll(".flare-contact-list__chip").map(el => el.attributes("aria-label"))).toEqual(["移除已选成员 Ivy", "移除已选成员 Kim"]);
  await wrapper.setProps({ items: [] });
  expect(wrapper.findAll(".flare-contact-list__chip")).toHaveLength(2);
  await wrapper.findAll(".flare-contact-list__chip")[1].trigger("click");
  expect(wrapper.emitted("toggleSelect")).toEqual([["kim"]]);
  await wrapper.setProps({ selectedIds: ["ivy"] });
  expect(wrapper.findAll(".flare-contact-list__chip").map(el => el.attributes("aria-label"))).toEqual(["移除已选成员 Ivy"]);
  wrapper.unmount();
});

describe("FlareContactList group matches", () => {
  it("lists the matching groups under the friends with a 群聊 heading and reports the chosen one", async () => {
    const group = { id: "g1", name: "Design Club", memberCount: 3 };
    const wrapper = mount(FlareContactList, {
      props: { items: [], indexed: false, groupMatches: [group], onSelect: () => {} },
      attachTo: document.body,
    });
    expect(wrapper.get(".flare-section-title").text()).toBe("群聊");
    const row = wrapper.get("[data-group-id='g1']");
    expect(row.getComponent({ name: "FlareAvatar" }).props("group")).toBe(true);
    await row.get("button").trigger("click");
    expect(wrapper.emitted("selectGroup")).toEqual([[group]]);
    expect(wrapper.emitted("select")).toBeUndefined();
    wrapper.unmount();
  });
});
