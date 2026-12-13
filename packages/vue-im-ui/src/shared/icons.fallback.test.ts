import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";
import { flareIconNameOrFallback } from "./icons";

/** spec/icon-fallback-vectors.json, which the Flutter, SwiftUI and Compose kits read too. */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../spec/icon-fallback-vectors.json"), "utf8")) as {
  cases: { name: string; expect: string | null }[];
};

afterEach(() => vi.restoreAllMocks());

describe("flareIconNameOrFallback", () => {
  it.each(table.cases.map((v) => [JSON.stringify(v.name), v] as const))(
    "resolves %s as the shared vector says",
    (_name, v) => {
      vi.spyOn(console, "warn").mockImplementation(() => {});
      expect(flareIconNameOrFallback(v.name)).toBe(v.expect);
    },
  );

  it("warns once per unknown name in a development build", () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    flareIconNameOrFallback("never-a-glyph-name");
    flareIconNameOrFallback("never-a-glyph-name");
    expect(warn.mock.calls.filter(([text]) => String(text).includes("never-a-glyph-name"))).toHaveLength(1);
  });
});
