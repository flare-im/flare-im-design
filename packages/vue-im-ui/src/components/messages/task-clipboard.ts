const MAX_NAME_CODEPOINTS = 128;
const MAX_MIME_LENGTH = 128;
const MIME_RE = /^[A-Za-z0-9][A-Za-z0-9!#$&^_.\-+]*\/[A-Za-z0-9][A-Za-z0-9!#$&^_.\-+]*$/;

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
