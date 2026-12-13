import { describe, expect, it } from "vitest";
import { nextComposerActionTile } from "./actionPanelKeyboard";

// Four columns; tile 1 is disabled and tiles 6–7 are loading squares.
const enabled = [true, false, true, true, true, true, false, false];

describe("nextComposerActionTile (P6-5)", () => {
  it("moves in reading order, skipping tiles that cannot be used", () => {
    expect(nextComposerActionTile(enabled, 4, 0, "ArrowRight")).toBe(2);
    expect(nextComposerActionTile(enabled, 4, 2, "ArrowLeft")).toBe(0);
    expect(nextComposerActionTile(enabled, 4, 5, "ArrowRight")).toBe(5);
  });
  it("keeps the column for up and down and stays at the edge", () => {
    expect(nextComposerActionTile(enabled, 4, 0, "ArrowDown")).toBe(4);
    expect(nextComposerActionTile(enabled, 4, 5, "ArrowUp")).toBe(5);
    expect(nextComposerActionTile(enabled, 4, 2, "ArrowDown")).toBe(2);
    expect(nextComposerActionTile(enabled, 4, 4, "ArrowUp")).toBe(0);
  });
  it("mirrors left and right for right-to-left text and ignores other keys", () => {
    expect(nextComposerActionTile(enabled, 4, 0, "ArrowLeft", true)).toBe(2);
    expect(nextComposerActionTile(enabled, 4, 2, "Enter")).toBe(2);
  });
});
