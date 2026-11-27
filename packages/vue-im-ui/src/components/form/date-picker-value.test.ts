import { describe, expect, it } from "vitest";
import { displayParts, formatParts, partsOf, rangeOf } from "./date-picker-value";

describe("date picker values", () => {
  it("reads a day, a day with time and a timestamp", () => {
    expect(partsOf("2026-12-04")).toEqual({ day: "2026-12-04", time: "00:00" });
    expect(partsOf("2026-12-04 09:30")).toEqual({ day: "2026-12-04", time: "09:30" });
    const ms = new Date("2026-12-04T09:30:00").getTime();
    expect(partsOf(ms)).toEqual({ day: "2026-12-04", time: "09:30" });
    expect(partsOf("")).toBeNull();
    expect(partsOf(null)).toBeNull();
  });

  it("writes the value in the asked shape", () => {
    const parts = { day: "2026-12-04", time: "09:30" };
    expect(formatParts(parts, "date", "string")).toBe("2026-12-04");
    expect(formatParts(parts, "datetime", "string")).toBe("2026-12-04 09:30");
    expect(formatParts(parts, "date", "timestamp")).toBe(new Date("2026-12-04T00:00:00").getTime());
    expect(formatParts(parts, "datetime", "timestamp")).toBe(new Date("2026-12-04T09:30:00").getTime());
    expect(displayParts(parts, "datetime")).toBe("2026-12-04 09:30");
  });

  it("reads both ends of a range and treats anything else as empty", () => {
    expect(rangeOf(["2026-12-01", "2026-12-04"], true).map((p) => p?.day)).toEqual(["2026-12-01", "2026-12-04"]);
    expect(rangeOf(null, true)).toEqual([null, null]);
    expect(rangeOf("2026-12-01", false).map((p) => p?.day)).toEqual(["2026-12-01"]);
  });
});
