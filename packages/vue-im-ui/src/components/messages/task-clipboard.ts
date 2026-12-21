const MAX_NAME_CODEPOINTS = 128;
const MAX_MIME_LENGTH = 128;
const MIME_RE = /^[A-Za-z0-9][A-Za-z0-9!#$&^_.\-+]*\/[A-Za-z0-9][A-Za-z0-9!#$&^_.\-+]*$/;
const FILE_URI_RE = /^file:\/\//i;
const WEB_OR_NON_FILE_URI_RE = /^(https?:\/\/|mailto:|tel:)\S+$/i;

export type TaskClipboardErrorCode =
  | "gesture_required"
  | "iframe_active"
  | "inactive"
  | "busy"
  | "timeout"
  | "stale_snapshot"
  | "invalid_token"
  | "not_attachment"
  | "count_limit"
  | "size_limit"
  | "empty_file"
  | "permission_denied"
  | "unreadable";

export type TaskClipboardHostEvent =
  | { status: "ready"; token: string; itemCount: number }
  | { status: "not_attachment" }
  | { status: "error"; code: TaskClipboardErrorCode };

export interface TaskClipboardPasteAck {
  accepted: boolean;
  code?: TaskClipboardErrorCode;
}

export interface DesktopTaskClipboardBridge {
  register(handler: (event: TaskClipboardHostEvent) => void): () => void;
  requestPaste(remainingSlots: number): Promise<TaskClipboardPasteAck>;
  claimDelivery(token: string): Promise<File[]>;
  discardDelivery(token: string): Promise<void>;
}

export type DesktopPasteDecision =
  | { kind: "native_passthrough" }
  | { kind: "intercept_attachment" }
  | { kind: "intercept_probe"; fallbackText: string };

export interface FallbackTextSnapshot {
  el: HTMLInputElement | HTMLTextAreaElement;
  value: string;
  start: number;
  end: number;
  text: string;
}

/** Whether a host clipboard error code corresponds to the attachment count/size limit alert. */
export function isTaskClipboardLimitError(code: TaskClipboardErrorCode | undefined): boolean {
  return code === "count_limit" || code === "size_limit" || code === "empty_file";
}

/**
 * Two-tier lossless classification for desktop WebKitGTK paste events when standard
 * `clipboardData.files`/`items` returned no files:
 * - Plain text and web URLs (`https://`, `http://`, `mailto:`, `tel:`, non-`file://` uri-list)
 *   always pass through natively with zero `preventDefault()` and zero host IPC.
 * - Explicit `file://` URIs and empty screenshot payloads (`types.length === 0`) intercept synchronously.
 * - Ambiguous redacted `text/uri-list` payloads intercept to prevent filename leakage while keeping
 *   DOM-captured `fallbackText` for in-place restoration if the host classifies `not_attachment`.
 */
export function classifyDesktopPaste(data: DataTransfer | null | undefined): DesktopPasteDecision {
  const types = Array.from(data?.types ?? []).map(type => type.split(";")[0].trim().toLowerCase());
  if (types.length === 0) return { kind: "intercept_attachment" };
  if (!types.includes("text/uri-list")) return { kind: "native_passthrough" };

  const rawUriList = data?.getData?.("text/uri-list") ?? "";
  const uriLines = rawUriList
    .split(/\r?\n/)
    .map(line => line.trim())
    .filter(line => line.length > 0 && !line.startsWith("#"));
  if (uriLines.length > 0) {
    return uriLines.some(line => FILE_URI_RE.test(line))
      ? { kind: "intercept_attachment" }
      : { kind: "native_passthrough" };
  }

  const rawPlain = data?.getData?.("text/plain") ?? "";
  if (WEB_OR_NON_FILE_URI_RE.test(rawPlain.trim())) {
    return { kind: "native_passthrough" };
  }
  return { kind: "intercept_probe", fallbackText: rawPlain };
}

function isEditableTextControl(target: EventTarget | null): target is HTMLInputElement | HTMLTextAreaElement {
  if (typeof HTMLTextAreaElement !== "undefined" && target instanceof HTMLTextAreaElement) {
    return !target.disabled && !target.readOnly;
  }
  if (typeof HTMLInputElement !== "undefined" && target instanceof HTMLInputElement) {
    return !target.disabled && !target.readOnly;
  }
  return false;
}

/** Capture editable control state before synchronous `preventDefault()` on an ambiguous `text/uri-list` paste. */
export function captureFallbackRestoreTarget(
  target: EventTarget | null,
  fallbackText: string,
): FallbackTextSnapshot | null {
  if (!fallbackText || !isEditableTextControl(target) || !target.isConnected) return null;
  const start = target.selectionStart ?? target.value.length;
  const end = target.selectionEnd ?? start;
  return { el: target, value: target.value, start, end, text: fallbackText };
}

/**
 * Restore DOM-captured `fallbackText` in place when the host reports `not_attachment`,
 * dispatching an `input` event so `FlareInput`'s controlled `v-model` and `maxLength` stay in sync.
 */
export function restoreFallbackText(snapshot: FallbackTextSnapshot | null): { restored: boolean; caret: number } {
  if (!snapshot) return { restored: false, caret: 0 };
  const { el, value, start, end, text } = snapshot;
  if (!el.isConnected || el.disabled || el.readOnly) return { restored: false, caret: 0 };
  if (document.activeElement !== el) return { restored: false, caret: 0 };
  if (el.value !== value) return { restored: false, caret: 0 };
  const curStart = el.selectionStart ?? el.value.length;
  const curEnd = el.selectionEnd ?? curStart;
  if (curStart !== start || curEnd !== end) return { restored: false, caret: 0 };

  const targetCaret = start + text.length;
  if (typeof el.setRangeText === "function") {
    el.setRangeText(text, start, end, "end");
  } else {
    el.value = value.slice(0, start) + text + value.slice(end);
    el.setSelectionRange?.(targetCaret, targetCaret);
  }
  el.dispatchEvent(new Event("input", { bubbles: true }));
  const clampedCaret = Math.min(targetCaret, el.value.length);
  el.setSelectionRange?.(clampedCaret, clampedCaret);
  return { restored: true, caret: clampedCaret };
}

const EXTENSION_MIME: Record<string, string> = {
  png: "image/png",
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  webp: "image/webp",
  gif: "image/gif",
  heic: "image/heic",
  mp4: "video/mp4",
  m4v: "video/mp4",
  mov: "video/quicktime",
  webm: "video/webm",
  mkv: "video/x-matroska",
  avi: "video/x-msvideo",
  pdf: "application/pdf",
  txt: "text/plain",
  md: "text/markdown",
  csv: "text/csv",
  json: "application/json",
  zip: "application/zip",
  doc: "application/msword",
  docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  xls: "application/vnd.ms-excel",
  xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
  ppt: "application/vnd.ms-powerpoint",
  pptx: "application/vnd.openxmlformats-officedocument.presentationml.presentation",
  mp3: "audio/mpeg",
  m4a: "audio/mp4",
  wav: "audio/wav",
};

const DEFAULT_NAMES: Record<string, string> = {
  "image/png": "image.png",
  "image/jpeg": "image.jpg",
  "image/webp": "image.webp",
  "image/gif": "image.gif",
  "image/heic": "image.heic",
  "video/mp4": "video.mp4",
  "video/quicktime": "video.mov",
  "video/webm": "video.webm",
  "text/plain": "pasted.txt",
  "application/pdf": "pasted.pdf",
};

/** Extract pasted files (screenshots, ordinary files, videos) from a ClipboardEvent payload. */
export function extractClipboardFiles(data: DataTransfer | null | undefined): File[] {
  if (!data) return [];
  const direct = Array.from(data.files ?? []);
  if (direct.length) return direct;
  const files: File[] = [];
  for (const item of Array.from(data.items ?? [])) {
    if (item.kind !== "file") continue;
    const file = item.getAsFile();
    if (file) files.push(file);
  }
  return files;
}

function normalizeMime(rawType: string, name: string): string {
  const base = rawType.split(";")[0].trim().toLowerCase();
  if (base && base.length <= MAX_MIME_LENGTH && MIME_RE.test(base)) return base;
  const dot = name.lastIndexOf(".");
  if (dot > 0 && dot < name.length - 1) {
    const inferred = EXTENSION_MIME[name.slice(dot + 1).toLowerCase()];
    if (inferred) return inferred;
  }
  return "application/octet-stream";
}

function clampName(name: string): string {
  const chars = Array.from(name);
  if (chars.length <= MAX_NAME_CODEPOINTS) return name;
  const dot = name.lastIndexOf(".");
  if (dot > 0 && dot < name.length - 1) {
    const ext = Array.from(name.slice(dot));
    if (ext.length < MAX_NAME_CODEPOINTS) {
      const stem = Array.from(name.slice(0, dot))
        .slice(0, MAX_NAME_CODEPOINTS - ext.length)
        .join("")
        .trimEnd();
      if (stem) return stem + ext.join("");
    }
  }
  return chars.slice(0, MAX_NAME_CODEPOINTS).join("").trim();
}

/** Ensure pasted/picked attachment metadata satisfies the task attachment contract. */
export function normalizeTaskFile(file: File): File {
  const cleaned = file.name.replace(/[/\\:\x00-\x1f\x7f]/g, "_").trim();
  const type = normalizeMime(file.type ?? "", cleaned);
  let name = cleaned && cleaned !== "." && cleaned !== ".." ? clampName(cleaned) : "";
  if (!name || name === "." || name === "..") name = DEFAULT_NAMES[type] ?? "attachment";
  if (name === file.name && type === file.type) return file;
  return new File([file], name, { type, lastModified: file.lastModified });
}

/** Decide whether a document-level paste event targets the active task editor surface. */
export function isEditorPasteTarget(target: EventTarget | null, root: HTMLElement | null): boolean {
  if (!root || !root.isConnected) return false;
  const dialog = root.closest('[role="dialog"]');
  const closestDialog = (node: Node | null) =>
    (node instanceof Element ? node : node?.parentElement)?.closest('[role="dialog"]') ?? null;
  if (target instanceof Node) {
    if (root.contains(target)) {
      const inner = closestDialog(target);
      return !inner || inner === dialog;
    }
    if (dialog?.contains(target)) {
      return closestDialog(target) === dialog;
    }
    if (target !== document.body && target !== document.documentElement && target !== document) return false;
  } else if (target !== window && target !== null) {
    return false;
  }
  const active = document.activeElement;
  if (!active || active === document.body || active === document.documentElement) return true;
  if (root.contains(active) || dialog?.contains(active)) {
    const inner = closestDialog(active);
    return !inner || inner === dialog;
  }
  return false;
}
