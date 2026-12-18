import { emojiPackLabel, formatPackKeysInPlainTextForPreview } from "./emojiPackI18n";
import { asRecord, readArray, readNumber, readString } from "./contentData";
import type { ContentElem, MessageContentLike } from "./contentElem";
import { normalizeToContentElem, pickNestedPayload, textBodyFromContent } from "./contentElem";
import { imageInfoIsMotion } from "./motionImage";
import { markdownToPlainText } from "./markdown";
import { currentFlareRuntimeLocale, resolveFlareMessage } from "../shared/i18n/messages";

export function getContentDecodedPreview(
  decoded: ContentElem | null | undefined,
  locale?: string,
  storedPreview?: string | null,
): string {
  if (!decoded) return "";
  const type = decoded.contentType;
  const root = asRecord(decoded);

  switch (type) {
    case "text":
      return formatPreviewText(textBodyFromContent(decoded), locale);
    case "rich_text":
    case "richText": {
      const richOuter = pickNestedPayload(decoded, "rich_text");
      const richNested = asRecord(richOuter.rich_text ?? richOuter.richText);
      const rich = Object.keys(richNested).length ? richNested : richOuter;
      const sourcePayload = asRecord(
        rich.sourcePayload
          ?? rich.source_payload
          ?? richOuter.sourcePayload
          ?? richOuter.source_payload
          ?? root.sourcePayload
          ?? root.source_payload,
      );
      const markdown = readString(sourcePayload, "markdown", "md");
      const title = readString(rich, "title") || readString(richOuter, "title") || readString(root, "title");
      const plain = readString(rich, "plainText", "plain_text", "text")
        || readString(richOuter, "plainText", "plain_text", "text")
        || readString(root, "plainText", "plain_text", "text");
      const richText = markdown || (title && plain ? `${title} ${plain}` : title || plain);
      return formatPreviewText(richText, locale) || resolveFlareMessage(locale, "preview.richText");
    }
    case "image": {
      const image = pickNestedPayload(decoded, "image");
      const payload = Object.keys(image).length ? image : root;
      if (imageInfoIsMotion(payload as { animated?: boolean; format?: number; mimeType?: string })) {
        return resolveFlareMessage(locale, "preview.gif");
      }
      return readString(payload, "description", "title") || resolveFlareMessage(locale, "preview.image");
    }
    case "video": {
      const video = pickNestedPayload(decoded, "video");
      const payload = Object.keys(video).length ? video : root;
      return readString(payload, "description", "caption", "title") || resolveFlareMessage(locale, "preview.video");
    }
    case "audio":
      return readString(pickNestedPayload(decoded, "audio"), "description", "title") || resolveFlareMessage(locale, "preview.audio");
    case "file": {
      const file = pickNestedPayload(decoded, "file");
      const name = readString(file, "fileName", "title");
      return name ? resolveFlareMessage(locale, "preview.fileNamed", { name }) : resolveFlareMessage(locale, "preview.file");
    }
    case "location": {
      const loc = pickNestedPayload(decoded, "location");
      const title = readString(loc, "title") || readString(root, "title");
      const address = readString(loc, "address") || readString(root, "address");
      return title || address ? resolveFlareMessage(locale, "preview.locationNamed", { label: title || address }) : resolveFlareMessage(locale, "preview.location");
    }
    case "card": {
      const card = pickNestedPayload(decoded, "card");
      const title = readString(card, "title") || readString(root, "title");
      const id = readString(card, "id");
      return title || id ? resolveFlareMessage(locale, "preview.cardNamed", { label: title || id }) : resolveFlareMessage(locale, "preview.card");
    }
    case "app_card":
      return readString(root, "title", "summary") || resolveFlareMessage(locale, "preview.card");
    case "sticker":
      return resolveFlareMessage(locale, "preview.sticker");
    case "emoji": {
      const emoji = pickNestedPayload(decoded, "emoji");
      const key = readString(emoji, "emoji", "key") || readString(root, "emoji", "key");
      return key ? emojiPackLabel(key, locale) : resolveFlareMessage(locale, "preview.emoji");
    }
    case "quote": {
      const quote = pickNestedPayload(decoded, "quote");
      const current = quote.currentContent as ContentElem | undefined;
      if (current) return getContentDecodedPreview(current, locale) || readString(quote, "quotedTextPreview");
      return readString(quote, "quotedTextPreview", "preview") || readString(root, "text", "body") || resolveFlareMessage(locale, "preview.quote");
    }
    case "link_card":
      return readString(pickNestedPayload(decoded, "link_card"), "title") || resolveFlareMessage(locale, "preview.link");
    case "forward": {
      const forward = pickNestedPayload(decoded, "forward");
      const items = readArray(forward, "items").length ? readArray(forward, "items") : readArray(root, "items");
      if (items.length > 1) return resolveFlareMessage(locale, "preview.forwardCount", { count: items.length });
      if (items.length === 1) {
        const first = asRecord(items[0]);
        return formatPreviewText(readString(first, "plainText", "text"), locale) || resolveFlareMessage(locale, "preview.forward");
      }
      return readString(forward, "title") || resolveFlareMessage(locale, "preview.forward");
    }
    case "thread":
      return readString(pickNestedPayload(decoded, "thread"), "threadTitle", "title") || resolveFlareMessage(locale, "preview.thread");
    case "mini_program":
      return readString(pickNestedPayload(decoded, "mini_program"), "title") || resolveFlareMessage(locale, "preview.miniProgram");
    case "image_group": {
      // An album says how many it carries; one with no images says only what it is, rather than
      // "[多图] 0 张" (the rule the three native kits implement, and the shared vector table).
      const images = readArray(pickNestedPayload(decoded, "image_group"), "images").length || readArray(root, "images").length;
      return images > 0
        ? resolveFlareMessage(locale, "preview.imageGroupCount", { count: images })
        : resolveFlareMessage(locale, "preview.imageGroup");
    }
    case "system":
    case "notification": {
      const fields = type === "system" ? ["body", "text"] : ["body", "text", "title"];
      return (type === "system" ? systemContentEventText(decoded, root, locale) : "")
        || readString(root, ...fields)
        || readString(pickNestedPayload(decoded, type), ...fields)
        || displayTextFromStoredPreview(storedPreview, locale)
        || resolveFlareMessage(locale, type === "system" ? "preview.system" : "preview.notification");
    }
    case "vote":
      return resolveFlareMessage(locale, "preview.vote");
    case "task":
      return readString(pickNestedPayload(decoded, "task"), "title") || resolveFlareMessage(locale, "preview.task");
    case "schedule":
      return readString(pickNestedPayload(decoded, "schedule"), "title") || resolveFlareMessage(locale, "preview.schedule");
    case "announcement":
      return readString(pickNestedPayload(decoded, "announcement"), "title", "body") || resolveFlareMessage(locale, "preview.announcement");
    case "custom":
      return displayTextFromStoredPreview(storedPreview, locale)
        || readString(pickNestedPayload(decoded, "custom"), "description", "text")
        || resolveFlareMessage(locale, "preview.custom");
    case "placeholder":
      switch (pickNestedPayload(decoded, "placeholder").reason ?? decoded.reason) {
        case "e2e_placeholder":
        case "e2e_ciphertext": return resolveFlareMessage(locale, "placeholderEncrypted");
        case "decrypt_failed": return resolveFlareMessage(locale, "placeholderDecryptFailed");
        case "external": return resolveFlareMessage(locale, "placeholderExternal");
        case "imported": return resolveFlareMessage(locale, "placeholderImported");
        case "migration": return resolveFlareMessage(locale, "placeholderMigration");
        case "unknown": return resolveFlareMessage(locale, "placeholderUnrecognizedMessage");
        case "fallback": return resolveFlareMessage(locale, "placeholderUnsupportedMessage");
        default: return resolveFlareMessage(locale, "preview.placeholder");
      }
    default:
      return "";
  }
}

