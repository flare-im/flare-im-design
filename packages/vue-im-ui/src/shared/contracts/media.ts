export type FlareMediaKind =
  | "image"
  | "imageThumbnail"
  | "imageGroupItem"
  | "video"
  | "videoCover"
  | "audio"
  | "file"
  | string;

export interface FlareMediaResolveRequest {
  kind: FlareMediaKind;
  messageId?: string;
  /** Zero-based position of an image in a message containing an album. */
  mediaIndex?: number;
  /** Set when a local preview could not be loaded and the uploaded copy is needed instead. */
  skipLocalPreview?: boolean;
  fileId?: string;
  url?: string;
  localPath?: string;
  mimeType?: string;
  fileName?: string;
}

/**
 * Where a message's picture, video or file stands on this device, as the host knows it. `openFolder`: saved, and the
 * host can show it in its folder — the key becomes a folder. `downloaded` is drawn the same way (the save just
 * finished). `moved`: it was saved but the file is no longer there — the message says so in place and offers to save
 * it again (P6-8). `failed`: the last download failed — said in place with a retry, never as a toast.
 */
export type MessageMediaDownloadUiState = "idle" | "downloading" | "downloaded" | "openFolder" | "moved" | "failed";

export type FlareMediaResolver = (
  request: FlareMediaResolveRequest,
) => string | Promise<string>;

/** One image in an adaptive album grid (九宫格). */
export interface FlareGridImage {
  url?: string;
  alt?: string;
}

/** A selectable chat wallpaper — a solid/gradient color or an image. */
export interface FlareWallpaperOption {
  id: string;
  /** CSS color or gradient (native: a color/hex). Rendered when imageUrl is absent. */
  color?: string;
  /** Thumbnail image for image-backed wallpapers. */
  imageUrl?: string;
  label?: string;
}
