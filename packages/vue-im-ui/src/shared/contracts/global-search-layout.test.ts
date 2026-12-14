import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { flareLayoutGlobalSearch, type FlareGlobalSearchKind, type FlareGlobalSearchLayout } from "./global-search-layout";

/**
 * The shared global search page table (`spec/global-search-layout-vectors.json`): which sections show, in which
 * order, and when the lookup row and the local-only note appear. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/global-search-layout-vectors.json"), "utf8")) as {
  sectionOrder: FlareGlobalSearchKind[];
  cases: { id: string; query: string; results: Partial<Record<FlareGlobalSearchKind, string[]>>; recentConversations: string[]; expected: FlareGlobalSearchLayout }[];
};

describe("flareLayoutGlobalSearch", () => {
  it("reads every case of the table", () => {
    expect(table.cases.length).toBe(5);
  });
  it.each(table.cases)("$id", ({ query, results, recentConversations, expected }) => {
    expect(flareLayoutGlobalSearch(query, results, recentConversations)).toEqual(expected);
  });
  it("keeps the table's section order", () => {
    const all = Object.fromEntries(table.sectionOrder.map((kind) => [kind, [kind]]));
    expect(flareLayoutGlobalSearch("q", all, []).sections.map((section) => section.kind)).toEqual(table.sectionOrder);
  });
});