type StoredPreviewPayload = {
  k?: unknown;
  a?: unknown;
};

export type MessagePreviewVisual =
  | { kind: "text"; text: string }
  | { kind: "emoji"; key: string; label: string }
  | { kind: "sticker"; label: string; packageId?: string; stickerId?: string; url?: string };

export interface StoredPreviewOptions {
  /** Product-owned system message catalog; generic previews stay in the Kit. */
  resolveSystemText?: (key: string, params: Record<string, string | number | boolean | null | undefined>, fallback: string) => string;
}

/**
 * The one line a stored preview token reads as (`spec/message-preview-vectors.json`, `stored`). Text that is
 * not a token is history from before the tokens and reads as it is; a token this kit does not know, or one
 * with no words where words are the whole message, reads as nothing rather than its raw JSON.
 */
export function displayTextFromStoredPreview(raw?: string | null, locale?: string, options?: StoredPreviewOptions): string {
  const text = raw?.trim() ?? "";
  if (!text) return "";
  const payload = parseStoredPreview(text);
  if (!payload) return formatPreviewText(text, locale);
  return formatPreviewText(storedPreviewPayloadText(payload, locale, options), locale).trim();
}

export function previewVisualFromStoredPreview(raw?: string | null, locale?: string): MessagePreviewVisual | null {
  const text = raw?.trim() ?? "";
  if (!text) return null;
  const payload = parseStoredPreview(text);
  if (!payload) return textPreview(text);
  return storedPreviewPayloadVisual(payload, locale);
}

