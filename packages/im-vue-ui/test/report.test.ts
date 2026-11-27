import { describe, expect, it } from "vitest";
import { ReportReason } from "@flare-im/im-typescript-sdk";

import { REPORT_DESCRIPTION_MAX, REPORT_REASON_ITEMS, validateReportDraft } from "../src/composables/report";

describe("report draft validation", () => {
  it("requires a reason", () => {
    expect(validateReportDraft(null, "").ok).toBe(false);
    expect(validateReportDraft(ReportReason.spam, "").ok).toBe(true);
  });

  it("caps the description at the server limit", () => {
    expect(validateReportDraft(ReportReason.other, "x".repeat(REPORT_DESCRIPTION_MAX)).ok).toBe(true);
    expect(validateReportDraft(ReportReason.other, "x".repeat(REPORT_DESCRIPTION_MAX + 1)).ok).toBe(false);
  });

  it("lists every reason the server accepts, other last", () => {
    const values = REPORT_REASON_ITEMS.map((i) => i.value);
    expect(values).toEqual([
      ReportReason.spam, ReportReason.harassment, ReportReason.porn,
      ReportReason.fraud, ReportReason.illegal, ReportReason.other,
    ]);
  });
});
