/** 唯一句柄校验（与 Rust 核 validate_username 规则一致）。 */
import { describe, expect, it } from "vitest";
import {
  formatHandle,
  normalizeUsername,
  validateUsername,
} from "../src/composables/username";

describe("username validation", () => {
  it("normalizes @ prefix and case", () => {
    expect(normalizeUsername("  @Alice_01 ")).toBe("alice_01");
  });

  it("accepts valid handles", () => {
    const v = validateUsername("Alice_01");
    expect(v.ok).toBe(true);
    expect(v.normalized).toBe("alice_01");
  });

  it("rejects too short / too long", () => {
    expect(validateUsername("ab").ok).toBe(false);
    expect(validateUsername("a".repeat(33)).ok).toBe(false);
  });

  it("rejects non-letter first char", () => {
    expect(validateUsername("1abc").ok).toBe(false);
    expect(validateUsername("_abc").ok).toBe(false);
  });

  it("rejects illegal chars", () => {
    expect(validateUsername("al ice").ok).toBe(false);
    expect(validateUsername("al-ice").ok).toBe(false);
    expect(validateUsername("al.ice").ok).toBe(false);
  });

  it("formats handle with @ / empty", () => {
    expect(formatHandle("alice")).toBe("@alice");
    expect(formatHandle("")).toBe("");
    expect(formatHandle(null)).toBe("");
  });
});
