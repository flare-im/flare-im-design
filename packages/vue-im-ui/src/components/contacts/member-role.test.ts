// @vitest-environment happy-dom
import { afterEach, expect, it } from "vitest";
import { mount, flushPromises } from "@vue/test-utils";
import { defineComponent, h, ref, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareGroupDetail from "./FlareGroupDetail.vue";
import FlareContactDetail from "./FlareContactDetail.vue";
import FlareMemberRoleSheet from "./FlareMemberRoleSheet.vue";
import FlareMentionPicker from "../composer/FlareMentionPicker.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";

const long = "Z".repeat(100);
const members = [
  { id: "b", name: "Team B" }, { id: "a", name: "Team A" },
  { id: "c", name: "Team C", role: "admin" }, { id: "z", name: "Team " + long, role: "owner" },
];
const model = () => ({
  groupId: "g", name: "Team", members, memberCount: 4, ownerId: "z", adminIds: ["c"],
  mutedIds: [], capabilities: {}, memberActions: {}, discoverable: false,
});
let host: ReturnType<typeof mount>;
function show(component: Component, props: () => object, locale: "zh-CN" | "en-US" = "zh-CN") {
  host = mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    return () => h(component, props());
  } }), { attachTo: document.body });
}
afterEach(() => { host.unmount(); document.body.innerHTML = ""; });

it("pins before clipping the grid, refreshes roles, and speaks the whole name once", async () => {
  const group = ref({ ...model(), members: [...Array.from({ length: 21 }, (_, i) => ({ id: String(i), name: String(i) })), ...members] });
  show(FlareGroupDetail, () => ({ model: group.value }));
  const cells = () => host.findAll(".flare-member-grid__cell");
  expect(cells()[0].attributes("aria-label")).toBe("Team " + long + "，群主");
  expect(cells()[0].get(".flare-member-grid__badge").attributes("aria-hidden")).toBe("true");
  expect(cells()[0].get(".flare-member-grid__badge").text()).toBe("主");
  expect(cells()[1].get(".flare-member-grid__badge").text()).toBe("管");
  group.value.ownerId = "a";
  group.value.adminIds = [];
  await flushPromises();
  expect(cells()[0].attributes("aria-label")).toBe("Team A，群主");
  expect(host.findAll(".flare-member-grid__badge")).toHaveLength(1);
});

it("keeps join order within each tier and host relevance in a search", async () => {
  show(FlareGroupDetail, () => ({ model: model(), onSearchMembers: () => {} }));
  await host.get(".flare-member-grid__head").trigger("click");
  await flushPromises();
  const rows = () => [...document.querySelectorAll(".flare-group-detail__members [data-contact-id]")];
  expect(rows().map(row => row.getAttribute("data-contact-id"))).toEqual(["z", "c", "b", "a"]);
  expect(rows()[0].querySelector("button")?.getAttribute("aria-label")).toBe("Team " + long + "，群主");
  expect(rows()[0].querySelector(".flare-tag--brand")?.textContent).toBe("群主");
  expect(rows()[1].querySelector(".flare-tag--neutral")?.textContent).toBe("管理员");
  host.getComponent(FlareSearchBar).vm.$emit("update:modelValue", "Team");
  await flushPromises();
  expect(rows().map(row => row.getAttribute("data-contact-id"))).toEqual(["b", "a", "c", "z"]);
  expect(rows()[3].querySelector(".flare-tag")?.textContent).toBe("群主");
});

it("pins roles below everyone until the mention search starts", async () => {
  show(FlareMentionPicker, () => ({ candidates: members, allowEveryone: true }));
  const names = () => host.findAll('[role="option"] strong').map(el => el.text());
  expect(names().slice(1)).toEqual(["Team " + long, "Team C", "Team B", "Team A"]);
  expect(host.findAll('[role="option"]')[2].attributes("aria-label")).toBe("Team C，管理员");
  await host.get("input").setValue("Team");
  expect(names()).toEqual(members.map(m => m.name));
  expect(host.get(".flare-tag--brand").text()).toBe("群主");
});

it.each([FlareContactDetail, FlareMemberRoleSheet])("shows the role by the profile name in English", component => {
  show(component, () => component === FlareContactDetail
    ? { contact: members[2], memberRole: "admin" }
    : { member: { ...members[2], muted: false } }, "en-US");
  expect(host.get(".flare-tag--neutral").text()).toBe("Admin");
  expect(host.get(".flare-tag--neutral").attributes("aria-hidden")).toBe("true");
});

it("keeps a search-only member visible until the action sheet closes and updates their tag in place", async () => {
  const group = ref({ ...model(), members: [members[0]], memberActions: { c: { canMute: true } } });
  show(FlareGroupDetail, () => ({
    model: group.value,
    onSearchMembers: (query: string) => { group.value.members = [members[query ? 2 : 0]]; },
  }));
  await host.get(".flare-member-grid__head").trigger("click");
  await flushPromises();
  host.getComponent(FlareSearchBar).vm.$emit("update:modelValue", "Team C");
  await flushPromises();
  document.querySelector<HTMLButtonElement>('[data-contact-id="c"] button')!.click();
  await flushPromises();
  const header = () => document.querySelector(".flare-group-detail__member-actions .flare-contact-item");
  expect(header()?.querySelector(".flare-tag")?.textContent).toBe("管理员");
  expect(header()?.querySelector('[role="group"]')?.getAttribute("aria-label")).toBe("Team C，管理员");
  group.value.ownerId = "c";
  group.value.adminIds = [];
  await flushPromises();
  expect(header()?.querySelector(".flare-tag--brand")?.textContent).toBe("群主");
});
