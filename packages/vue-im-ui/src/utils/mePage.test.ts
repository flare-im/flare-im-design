// @vitest-environment happy-dom
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import FlareSettingsRow from "../components/profile/FlareSettingsRow.vue";
import { flareMeAppCopy, flareMePage, type FlareMeMenu } from "./meMenu";

type Row = { key: string; label: string; icon: string; detail?: string; tag?: string };
interface PageVector {
  id: string;
  locale: "zh" | "en";
  menu: FlareMeMenu;
  summaries: Record<string, string>;
  expect: { services: { heading: boolean; all: boolean; items: Row[] } | null; records: Row[]; settings: Row | null };
}
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../spec/me-page-vectors.json"), "utf8")) as {
  copy: Record<"zh" | "en", Record<string, string>>;
  cases: PageVector[];
};
const LOCALES = { zh: "zh-CN", en: "en-US" } as const;

describe("flareMePage", () => {
  it.each(table.cases.map((v) => [v.id, v] as const))("follows the shared vector %s", (_id, v) => {
    const page = flareMePage(v.menu, undefined, v.summaries, LOCALES[v.locale]);
    const { services, ...rest } = page;
    expect(rest).toEqual({ records: v.expect.records, settings: v.expect.settings });
    expect(services && { heading: services.heading, all: services.all, items: services.items }).toEqual(v.expect.services);
  });

  it.each(Object.entries(LOCALES))("speaks the shared copy in %s", (lang, locale) => {
    const copy = table.copy[lang as "zh" | "en"];
    const page = flareMePage({ items: [
      { kind: "builtin", id: "moments" }, { kind: "builtin", id: "reports" }, { kind: "builtin", id: "invite" },
      { kind: "plugin", id: "plugin:a", upgrade: {} }, { kind: "builtin", id: "settings" },
    ] }, undefined, undefined, locale);
    expect(page.records.map((row) => row.label)).toEqual([copy.moments, copy.reports, copy.invite]);
    expect(page.settings?.label).toBe(copy.settings);
    expect(page.services?.items[0]).toMatchObject({ label: copy.pluginFallback, tag: copy.upgrade });
    expect(flareMeAppCopy(locale, "me.servicesHeading")).toBe(copy.servicesHeading);
    expect(flareMeAppCopy(locale, "me.allServices")).toBe(copy.allServices);
  });

  it("keeps every service in the SDK's order for the 全部服务 page while the 我 page shows four", () => {
    const five = table.cases.find((v) => v.id === "five-services-first-four")!;
    const services = flareMePage(five.menu, undefined, undefined, "zh-CN").services!;
    expect(services.items).toHaveLength(4);
    expect(services.catalog.map((row) => row.label)).toEqual(["钱包", "日程", "投票", "实名认证", "任务中心"]);
  });

  it("uses the SDK projection for membership and pins, retaining directory order and intentional gaps", () => {
    const menu = { items: ["a", "b", "c", "d", "e"].map(id => ({ kind: "plugin", id })) };
    const entry = (id: string) => ({ id, category: "identity" as const });
    const project = (pinnedIds: string[]) => flareMePage(menu, undefined, undefined, "en-US", {
      visible: ["c", "a"].map(entry), hidden: ["d", "b"].map(entry), pinnedIds,
    }).services!;
    const services = project(["c", "c", "b", "e", "a", "revoked"]);
    expect(services.items.map(row => row.key)).toEqual(["c", "a"]);
    expect(services.catalog.map(row => row.key)).toEqual(["a", "c"]);
    expect(services.hidden.map(row => row.key)).toEqual(["b", "d"]);
    expect(services.groups.get("d")).toBe("identity");
    expect(project([])).toMatchObject({ items: [], all: true, heading: false });
    expect(flareMePage(menu, undefined, undefined, "en-US", { visible: [], hidden: [], pinnedIds: [] }).services).toBeNull();
  });

  it("takes the host's labels for built-ins and its record lines as a Map, never a service summary", () => {
    const page = flareMePage(
      { items: [{ kind: "builtin", id: "reports" }, { kind: "plugin", id: "plugin:w", title: "钱包", icon: "wallet" }] },
      { reports: "举报记录" },
      new Map([["reports", " 处理进度 "], ["plugin:w", "¥3.00"]]),
      "zh-CN",
    );
    expect(page.records).toEqual([{ key: "reports", label: "举报记录", icon: "plugin", detail: "处理进度" }]);
    expect(page.services?.items[0]?.detail).toBeUndefined();
  });

  it("draws the upgrade tag on a service row", () => {
    const row = flareMePage({ items: [{ kind: "plugin", id: "plugin:w", title: "钱包", icon: "wallet", upgrade: { minBuild: 4 } }] }, undefined, undefined, "zh-CN").services!.items[0]!;
    expect(mount(FlareSettingsRow, { props: { item: row } }).get("[data-settings-tag]").text()).toBe("需更新");
  });
});
