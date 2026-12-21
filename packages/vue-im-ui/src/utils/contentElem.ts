import { asRecord } from "./contentData";
import { buildUiTaggedMessageContent, messageContentTypeForUi } from "./messageContent";

export type MessageContentLike = {
  contentType?: string;
  data?: Record<string, unknown>;
  /** Reader-local preview of a custom card, separate from its renderer's payload. */
  summary?: string;
};

export type ContentElem = Record<string, unknown> & {
  contentType: string;
};

export function normalizeToContentElem(content?: MessageContentLike | null): ContentElem | null {
  if (!content?.contentType) return null;
  const rec = content as Record<string, unknown>;
  const data =
    rec.data && typeof rec.data === "object" && !Array.isArray(rec.data)
      ? (rec.data as Record<string, unknown>)
      : undefined;
  // `{ contentType, data: {...} }` shape (kit builders / mocks): expand the data bag.
  if (data) {
    try {
      return buildUiTaggedMessageContent({ contentType: content.contentType, data }) as ContentElem;
    } catch {
      return { contentType: messageContentTypeForUi(content.contentType), ...data } as ContentElem;
    }
  }
  // Flattened Rust-tagged Elem (`{ contentType, text, mentions, image, ... }`) — the shape the
  // some hosts emit. Pass it through so the view extractors (`textBodyFromContent`,
  // `pickNestedPayload`) find the root fields; the old code wrapped an empty `data` and dropped them.
  return { ...rec, contentType: messageContentTypeForUi(content.contentType) } as ContentElem;
}

export function pickNestedPayload(content: ContentElem, key: string): Record<string, unknown> {
  const nested = content[key];
  if (nested && typeof nested === "object" && !Array.isArray(nested)) {
    return asRecord(nested);
  }
  return {};
}

export function quotePayload(content: ContentElem): Record<string, unknown> {
  const nested = pickNestedPayload(content, "quote");
  return Object.keys(nested).length ? nested : content;
}

/**
 * Unwraps a single `quote` wrapper to its reply body (`currentContent`), never falling back to the
 * quoted preview or source message. Returns null when the reply body is absent or nested as another quote.
 */
export function messageCurrentContentElem(content?: MessageContentLike | null): ContentElem | null {
  const normalized = normalizeToContentElem(content);
  if (!normalized) return null;
  if (normalized.contentType !== "quote") return normalized;
  const rawCurrent = quotePayload(normalized).currentContent;
  if (!rawCurrent || typeof rawCurrent !== "object" || Array.isArray(rawCurrent)) return null;
  const current = normalizeToContentElem(rawCurrent as MessageContentLike);
  return current && current.contentType !== "quote" ? current : null;
}

/** Resolve images in the current message body, including a reply's currentContent. */
export function messageImageBody(content?: MessageContentLike): ContentElem | undefined {
  const body = messageCurrentContentElem(content);
  if (body?.contentType === "image" || body?.contentType === "image_group") return body;
}

export function messageExtraAsStrings(extra?: Record<string, unknown>): Record<string, string> {
  const out: Record<string, string> = {};
  if (!extra) return out;
  for (const [key, value] of Object.entries(extra)) {
    if (value == null) continue;
    out[key] = typeof value === "string" ? value : String(value);
  }
  return out;
}

export function textBodyFromContent(content: ContentElem, mode: "display" | "copy" = "display"): string {
  if (content.contentType !== "text") return "";
  const nested = pickNestedPayload(content, "text");
  const rootArgs = asRecord(content.args ?? content.a);
  const nestedArgs = asRecord(nested.args ?? nested.a);
  const fields = [
    content.text,
    content.body,
    content.plainText,
    content.t,
    rootArgs.text,
    rootArgs.t,
    nested.text,
    nested.body,
    nested.plainText,
    nested.t,
    nestedArgs.text,
    nestedArgs.t,
  ];
  if (mode === "copy") {
    // A literal body may itself be JSON. An explicit blank body cannot authorize
    // copying a different field from the envelope.
    const body = typeof nested.text === "string" ? nested.text : fields.find(value => typeof value === "string");
    return body?.trim() ? body : "";
  }
  for (const value of fields) {
    const text = decodedTextValue(value);
    if (text) return text;
  }
  return "";
}

function decodedTextValue(value: unknown): string {
  if (typeof value !== "string") return "";
  const trimmed = value.trim();
  if (!trimmed) return "";
  if (!trimmed.startsWith("{")) return trimmed;
  try {
    const parsed = asRecord(JSON.parse(trimmed));
    const args = asRecord(parsed.args ?? parsed.a);
    for (const candidate of [parsed.text, parsed.t, args.text, args.t]) {
      if (typeof candidate === "string" && candidate.trim()) return candidate.trim();
    }
  } catch {
    return trimmed;
  }
  return trimmed;
}
