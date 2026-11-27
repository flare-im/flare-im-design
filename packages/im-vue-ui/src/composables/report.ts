/**
 * 举报表单的理由清单与校验：与服务端 `validate_report` 同口径（描述 ≤ 1000 字、理由必选），
 * 客户端先拦一道只是为了不让用户点了提交才知道。
 */
import { ReportReason } from "@flare-im/im-typescript-sdk";

export const REPORT_DESCRIPTION_MAX = 1000;

export const REPORT_REASON_ITEMS: ReadonlyArray<{ value: ReportReason; label: string }> = [
  { value: ReportReason.spam, label: "垃圾广告" },
  { value: ReportReason.harassment, label: "骚扰辱骂" },
  { value: ReportReason.porn, label: "色情低俗" },
  { value: ReportReason.fraud, label: "诈骗" },
  { value: ReportReason.illegal, label: "违法违规" },
  { value: ReportReason.other, label: "其他" },
];

export function validateReportDraft(
  reason: ReportReason | null,
  description: string,
): { ok: boolean; message: string } {
  if (reason === null) return { ok: false, message: "请选择举报原因" };
  if (description.length > REPORT_DESCRIPTION_MAX) {
    return { ok: false, message: `补充说明最多 ${REPORT_DESCRIPTION_MAX} 字` };
  }
  return { ok: true, message: "" };
}
