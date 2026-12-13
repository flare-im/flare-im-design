import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { FLARE_EMOJI_RECENT_MAX, flareRecordEmojiUse, flareVisibleRecentEmoji } from "./emoji-recent";

/**
 * The shared recently used emoji table (`spec/emoji-recent-vectors.json`): what one insertion stores and which stored
 * keys the panel draws. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/emoji-recent-vectors.json"), "utf8")) as {
  max: number;
  cases: { id: string; recent: string[]; key: string; expected: string[] }[];
  visibleCases: { id: string; recent: string[]; available: string[]; expected: string[] }[];
};

describe("emoji recent", () => {
  it("keeps the table's limit", () => {
    expect(FLARE_EMOJI_RECENT_MAX).toBe(table.max);
  });
  it.each(table.cases)("records $id", ({ recent, key, expected }) => {
    expect(flareRecordEmojiUse(recent, key)).toEqual(expected);
  });
  it.each(table.visibleCases)("shows $id", ({ recent, available, expected }) => {
    expect(flareVisibleRecentEmoji(recent, available)).toEqual(expected);
  });
});
