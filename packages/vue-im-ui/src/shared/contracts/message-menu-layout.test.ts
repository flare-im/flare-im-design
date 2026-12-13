import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { flareLayoutMessageMenu, type FlareMessageMenuLayout } from "./message-menu-layout";

/**
 * The shared message menu table (`spec/message-menu-layout-vectors.json`): the quick row, the neutral list and the
 * red section the long-press sheet and the pointer menu draw. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/message-menu-layout-vectors.json"), "utf8")) as {
  cases: { id: string; actions: string[]; expected: FlareMessageMenuLayout }[];
};

describe("flareLayoutMessageMenu", () => {
  it("reads every case of the table", () => {
    expect(table.cases.length).toBe(11);
  });
  it.each(table.cases)("$id", ({ actions, expected }) => {
    expect(flareLayoutMessageMenu(actions)).toEqual(expected);
  });
  it("lists a repeated host id once", () => {
    expect(flareLayoutMessageMenu(["plugin.a", "reply", "plugin.a"]).list).toEqual(["plugin.a"]);
  });
});