export function previewVisualFromMessageContent(
  content?: MessageContentLike | ContentElem | null,
  locale?: string,
): MessagePreviewVisual | null {
  if (!content) return null;
  const elem = "data" in content ? normalizeToContentElem(content as MessageContentLike) : (content as ContentElem);
  const type = elem?.contentType;
  if (!type) return null;
  const root = asRecord(elem);
  if (type === "emoji") {
    const emoji = pickNestedPayload(elem, "emoji");
    const key = readString(emoji, "emoji", "key") || readString(root, "emoji", "key");
    if (!key) return { kind: "text", text: resolveFlareMessage(locale, "preview.emoji") };
    return { kind: "emoji", key, label: emojiPackLabel(key, locale) };
  }
  if (type === "sticker") {
    const sticker = pickNestedPayload(elem, "sticker");
    return {
      kind: "sticker",
      label: resolveFlareMessage(locale, "common.sticker"),
      stickerId: readString(sticker, "stickerId", "sticker_id", "id") || readString(root, "stickerId", "sticker_id", "id"),
      packageId: readString(sticker, "packageId", "package_id") || readString(root, "packageId", "package_id"),
      url: readString(sticker, "url") || readString(root, "url"),
    };
  }
  const text = customSummary(content) || getContentDecodedPreview(elem, locale).trim();
  return text ? { kind: "text", text } : null;
}

function parseStoredPreview(text: string): StoredPreviewPayload | null {
  if (!text.startsWith("{")) return null;
  try {
    const parsed = JSON.parse(text) as unknown;
    if (!parsed || typeof parsed !== "object") return null;
    const payload = parsed as StoredPreviewPayload;
    return typeof payload.k === "string" ? payload : null;
  } catch {
    return null;
  }
}

function storedPreviewPayloadText(payload: StoredPreviewPayload, locale?: string, options?: StoredPreviewOptions): string {
  const visual = storedPreviewPayloadVisual(payload, locale, options);
  if (visual?.kind === "emoji") return visual.label;
  if (visual?.kind === "sticker") return `[${visual.label}]`;
  if (visual?.kind === "text") return visual.text;
  return "";
}

