/** Canonical message and zero-based index within its body or quoted content. */
export interface CopyImageTarget {
  readonly messageId: string;
  readonly part: "body" | "quote";
  readonly imageIndex: number;
}

export type ImageCopyState = "available" | "preparing" | "unavailable";
export type ImageCopyAction = { readonly target: CopyImageTarget; readonly state: ImageCopyState };

export interface ImageCopySource {
  /** Resolve a visible timeline row and its exact image index. */
  targetForBody?: (rowId: string, imageIndex: number) => CopyImageTarget | undefined;
  state: (target: CopyImageTarget) => ImageCopyState;
  onCopyImage: (target: CopyImageTarget) => void;
  onOpenQuotedImage?: (target: CopyImageTarget) => void;
  onSaveQuotedImage?: (target: CopyImageTarget) => void;
}

export interface QuotedImagePreview {
  /** Identifies the reply carrying this quote, not the source used for locating it. */
  readonly target: CopyImageTarget;
  readonly previewUrl?: string;
  readonly additionalImages?: number;
}

export function imageCopyAction(source: ImageCopySource | undefined, target: CopyImageTarget | undefined): ImageCopyAction | undefined {
  if (!source || !target?.messageId.trim() || !Number.isSafeInteger(target.imageIndex) || target.imageIndex < 0) return;
  const state = source.state(target);
  if (state === "available" || state === "preparing") return { target, state };
}

export function bodyImageCopyTarget(source: ImageCopySource | undefined, rowId: string, imageIndex: number) {
  const target = source?.targetForBody?.(rowId, imageIndex);
  return target?.part === "body" && target.imageIndex === imageIndex ? target : undefined;
}

export function sameCopyImageTarget(left: CopyImageTarget | undefined, right: CopyImageTarget | undefined): boolean {
  return !!left && !!right && left.messageId === right.messageId && left.part === right.part && left.imageIndex === right.imageIndex;
}
