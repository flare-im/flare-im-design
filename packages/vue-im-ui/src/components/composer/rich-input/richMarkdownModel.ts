/**
 * The rich Markdown input's pure model: Markdown tokens to segments, segments to editor DOM, and
 * editor DOM back to Markdown. Nothing here holds editor state.
 */
import { normalizeMarkdownText } from "../../../utils/markdown";
import {
  hasEmojiPackAssetKey,
  resolveEmojiPackPreviewUrlByKey,
} from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import { freezeStickerToStaticDataUrl } from "../FrozenStickerThumb/freezeStickerFrame";
import type { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";

export const ZERO_WIDTH_SPACE = "\u200B";

export type InlineMark = "bold" | "strike" | "italic" | "underline" | "code";
export type RichBlockKind = "ordered" | "bullet" | "quote" | "codeBlock" | "divider";
export type RichTokenKind = InlineMark | RichBlockKind | "link" | "image" | "emoji";
export type RichMarkdownFormatKey =
  | InlineMark
  | "ordered"
  | "bullet"
  | "quote"
  | "link"
  | "image"
  | "codeBlock"
  | "divider";
export type RichHeadingLevel = 1 | 2 | 3 | 4 | 5 | 6;
export type RichMarkdownFormatState = {
  inline: Record<InlineMark, boolean>;
  headingLevel: RichHeadingLevel | null;
};

export type RichSegment =
  | { kind: "text"; text: string }
  | { kind: "styled"; token: string; label: string; marks: InlineMark[] }
  | { kind: "heading"; token: string; label: string; level: RichHeadingLevel; marks: InlineMark[] }
  | { kind: RichTokenKind; token: string; label: string; meta?: string };

/** Markdown parsing reads the preview switch and names placeholder labels in the viewer's language. */
export type RichParseOptions = { preview: boolean; t: ReturnType<typeof useFlareI18nOptional>["t"] };

export const TOKEN_RE = /(\[!\[[^\]\n]*\]\([^)]+\)\]\([^)]+\)|!\[[^\]\n]*\]\([^)]+\)|\[[^\]\n]+\]\([^)]+\)|\*\*\*[^*\n]+?\*\*\*|\*\*[\s\S]+?\*\*|~~[\s\S]+?~~|<u>[\s\S]+?<\/u>|`[^`\n]+?`|\*[^*\n]+?\*|\[[a-z][a-z0-9_]*\])/gi;
export const INLINE_MARKS: InlineMark[] = ["bold", "italic", "strike", "underline", "code"];
export const INLINE_MARK_SET = new Set<InlineMark>(INLINE_MARKS);

export function isInlineMark(value: string): value is InlineMark {
  return INLINE_MARK_SET.has(value as InlineMark);
}

export function sortedMarks(marks: Iterable<InlineMark>): InlineMark[] {
  const set = new Set(marks);
  return INLINE_MARKS.filter((mark) => set.has(mark));
}

export function marksEqual(a: readonly InlineMark[], b: readonly InlineMark[]): boolean {
  if (a.length !== b.length) return false;
  return a.every((mark, index) => mark === b[index]);
}

export function wrapMarkdownWithMarks(text: string, marks: readonly InlineMark[]): string {
  const normalized = sortedMarks(marks);
  const leading = /^\s*/.exec(text)?.[0] ?? "";
  const trailing = /\s*$/.exec(text)?.[0] ?? "";
  const bodyEnd = text.length - trailing.length;
  const body = text.slice(leading.length, bodyEnd);
  if (!body) return text;
  let out = body;
  if (normalized.includes("code")) out = `\`${out}\``;
  if (normalized.includes("italic") && normalized.includes("bold")) {
    out = `***${out}***`;
  } else {
    if (normalized.includes("italic")) out = `*${out}*`;
    if (normalized.includes("bold")) out = `**${out}**`;
  }
  if (normalized.includes("underline")) out = `<u>${out}</u>`;
  if (normalized.includes("strike")) out = `~~${out}~~`;
  return `${leading}${out}${trailing}`;
}