function storedPreviewPayloadVisual(payload: StoredPreviewPayload, locale?: string, options?: StoredPreviewOptions): MessagePreviewVisual | null {
  const key = typeof payload.k === "string" ? payload.k : "";
  const args = asRecord(payload.a);
  switch (key) {
    case "im.preview.user_text":
      return textPreview(readString(args, "t"));
    case "im.preview.rich_text":
      return textPreview(joinText(readString(args, "title"), readString(args, "body"), readString(args, "markdown")) || resolveFlareMessage(locale, "preview.richText"));
    case "im.preview.file": {
      const name = readString(args, "n");
      return textPreview(name ? resolveFlareMessage(locale, "preview.fileNamed", { name }) : resolveFlareMessage(locale, "preview.file"));
    }
    case "im.preview.image":
      return textPreview(readBool(args, "m") ? resolveFlareMessage(locale, "preview.gif") : readString(args, "d") || resolveFlareMessage(locale, "preview.image"));
    case "im.preview.video":
      return textPreview(readString(args, "d") || resolveFlareMessage(locale, "preview.video"));
    case "im.preview.audio":
      return textPreview(readString(args, "d") || resolveFlareMessage(locale, "preview.audio"));
    case "im.preview.location":
      return textPreview(readString(args, "label") ? resolveFlareMessage(locale, "preview.locationNamed", { label: readString(args, "label") }) : resolveFlareMessage(locale, "preview.location"));
    case "im.preview.card":
      return textPreview(readString(args, "label") ? resolveFlareMessage(locale, "preview.cardNamed", { label: readString(args, "label") }) : resolveFlareMessage(locale, "preview.card"));
    case "im.preview.sticker":
      return {
        kind: "sticker",
        label: resolveFlareMessage(locale, "common.sticker"),
        stickerId: readString(args, "sid", "stickerId", "sticker_id", "id", "s"),
        packageId: readString(args, "pid", "packageId", "package_id"),
        url: readString(args, "u", "url"),
      };
    case "im.preview.emoji":
      return emojiPreviewVisual(args, locale);
    case "im.preview.quote":
      return textPreview(storedPreviewPayloadText(asRecord(args.inner) as StoredPreviewPayload, locale, options) || resolveFlareMessage(locale, "preview.quote"));
    case "im.preview.link":
      return textPreview(readString(args, "t") || resolveFlareMessage(locale, "preview.link"));
    case "im.preview.forward_empty":
      return textPreview(resolveFlareMessage(locale, "preview.forward"));
    case "im.preview.forward_many": {
      const count = readNumber(args, 0, "n");
      return textPreview(count > 0 ? resolveFlareMessage(locale, "preview.forwardCount", { count }) : resolveFlareMessage(locale, "preview.forward"));
    }
    case "im.preview.thread":
      return textPreview(readString(args, "t") || resolveFlareMessage(locale, "preview.thread"));
    case "im.preview.mini_program":
      return textPreview(readString(args, "t") || resolveFlareMessage(locale, "preview.miniProgram"));
    case "im.preview.image_group":
      return textPreview(resolveFlareMessage(locale, "preview.imageGroup"));
    case "im.preview.system":
      return textPreview(
        resolveProductSystemText(args, options)
          || readString(args, "fb", "t", "body", "title")
          || resolveSystemEventText(args, locale)
          || resolveFlareMessage(locale, "preview.system"),
      );
    case "im.preview.notification":
      return textPreview(
        resolveProductSystemText(args, options)
          || readString(args, "fb", "body", "title")
          || resolveSystemEventText(args, locale)
          || resolveFlareMessage(locale, "preview.notification"),
      );
    case "im.preview.vote":
      return textPreview(resolveFlareMessage(locale, "preview.vote"));
    case "im.preview.task":
      return textPreview(readString(args, "t") || resolveFlareMessage(locale, "preview.task"));
    case "im.preview.schedule":
      return textPreview(resolveFlareMessage(locale, "preview.schedule"));
    case "im.preview.announcement":
      return textPreview(readString(args, "t") || resolveFlareMessage(locale, "preview.announcement"));
    case "im.preview.custom":
      return textPreview(
        localizedPreview(args.pv, locale ?? currentFlareRuntimeLocale()) ||
          readString(args, "d") ||
          resolveFlareMessage(locale, "preview.custom"),
      );
    case "im.preview.placeholder":
      return textPreview(resolveFlareMessage(locale, "preview.placeholder"));
    case "im.preview.unknown":
      return textPreview(resolveFlareMessage(locale, "preview.unknown"));
    default:
      return null;
  }
}

/**
 * A plugin card's line in the reader's language (`pv`, written by Core per language tag of the card's
 * document, `""` for its declared text): the exact tag, else the same language, else the declared text.
 */
function localizedPreview(texts: unknown, locale: string): string {
  const lines = asRecord(texts);
  const language = (tag: string) => tag.trim().toLowerCase().replace(/_/g, "-").split("-")[0];
  const tag = locale.trim().toLowerCase().replace(/_/g, "-");
  const keys = Object.keys(lines);
  const key =
    keys.find((k) => k.toLowerCase().replace(/_/g, "-") === tag) ??
    keys.find((k) => k !== "" && language(k) === language(tag)) ??
    keys.find((k) => k === "");
  return key === undefined ? "" : readString(lines, key);
}

function textPreview(text: string): MessagePreviewVisual | null {
  const t = markdownToPlainText(text).trim();
  return t ? { kind: "text", text: t } : null;
}

/**
 * Localize an IM system/notification event whose stored preview token has no `fb` string, by
 * mapping its event key (`ek`, e.g. `group.member_kicked`) to `systemEvent.<ek>` in the i18n catalog.
 * Returns "" when the event is unknown so callers fall back to the generic system/notification label
 * instead of leaking the raw internal key.
 */
function resolveProductSystemText(args: Record<string, unknown>, options?: StoredPreviewOptions): string {
  const key = readString(args, "ik", "ek");
  if (!key || !options?.resolveSystemText) return "";
  const params: Record<string, string | number | boolean | null | undefined> = {};
  for (const [name, value] of Object.entries(asRecord(args.p))) {
    if (value == null || typeof value === "string" || typeof value === "number" || typeof value === "boolean") params[name] = value;
  }
  return options.resolveSystemText(key, params, readString(args, "fb", "t", "body", "title"));
}

