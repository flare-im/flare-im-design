import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { FLARE_RESTORE_SLOW_AFTER_MS, flareResolveRestoreScreen, type FlareRestoreScreen, type FlareRestoreState } from "./restore-screen";

/**
 * The shared restore screen table (`spec/restore-screen-vectors.json`): which page the real restore outcome draws, when
 * the waiting line turns slow, and that waiting never offers retry. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/restore-screen-vectors.json"), "utf8")) as {
  slowAfterMs: number;
  cases: { id: string; state: FlareRestoreState; elapsedMs: number; expected: FlareRestoreScreen }[];
};

describe("flareResolveRestoreScreen", () => {
  it("reads every case of the table", () => {
    expect(table.cases.length).toBe(7);
  });
  it("turns slow at the table's threshold", () => {
    expect(FLARE_RESTORE_SLOW_AFTER_MS).toBe(table.slowAfterMs);
  });
  it.each(table.cases)("$id", ({ state, elapsedMs, expected }) => {
    expect(flareResolveRestoreScreen(state, elapsedMs)).toEqual(expected);
  });
});
