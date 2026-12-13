import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { flareFilterConversations, type FlareConversationFilterId } from "./conversation";

/**
 * The shared list filter table (`spec/conversation-filter-vectors.json`): which rows a filter keeps, and the opened
 * row it keeps until the person moves on. The Flutter, SwiftUI and Compose kits run the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/conversation-filter-vectors.json"), "utf8")) as {
  rows: { id: string; unreadCount: number; mentioned: boolean; muted: boolean }[];
  cases: { id: string; filter: FlareConversationFilterId; retainedId: string | null; expected: string[] }[];
};

describe("flareFilterConversations", () => {
  it.each(table.cases)("$id", ({ filter, retainedId, expected }) => {
    const rows = table.rows.map(({ muted, ...row }) => ({ ...row, isMuted: muted }));
    expect(flareFilterConversations(rows, filter, retainedId).map((row) => row.id)).toEqual(expected);
  });
});
