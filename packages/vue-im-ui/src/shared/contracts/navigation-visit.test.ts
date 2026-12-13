import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { resolveNavigationVisit } from "./application";

/**
 * The shared root visit table (`spec/navigation-visit-vectors.json`): which root shows and which roots stay
 * kept when the navigation items change. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/navigation-visit-vectors.json"), "utf8")) as {
  cases: { id: string; items: string[]; active: string; visited: string[]; expected: { active: string; visited: string[] } }[];
};

describe("resolveNavigationVisit", () => {
  it.each(table.cases)("$id", ({ items, active, visited, expected }) => {
    expect(resolveNavigationVisit(items, active, visited)).toEqual(expected);
  });
});
