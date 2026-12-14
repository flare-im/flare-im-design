import { asRecord } from "./contentData";
import { normalizeToContentElem, type MessageContentLike } from "./contentElem";

export interface FlareRichEditSource {
  format: "markdown" | "html";
  text: string;
  docJson?: string;
  title?: string;
  version?: number;
}

/** Only the author's original source can round-trip through a text field. */
export function flareRichEditSource(content?: MessageContentLike | null): FlareRichEditSource | undefined {
  const row = normalizeToContentElem(content);
  if (row?.contentType !== "rich_text") return;
  const payload = asRecord(row.sourcePayload);
  let format = row.inputFormat;
  if (format == null && ("markdown" in payload) !== ("html" in payload)) {
    format = "markdown" in payload ? "markdown" : "html";
  }
  if (format !== "markdown" && format !== "html") return;
  const text = payload[format];
  const { docJson, title, inputFormatVersion: version } = row;
  if (typeof text !== "string" || !text.trim()) return;
  if (docJson != null && typeof docJson !== "string") return;
  if (title != null && typeof title !== "string") return;
  if (version != null && (typeof version !== "number" || !Number.isInteger(version))) return;
  return { format, text, docJson: docJson ?? undefined, title: title ?? undefined, version: version ?? undefined };
}