export function parseStyledToken(token: string): { label: string; marks: InlineMark[] } | null {
  let source = token;
  const marks: InlineMark[] = [];
  let changed = true;
  while (changed) {
    changed = false;
    if (/^\*\*\*[\s\S]+?\*\*\*$/.test(source)) {
      marks.push("bold", "italic");
      source = source.slice(3, -3);
      changed = true;
    } else if (/^\*\*[\s\S]+?\*\*$/.test(source)) {
      marks.push("bold");
      source = source.slice(2, -2);
      changed = true;
    } else if (/^~~[\s\S]+?~~$/.test(source)) {
      marks.push("strike");
      source = source.slice(2, -2);
      changed = true;
    } else if (/^<u>[\s\S]+?<\/u>$/i.test(source)) {
      marks.push("underline");
      source = source.replace(/^<u>/i, "").replace(/<\/u>$/i, "");
      changed = true;
    } else if (/^`[^`\n]+?`$/.test(source)) {
      marks.push("code");
      source = source.slice(1, -1);
      changed = true;
    } else if (/^\*[^*\n]+?\*$/.test(source)) {
      marks.push("italic");
      source = source.slice(1, -1);
      changed = true;
    }
  }
  const normalized = sortedMarks(marks);
  return normalized.length ? { label: source, marks: normalized } : null;
}

export function parseToken(token: string, options: RichParseOptions): RichSegment | null {
  const emojiMatch = /^\[([a-z][a-z0-9_]*)\]$/.exec(token);
  if (emojiMatch && hasEmojiPackAssetKey(emojiMatch[1])) {
    return {
      kind: "emoji",
      token,
      label: emojiMatch[1],
    };
  }

  if (!options.preview) return null;

  const linkedImageMatch = /^\[!\[([^\]\n]*)\]\(([^)]+)\)\]\(([^)]+)\)$/.exec(token);
  if (linkedImageMatch) {
    return {
      kind: "image",
      token,
      label: linkedImageMatch[1]?.trim() || options.t("composer.formatImage"),
      meta: linkedImageMatch[3]?.trim() || linkedImageMatch[2]?.trim(),
    };
  }

  const imageMatch = /^!\[([^\]\n]*)\]\(([^)]+)\)$/.exec(token);
  if (imageMatch) {
    return {
      kind: "image",
      token,
      label: imageMatch[1]?.trim() || options.t("composer.formatImage"),
      meta: imageMatch[2]?.trim(),
    };
  }

  const linkMatch = /^\[([^\]\n]+)\]\(([^)]+)\)$/.exec(token);
  if (linkMatch) {
    return {
      kind: "link",
      token,
      label: linkMatch[1]?.trim() || options.t("composer.formatLink"),
      meta: linkMatch[2]?.trim(),
    };
  }

  const styled = parseStyledToken(token);
  if (styled) {
    return { kind: "styled", token, label: styled.label, marks: styled.marks };
  }

  return null;
}

export function parseRichTextLine(source: string, options: RichParseOptions): RichSegment[] {
  const out: RichSegment[] = [];
  if (options.preview) {
    const headingMatch = /^(#{1,6})\s+([\s\S]*)$/.exec(source);
    if (headingMatch) {
      const inner = headingMatch[2] ?? "";
      const styled = parseStyledToken(inner);
      out.push({
        kind: "heading",
        token: source,
        label: styled?.label ?? inner,
        level: headingMatch[1].length as RichHeadingLevel,
        marks: styled?.marks ?? [],
      });
      return out;
    }

    const dividerMatch = /^\s{0,3}---+\s*$/.exec(source);
    if (dividerMatch) {
      out.push({ kind: "divider", token: source, label: options.t("composer.formatDivider") });
      return out;
    }

    const orderedMatch = /^\s{0,3}(\d+)\.\s+([\s\S]+)$/.exec(source);
    if (orderedMatch) {
      out.push({ kind: "ordered", token: source, label: orderedMatch[2] || options.t("composer.sample.listItem"), meta: `${orderedMatch[1]}.` });
      return out;
    }

    const bulletMatch = /^\s{0,3}[-*+]\s+([\s\S]+)$/.exec(source);
    if (bulletMatch) {
      out.push({ kind: "bullet", token: source, label: bulletMatch[1] || options.t("composer.sample.listItem"), meta: "•" });
      return out;
    }

    const quoteMatch = /^\s{0,3}>\s?([\s\S]+)$/.exec(source);
    if (quoteMatch) {
      out.push({ kind: "quote", token: source, label: quoteMatch[1] || options.t("composer.sample.quote") });
      return out;
    }
  }

  let cursor = 0;
  TOKEN_RE.lastIndex = 0;
  for (const match of source.matchAll(TOKEN_RE)) {
    const token = match[0];
    const index = match.index ?? cursor;
    if (index > cursor) out.push({ kind: "text", text: source.slice(cursor, index) });
    const parsed = parseToken(token, options);
    out.push(parsed ?? { kind: "text", text: token });
    cursor = index + token.length;
  }
  if (cursor < source.length) out.push({ kind: "text", text: source.slice(cursor) });
  return out;
}

export function parseRichText(source: string, options: RichParseOptions): RichSegment[] {
  if (!source.includes("\n")) return parseRichTextLine(source, options);
  const out: RichSegment[] = [];
  const lines = source.split("\n");
  for (let index = 0; index < lines.length; index += 1) {
    if (index > 0) out.push({ kind: "text", text: "\n" });
    const line = lines[index] ?? "";
    if (options.preview && /^\s{0,3}```/.test(line)) {
      const blockLines = [line];
      let endIndex = index;
      for (let cursor = index + 1; cursor < lines.length; cursor += 1) {
        blockLines.push(lines[cursor] ?? "");
        if (/^\s{0,3}```\s*$/.test(lines[cursor] ?? "")) {
          endIndex = cursor;
          break;
        }
      }
      if (endIndex > index) {
        const token = blockLines.join("\n");
        const body = blockLines.slice(1, -1).join("\n").trim();
        out.push({ kind: "codeBlock", token, label: body || "code" });
        index = endIndex;
        continue;
      }
    }
    out.push(...parseRichTextLine(line, options));
  }
  return out;
}

export function appendPlainText(target: Node, text: string): void {
  const parts = text.split("\n");
  parts.forEach((part, index) => {
    if (index > 0) target.appendChild(document.createElement("br"));
    if (part) target.appendChild(document.createTextNode(part));
  });
}

export function appendCaretAnchor(target: Node): void {
  target.appendChild(document.createTextNode(ZERO_WIDTH_SPACE));
}

export type RichTokenSegment = Exclude<RichSegment, { kind: "text" }>;

export function marksForSegment(segment: RichTokenSegment): InlineMark[] {
  if ("marks" in segment) return segment.marks;
  return isInlineMark(segment.kind) ? [segment.kind] : [];
}

export function createTokenElement(segment: RichTokenSegment): HTMLElement {
  const tokenEl = document.createElement("span");
  tokenEl.className = `composer-md-token composer-md-token--${segment.kind}`;
  tokenEl.setAttribute("title", ("meta" in segment ? segment.meta : "") || segment.label);
  const marks = marksForSegment(segment);
  if (marks.length) {
    tokenEl.dataset.marks = marks.join(",");
    for (const mark of marks) tokenEl.classList.add(`composer-md-token--${mark}`);
  } else {
    tokenEl.dataset.kind = segment.kind;
  }

  if (segment.kind === "heading") {
    tokenEl.dataset.headingLevel = String(segment.level);
    tokenEl.classList.add(`composer-md-token--heading-${segment.level}`);
  } else {
    tokenEl.dataset.token = segment.token;
  }

  if (segment.kind === "emoji") {
    tokenEl.contentEditable = "false";
    tokenEl.classList.add("composer-md-token--emoji");
    const img = document.createElement("img");
    img.alt = segment.label;
    img.decoding = "async";
    img.loading = "lazy";
    tokenEl.appendChild(img);
    img.dataset.flareStaticPreview = "true";
    void resolveEmojiPackPreviewUrlByKey(segment.label).then(async (url) => {
      if (url) {
        img.dataset.sourceUrl = url;
        const frozen = await freezeStickerToStaticDataUrl(url);
        if (frozen) img.src = frozen;
      }
      else tokenEl.textContent = segment.token;
    });
    return tokenEl;
  }

  if (segment.kind === "link" || segment.kind === "image") {
    tokenEl.contentEditable = "false";
    const icon = document.createElement("span");
    icon.className = "composer-md-token__icon";
    icon.textContent = segment.kind === "image" ? "IMG" : "↗";
    const text = document.createElement("span");
    text.className = "composer-md-token__text";
    text.textContent = segment.label;
    tokenEl.append(icon, text);
    return tokenEl;
  }

  if (segment.kind === "ordered" || segment.kind === "bullet" || segment.kind === "quote" || segment.kind === "codeBlock" || segment.kind === "divider") {
    tokenEl.contentEditable = "false";
    const icon = document.createElement("span");
    icon.className = "composer-md-token__icon";
    icon.textContent =
      segment.kind === "ordered"
        ? (segment.meta || "1.")
        : segment.kind === "bullet"
          ? "•"
          : segment.kind === "quote"
            ? "❝"
            : segment.kind === "codeBlock"
              ? "{}"
              : "—";
    const text = document.createElement("span");
    text.className = "composer-md-token__text";
    text.textContent = segment.label;
    tokenEl.append(icon, text);
    return tokenEl;
  }

  tokenEl.textContent = segment.label;
  return tokenEl;
}

export function appendSegment(target: Node, segment: RichSegment): void {
  if (segment.kind === "text") {
    appendPlainText(target, segment.text);
    return;
  }
  target.appendChild(createTokenElement(segment));
  appendCaretAnchor(target);
}

export function cleanNodeText(node: Node): string {
  return (node.textContent ?? "").replaceAll(ZERO_WIDTH_SPACE, "");
}

export function marksFromDataset(value: string | undefined): InlineMark[] {
  if (!value) return [];
  return sortedMarks(value.split(",").filter(isInlineMark));
}

export function headingLevelFromDataset(value: string | undefined): RichHeadingLevel | null {
  const level = Number(value);
  return level >= 1 && level <= 6 ? (level as RichHeadingLevel) : null;
}

export function serializeNode(node: Node): string {
  if (node.nodeType === Node.TEXT_NODE) {
    return cleanNodeText(node);
  }
  if (node.nodeName === "BR") return "\n";
  if (node instanceof HTMLElement) {
    const marks = marksFromDataset(node.dataset.marks);
    const headingLevel = headingLevelFromDataset(node.dataset.headingLevel);
    if (headingLevel) {
      const text = cleanNodeText(node);
      if (!text) return "";
      return `${"#".repeat(headingLevel)} ${wrapMarkdownWithMarks(text, marks)}`;
    }
    if (marks.length) {
      return wrapMarkdownWithMarks(cleanNodeText(node), marks);
    }
    const token = node.dataset.token;
    if (token) return token;
  }
  let out = "";
  node.childNodes.forEach((child) => {
    out += serializeNode(child);
  });
  return out;
}

export function normalizeAdjacentMarkdown(source: string): string {
  return normalizeMarkdownText(source);
}

export function createFragmentFromText(text: string, options: RichParseOptions): DocumentFragment {
  const fragment = document.createDocumentFragment();
  for (const segment of parseRichText(text, options)) appendSegment(fragment, segment);
  return fragment;
}

export function serializeFragment(fragment: DocumentFragment): string {
  let out = "";
  fragment.childNodes.forEach((child) => {
    out += serializeNode(child);
  });
  return out;
}

export function serializeFragmentText(node: Node): string {
  if (node.nodeType === Node.TEXT_NODE) return cleanNodeText(node);
  if (node.nodeName === "BR") return "\n";
  let out = "";
  node.childNodes.forEach((child) => {
    out += serializeFragmentText(child);
  });
  return out;
}

export function collectMarksFromNode(node: Node, out: Set<InlineMark>): void {
  if (node instanceof HTMLElement) {
    for (const mark of marksFromDataset(node.dataset.marks)) out.add(mark);
  }
  node.childNodes.forEach((child) => collectMarksFromNode(child, out));
}

export function selectedMarkdown(range: Range): string {
  if (range.collapsed) return "";
  return serializeFragment(range.cloneContents());
}

export function selectedPlainText(range: Range): string {
  if (range.collapsed) return "";
  return serializeFragmentText(range.cloneContents());
}

export function firstTextNode(node: Node): Text | null {
  if (node.nodeType === Node.TEXT_NODE && cleanNodeText(node)) return node as Text;
  for (const child of Array.from(node.childNodes)) {
    const match = firstTextNode(child);
    if (match) return match;
  }
  return null;
}

export function firstInsertedTextNode(startMarker: Node, endMarker: Node): Text | null {
  let node = startMarker.nextSibling;
  while (node && node !== endMarker) {
    const match = firstTextNode(node);
    if (match) return match;
    node = node.nextSibling;
  }
  return null;
}
