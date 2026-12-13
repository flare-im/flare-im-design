import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { resolveFlareMessage } from "../i18n/messages";
import type { FlareConversationKind } from "./conversation";
import type { MessageStatusState } from "./message-lifecycle";
import {
  flareListSeparator,
  flareMessageAccessibilityLabel,
  flareMessageReadRingLabel,
  flareMessageReceiptLabel,
  flareMessageReceiptPresentation,
  type FlareMessageReadSummary,
} from "./message-receipt";

type Input = { conversationKind: FlareConversationKind; self: boolean; status: MessageStatusState; readSummary?: FlareMessageReadSummary };
type Copy = { zh: string; en: string };
const vectors = JSON.parse(readFileSync(resolve(__dirname, "../../../../../spec/message-receipt-vectors.json"), "utf8")) as {
  statuses: string[];
  marks: Array<Input & {
    id: string;
    expect: { mark: string | null; ring: null | { state: string; fraction: number; label: Copy; button: Copy } };
  }>;
  labels: Array<Input & { id: string; locale: string; sender: string; preview: string; time: string; expect: string }>;
};
const translator = (locale: "zh-CN" | "en-US") =>
  (key: string, params?: Record<string, string | number>) => resolveFlareMessage(locale, key, params);

describe("receipt marks (P5-4, P5-5)", () => {
  it("has five states and no delivered", () => {
    expect(vectors.statuses).toEqual(["pending", "sending", "sent", "read", "failed"]);
  });
  it.each(vectors.marks)("$id", (c) => {
    const got = flareMessageReceiptPresentation(c);
    expect(got.mark).toBe(c.expect.mark);
    if (!c.expect.ring) {
      expect(got.ring).toBeNull();
      return;
    }
    expect(got.ring).toMatchObject({ state: c.expect.ring.state });
    expect(got.ring!.fraction).toBeCloseTo(c.expect.ring.fraction);
    for (const [locale, want] of [["zh-CN", c.expect.ring], ["en-US", c.expect.ring]] as const) {
      const t = translator(locale);
      const lang = locale === "zh-CN" ? "zh" : "en";
      const label = flareMessageReadRingLabel(got.ring!, t);
      expect(label).toBe(want.label[lang]);
      expect(`${label}${flareListSeparator(locale)}${t("message.readRingOpen")}`).toBe(want.button[lang]);
    }
  });
});

describe("row accessible name vectors", () => {
  it.each(vectors.labels)("$id", (c) => {
    const t = translator(c.locale.startsWith("zh") ? "zh-CN" : "en-US");
    const status = c.self ? flareMessageReceiptLabel(flareMessageReceiptPresentation(c), t) : "";
    expect(flareMessageAccessibilityLabel([c.sender, c.preview, c.time, status], c.locale)).toBe(c.expect);
  });
});
