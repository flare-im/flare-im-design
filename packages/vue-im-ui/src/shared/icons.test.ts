import { describe, expect, it } from "vitest";
import { flareIconNames, flareIcons, flareTileTone, type FlareIconName } from "./icons";

describe("semantic icon registry", () => {
  it("holds the 135-name contract shared by the four kits", () => {
    expect(flareIconNames).toHaveLength(135);
    for (const name of ["recall", "unpin", "merge-forward", "multi-select", "read", "mark-unread", "clear-history", "end-call", "remove-member", "transfer-owner", "silence", "report", "mini-app"] as FlareIconName[]) {
      expect(flareIconNames).toContain(name);
    }
    expect(flareIconNames).not.toContain("heart-filled" as FlareIconName);
    expect(flareIconNames).not.toContain("bookmark" as FlareIconName);
    expect(flareIconNames.slice(100, 114)).toEqual(["pin-self", "diagnostics", "card", "id", "join-request", "storage", "red-packet", "plugin", "locate", "wallet", "scan", "flashlight", "chart", "gift"]);
  });

  it("has the generic plugin glyph, a line puzzle piece", () => {
    expect(flareIconNames[107]).toBe("plugin");
    expect((flareIcons.plugin as { displayName?: string }).displayName).toBe("Puzzle");
  });

  it("has the picker's locate key, a crosshair unlike the location pin", () => {
    expect(flareIconNames[108]).toBe("locate");
    expect((flareIcons.locate as { displayName?: string }).displayName).toBe("LocateFixed");
    expect(flareIcons.locate).not.toBe(flareIcons.location);
  });

  it("extends the stable wallet position with scanner controls", () => {
    expect(flareIconNames[109]).toBe("wallet");
    expect(flareIconNames.slice(110, 112)).toEqual(["scan", "flashlight"]);
    expect((flareIcons.wallet as { displayName?: string }).displayName).toBe("Wallet");
  });

  it("places the chart and gift glyphs before the prototype additions", () => {
    expect(flareIconNames.slice(112, 114)).toEqual(["chart", "gift"]);
    expect((flareIcons.chart as { displayName?: string }).displayName).toBe("ChartColumn");
    expect((flareIcons.gift as { displayName?: string }).displayName).toBe("Gift");
  });

  it("ends with the prototype-fidelity names", () => {
    expect(flareIconNames.slice(114)).toEqual(["images", "key", "sliders", "help", "tags", "compose", "cloud-off", "message-circle-plus", "globe", "flag", "user-round", "smile", "list-filter", "pencil-line", "layers", "list-tree", "calendar-check", "circle", "sun", "receipt", "waveform"]);
    const glyph = (name: FlareIconName) => (flareIcons[name] as { displayName?: string }).displayName;
    expect(glyph("help")).toBe("CircleQuestionMark");
    expect(glyph("lock")).toBe("LockKeyhole");
    expect(glyph("person")).toBe("UserRound");
    expect(glyph("pin")).toBe("PinSlanted");
  });

  it("draws what the Flutter kit draws for mark, report, reaction and pin", () => {
    const glyph = (name: FlareIconName) => (flareIcons[name] as { displayName?: string }).displayName;
    expect(glyph("mark")).toBe("BookmarkPlus");
    expect(glyph("report")).toBe("Flag");
    // 我的举报 (my report records) sits right after the report action, with its own octagon glyph.
    expect(flareIconNames[flareIconNames.indexOf("report") + 1]).toBe("reports");
    expect(glyph("reports")).toBe("OctagonAlert");
    expect(glyph("reaction")).toBe("FaceSlightlySmiling");
    expect(glyph("pin")).toBe("PinSlanted");
  });

  it("draws the kit's own red packet glyph, which no icon library has", () => {
    expect(flareIcons["red-packet"]).toBeDefined();
    expect(flareIcons["red-packet"]).not.toBe(flareIcons.card);
    expect((flareIcons["red-packet"] as { displayName?: string }).displayName).toBe("RedPacket");
  });

  it("names are kebab-case", () => {
    for (const name of flareIconNames) expect(name).toMatch(/^[a-z]+(-[a-z]+)*$/);
  });

  it("gives actions that must look different their own glyphs", () => {
    const distinct: Array<[FlareIconName, FlareIconName]> = [
      ["recall", "reply"],
      ["unpin", "pin"],
      ["clear-history", "delete"],
      ["end-call", "phone"],
      ["remove-member", "logout"],
      ["transfer-owner", "star"],
      ["silence", "mute"],
      ["error", "close"],
      ["read", "check"],
      ["group", "people"],
      ["mark-unread", "notification"],
      ["screen-share", "devices"],
      ["language", "translate"],
      // Each concept below was drawn under the second name, which means something else.
      ["pin-self", "pin"],
      ["card", "person"],
      ["id", "info"],
      ["id", "tag"],
      ["join-request", "person"],
      ["join-request", "notification"],
      ["storage", "folder"],
      ["diagnostics", "info"],
    ];
    // Two shim exports can draw one Lucide glyph (ArrowUndoOutline and ReturnUpBackOutline both draw Reply), so the
    // comparison is of the glyph drawn, not of the component.
    const glyph = (name: FlareIconName) => (flareIcons[name] as unknown as { displayName: string }).displayName;
    for (const [a, b] of distinct) expect(glyph(a), `${a} vs ${b}`).not.toBe(glyph(b));
  });

  it("tints the ＋ panel's task tile (check) blue like the prototype, and an unlisted name violet", () => {
    expect(flareTileTone("check")).toBe("blue");
    expect(flareTileTone("poll")).toBe("blue");
    expect(flareTileTone("star")).toBe("violet");
  });
});