/**
 * The kit's label for a system line's event key (`ek`, the `SystemContent.event_kind` the IM Server writes), or
 * "" for a key it does not name. An event whose parameters carry a name (`p.display_name`, else `p.name`) reads its
 * `systemEventNamed.<ek>` label when it has one.
 */
function resolveSystemEventText(args: Record<string, unknown>, locale?: string): string {
  const ek = readString(args, "ek").trim();
  if (!ek) return "";
  const name = readString(asRecord(args.p), "display_name", "name").trim();
  if (name) {
    const namedKey = `systemEventNamed.${ek}`;
    const named = resolveFlareMessage(locale, namedKey, { name });
    if (named !== namedKey) return named;
  }
  const key = `systemEvent.${ek}`;
  const resolved = resolveFlareMessage(locale, key);
  return resolved === key ? "" : resolved;
}

/**
 * Kinds whose stored line carries a parameter the kit's words lack: the server writes 群聊「{{name}}」已创建,
 * 群聊「{{name}}」已被解散 and {{new_owner_id}} 已成为新群主. Their stored line stays.
 */
const STORED_TEXT_KINDS = new Set(["group.created", "group.dissolved", "group.owner_transferred"]);

/**
 * A system content's line in the reader's language: the kit's words for its `eventKind` when they say all the stored
 * line says, or "" so the server's stored line (written in the server's language) is shown instead.
 */
function systemContentEventText(decoded: ContentElem, root: Record<string, unknown>, locale?: string): string {
  const system = pickNestedPayload(decoded, "system");
  const ek = readString(system, "eventKind", "event_kind") || readString(root, "eventKind", "event_kind");
  if (STORED_TEXT_KINDS.has(ek)) return "";
  const p = asRecord(system.data ?? root.data);
  // A profile change reads in the kit's words only as a rename to the name it carries.
  if (ek === "group.profile_updated" && !readString(p, "display_name", "name").trim()) return "";
  return resolveSystemEventText({ ek, p }, locale);
}

function readBool(record: Record<string, unknown>, key: string): boolean {
  return record[key] === true;
}

function joinText(...values: string[]): string {
  return values.map((value) => value.trim()).filter(Boolean).join(" ");
}

function formatPreviewText(text: string, locale?: string): string {
  return formatPackKeysInPlainTextForPreview(markdownToPlainText(text), locale);
}

function customSummary(content?: MessageContentLike | null): string {
  return content?.contentType === "custom" ? readString(content, "summary") : "";
}

export function previewTextFromMessageContent(
  content?: MessageContentLike | null,
  locale?: string,
  storedPreview?: string | null,
): string {
  if (!content) return "";
  return customSummary(content) || getContentDecodedPreview(normalizeToContentElem(content), locale, storedPreview);
}

export function hasRenderableMessageContent(content?: MessageContentLike | null): boolean {
  if (!content) return false;
  return previewTextFromMessageContent(content).trim().length > 0;
}

export type MessageTextSource = {
  serverId: string;
  clientMsgId: string;
  content?: MessageContentLike | null;
  lastMessagePreview?: string;
};

/** Plain-text extraction for copy/reply preview with no host runtime dependency. */
export function getMessageText(message: MessageTextSource): string {
  if (message.content?.contentType === "placeholder") return previewTextFromMessageContent(message.content);
  const summary = customSummary(message.content);
  if (summary) return summary;
  const data = (message.content as { data?: Record<string, unknown> } | undefined)?.data ?? {};
  const text = data.text ?? data.emoji ?? data.title ?? data.description;
  if (typeof text === "string" && text.trim()) return formatPreviewText(text);
  const preview = previewTextFromMessageContent(message.content);
  if (preview.trim()) return preview;
  const storedPreview = displayTextFromStoredPreview(message.lastMessagePreview);
  if (storedPreview) return storedPreview;
  // Nothing readable: an id is not text, so copy and previews get nothing rather than it.
  return "";
}

function emojiPreviewVisual(
  args: Record<string, unknown>,
  locale?: string,
): Extract<MessagePreviewVisual, { kind: "text" | "emoji" }> {
  const key = readString(args, "e", "emoji", "key");
  if (!key) return { kind: "text", text: resolveFlareMessage(locale, "preview.emoji") };
  return { kind: "emoji", key, label: emojiPackLabel(key, locale) };
}
