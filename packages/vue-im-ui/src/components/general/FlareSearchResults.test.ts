// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, type Component } from "vue";
import { afterEach, describe, expect, it } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import type { FlareSearchResultGroup } from "../../shared/contracts";
import FlareSearchResults from "./FlareSearchResults.vue";

const hosts: ReturnType<typeof mount>[] = [];
afterEach(() => hosts.splice(0).forEach(host => host.unmount()));

function mountResults(groups: FlareSearchResultGroup[], extra: Record<string, unknown> = {}) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(FlareSearchResults as Component, { groups, query: "ship", ...extra });
    },
  }), { attachTo: document.body });
  hosts.push(host);
  return host.findComponent(FlareSearchResults);
}

describe("FlareSearchResults", () => {
  it("limits only the idle palette to three recent chats and puts quick access next in keyboard order", async () => {
    const chats = Array.from({ length: 6 }, (_, i) => ({ id: String(i), kind: "conversation" as const, title: `Chat ${i}` }));
    const groups: FlareSearchResultGroup[] = [
      { kind: "conversation", label: "Recent chats", items: chats },
      { kind: "action", label: "Quick access", items: [
        { id: "add", kind: "action", title: "Add friend" },
        { id: "services", kind: "action", title: "Services" },
      ] },
    ];
    const palette = mountResults(groups, { variant: "palette", query: " " });
    const rows = palette.findAll(".flare-search-row");
    expect(rows.map(row => row.attributes("aria-label"))).toEqual(["Chat 0", "Chat 1", "Chat 2", "Add friend", "Services"]);
    await rows[2].trigger("keydown", { key: "ArrowDown" });
    expect(document.activeElement).toBe(rows[3].element);
    expect(mountResults(groups, { query: "" }).findAll(".flare-search-row")).toHaveLength(8);
    expect(mountResults([groups[0]], { variant: "palette", query: "Chat" }).findAll(".flare-search-row")).toHaveLength(6);
  });

  it("draws icons for messages and quick access rows, a group's square, and the palette's first row as the default", () => {
    const opened: string[] = [];
    const results = mountResults([
      { kind: 'conversation', label: 'Recent chats', items: [{ id: 'c1', kind: 'conversation', title: 'Hike', group: true, target: { conversationId: 'c1' } }] },
      { kind: 'message', label: 'Messages', items: [{ id: 'm1', kind: 'message', title: 'Ivy', subtitle: 'ship it' }] },
      { kind: 'action', label: 'Quick access', items: [{ id: 'add-friend', kind: 'action', title: 'Add friend', icon: 'person-add' }] },
    ], { variant: 'palette', onOpen: (item: { id: string }) => opened.push(item.id) });
    const rows = results.findAll('.flare-search-row');
    expect(rows[0].classes()).toContain('is-default');
    expect(rows[0].find('.im-avatar--group').exists()).toBe(true);
    expect(rows[1].find('.flare-search-row__icon').exists()).toBe(true);
    expect(rows[2].find('.flare-search-row__icon').exists()).toBe(true);
    expect(rows.every((row) => row.find('.flare-search-row__chevron').exists())).toBe(true);
    expect((results.vm as unknown as { openDefault: () => boolean }).openDefault()).toBe(true);
    expect(opened).toEqual(['c1']);
  });

  it("puts the lookup hint under the lookup row", () => {
    const results = mountResults([], { lookupText: 'Find a user or group ID', lookupHint: 'Look up this keyword online', onLookup: () => {} });
    expect(results.get('.flare-search-lookup').text()).toBe('Find a user or group IDLook up this keyword online');
  });

  it("keeps a late message match in the visible excerpt and the complete message in its accessible name", () => {
    const subtitle = '🙂前文'.repeat(100) + 'ship the release' + '，后文'.repeat(100);
    const results = mountResults([{ kind: 'message', label: 'Messages', items: [{ id: 'm', kind: 'message', title: 'Ivy', subtitle }] }]);
    const row = results.get('.flare-search-row');
    expect(row.get('.flare-search-row__sub').text()).toContain('ship');
    expect(row.get('.flare-search-row__sub').text().length).toBeLessThan(200);
    expect(row.get('.hit').text()).toBe('ship');
    expect(row.attributes('aria-label')).toBe(`Ivy, ${subtitle}`);
    expect(row.attributes('title')).toBe(subtitle);
  });

  it("moves through results and see-more, skips empty groups, and offers a route back to search", async () => {
    const results = mountResults([
      { kind: 'contact', label: 'Contacts', items: [], hasMore: true },
      { kind: 'message', label: 'Messages', items: [
        { id: 'm1', kind: 'message', title: 'One' },
        { id: 'm2', kind: 'message', title: 'Two' },
      ], hasMore: true },
    ]);
    const api = results.vm as unknown as { focusResult: (edge: 'first' | 'last') => boolean };
    const rows = results.findAll('.flare-search-row');
    expect(api.focusResult('first')).toBe(true);
    expect(document.activeElement).toBe(rows[0].element);
    await rows[0].trigger('keydown', { key: 'ArrowDown' });
    expect(document.activeElement).toBe(rows[1].element);
    await rows[1].trigger('keydown', { key: 'End' });
    expect(document.activeElement).toBe(results.findAll('.flare-search-more')[1].element);
    await results.findAll('.flare-search-more')[1].trigger('keydown', { key: 'Home' });
    expect(document.activeElement).toBe(rows[0].element);
    await rows[0].trigger('keydown', { key: 'ArrowUp' });
    expect(results.emitted('focusSearch')).toHaveLength(1);
    await rows[0].trigger('keydown', { key: 'ArrowDown', isComposing: true });
    expect(document.activeElement).toBe(rows[0].element);
  });

  it("keeps every hit in one conversation as its own row and emits its target", async () => {
    const results = mountResults([
      { kind: "contact", label: "Contacts", items: [{ id: "ivy", kind: "contact", title: "Ivy" }] },
      {
        kind: "message",
        label: "Messages",
        items: [
          { id: "ivy", kind: "message", title: "Ivy", subtitle: "ship it", target: { conversationId: "c-1", messageId: "ivy" } },
          { id: "m-2", kind: "message", title: "Ivy", subtitle: "shipping today", target: { conversationId: "c-1", messageId: "m-2" } },
        ],
      },
    ]);
    const rows = results.findAll(".flare-search-row");
    expect(rows).toHaveLength(3);
    await rows[2].trigger("click");
    expect(results.emitted("open")?.[0]?.[0]).toMatchObject({ kind: "message", target: { conversationId: "c-1", messageId: "m-2" } });
  });
  // 搜索接口只收 limit、不回总数:宿主多取一条就知道「还有」,但不知道有多少。给不出 total 时
  // 「查看全部 N 条」从来画不出来;hasMore 画一条不带数的「查看更多」,有 total 时 total 优先。
  it("offers a countless see-more row for a truncated group, and the counted one when the total is known", async () => {
    const item = (id: string) => ({ id, kind: "contact" as const, title: id });
    const results = mountResults([
      { kind: "contact", label: "Contacts", items: [item("a")], hasMore: true },
      { kind: "group", label: "Groups", items: [{ id: "g", kind: "group", title: "g" }], total: 9, hasMore: true },
      { kind: "message", label: "Messages", items: [{ id: "m", kind: "message", title: "m" }] },
    ]);
    const more = results.findAll(".flare-search-more");
    expect(more.map((row) => row.text())).toEqual(["See more", "View all 9"]);
    await more[0].trigger("click");
    expect(results.emitted("viewAll")?.[0]).toEqual(["contact"]);
  });

  // P4-5 (spec/global-search-layout-vectors.json): the remote lookup is the last row, also under an empty local
  // result, and only for a host that runs it.
  function mountLookup(groups: FlareSearchResultGroup[], listen: boolean) {
    const lookups: number[] = [];
    const host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("en-US");
        return () => h(FlareSearchResults as Component, {
          groups, query: "ship", lookupText: "Find a user or group ID", emptyText: "Only content on this device was searched",
          ...(listen ? { onLookup: () => lookups.push(1) } : {}),
        });
      },
    }), { attachTo: document.body });
    hosts.push(host);
    return { results: host.findComponent(FlareSearchResults), lookups };
  }

  it("ends with the lookup row, which arrow keys reach and which reports lookup", async () => {
    const { results, lookups } = mountLookup([{ kind: "contact", label: "Friends", items: [{ id: "a", kind: "contact", title: "a" }] }], true);
    const rows = results.findAll(".flare-search-row");
    expect(rows.at(-1)!.text()).toBe("Find a user or group ID");
    (rows[0].element as HTMLElement).focus();
    await rows[0].trigger("keydown", { key: "ArrowDown" });
    expect(document.activeElement).toBe(rows[1].element);
    await rows[1].trigger("click");
    expect(lookups).toHaveLength(1);
  });

  it("says only this device was searched and still offers the lookup when nothing local matched", () => {
    const { results } = mountLookup([{ kind: "contact", label: "Friends", items: [] }], true);
    expect(results.text()).toContain("Only content on this device was searched");
    expect(results.get(".flare-search-lookup").text()).toBe("Find a user or group ID");
  });

  it("draws no lookup row for a host that does not run the remote search", () => {
    const { results } = mountLookup([{ kind: "contact", label: "Friends", items: [] }], false);
    expect(results.find(".flare-search-lookup").exists()).toBe(false);
  });
});
