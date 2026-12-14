import { describe, expect, it } from "vitest";
import { isSafeExternalUrl, linkMismatch, safeExternalUrl, safeNavigationHref } from "./url-safety";

// DoD 32 — the vector table of spec/security-boundary.json. Message content is
// written by other people; every one of these is something an attacker can put
// in a message.
const hostile = [
  ["javascript.plain", "javascript:alert(1)"],
  ["javascript.uppercase", "JaVaScRiPt:alert(1)"],
  ["javascript.leadingSpace", "   javascript:alert(1)"],
  ["javascript.embeddedTab", "java\tscript:alert(1)"],
  ["javascript.embeddedNewline", "java\nscript:alert(1)"],
  ["data.html", "data:text/html,<script>alert(1)</script>"],
  ["data.base64", "data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg=="],
  ["vbscript", "vbscript:msgbox(1)"],
  ["file", "file:///etc/passwd"],
  ["blob", "blob:https://evil.example/9b2d"],
  ["about", "about:blank"],
  ["empty", ""],
  ["whitespace", "   "],
  ["notAUrl", "just some text"],
] as const;

const allowed = [
  ["http", "http://example.com/path?q=1"],
  ["https", "https://example.com/path#anchor"],
  ["schemeless", "example.com/path"],
  ["schemelessWithPort", "example.com:8443/path"],
] as const;

describe("safeExternalUrl", () => {
  it.each(hostile)("refuses %s", (_id, input) => {
    expect(safeExternalUrl(input)).toBeNull();
    expect(isSafeExternalUrl(input)).toBe(false);
  });

  it.each(allowed)("allows %s", (_id, input) => {
    expect(isSafeExternalUrl(input)).toBe(true);
  });

  it("reads a scheme-less string as https, and never rescues one that has a scheme", () => {
    expect(safeExternalUrl("example.com")).toBe("https://example.com/");
    // The rescue must not turn a hostile scheme into a host name.
    expect(safeExternalUrl("javascript:alert(1)")).toBeNull();
  });

  it("refuses a nullish or non-string value without throwing", () => {
    expect(safeExternalUrl(null)).toBeNull();
    expect(safeExternalUrl(undefined)).toBeNull();
    expect(safeExternalUrl(42 as unknown as string)).toBeNull();
  });
});

describe("message link labels", () => {
  const url = safeExternalUrl("https://user:password@notes.example.com/path?secret=1");
  it("treats file and framework names as text unless they are explicit URLs", () => {
    for (const suffix of "c cpp dart go h java js json jsx kt md mjs py rb rs sh swift ts tsx txt yaml yml".split(" ")) {
      expect(linkMismatch(url, `Read file.${suffix.toUpperCase()}`)).toBeNull();
      expect(linkMismatch(url, `https://file.${suffix}`)).toEqual({ source: `file.${suffix}`, destination: "notes.example.com" });
    }
    expect(linkMismatch(url, "Node.js · README.md · main.rs · pubspec.yaml")).toBeNull();
    expect(linkMismatch(url, "Node.js · paypal.com")?.source).toBe("paypal.com");
  });

  it("recognizes hosts within captions and keeps paths, secrets and credentials out of warnings", () => {
    expect(linkMismatch(url, "版本 v1.2 · HTTPS://NOTES.EXAMPLE.COM.:443/")).toBeNull();
    expect(linkMismatch(url, "Version 1.2, release 2.0.1")).toBeNull();
    expect(linkMismatch(url, "Ann <ann@mail.example.com>")).toBeNull();
    expect(linkMismatch(url, "Hiking · notes.example.com:9443/details")).toEqual({
      source: "notes.example.com:9443", destination: "notes.example.com",
    });
    expect(linkMismatch(url, "来源：（gifts.invalid）")?.source).toBe("gifts.invalid");
    expect(linkMismatch(url, "https://me:private@other.test:8443/a?k=v")?.source).toBe("other.test:8443");
  });

  it("allows subdomains on either side and does not mistake a lookalike for the same host", () => {
    expect(linkMismatch(url, "example.com")).toBeNull();
    expect(linkMismatch("https://example.com/", "www.example.com")).toBeNull();
    expect(linkMismatch("https://example.com.other.test/", "example.com")?.destination).toBe("example.com.other.test");
    expect(linkMismatch(url, "notexample.com")).not.toBeNull();
  });
});

describe("safeNavigationHref", () => {
  it("keeps the app's own paths, hash routes and queries as written", () => {
    for (const href of ["/apps/a1/users", "/", "#/users", "?tab=2", "https://console.example.com/apps"]) {
      expect(safeNavigationHref(href)).toBe(href);
    }
    expect(safeNavigationHref("  /apps/a1/users  ")).toBe("/apps/a1/users");
  });

  it("refuses every hostile vector, a scheme-relative escape and a bare word", () => {
    for (const [, input] of hostile) expect(safeNavigationHref(input)).toBeNull();
    for (const input of ["//evil.example/x", "/\\evil.example", "/a\tb", "users", "example.com/path", "mailto:a@b.c", undefined, null]) {
      expect(safeNavigationHref(input as string | null | undefined)).toBeNull();
    }
  });
});
