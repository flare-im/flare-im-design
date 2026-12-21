import { asRecord, readNumber, readString } from "./contentData";

export const IMAGE_FRAME_MAX_WIDTH = 290;
export const IMAGE_FRAME_MAX_HEIGHT = 240;
export const IMAGE_FRAME_MIN_WIDTH = 96;
export const IMAGE_FRAME_MIN_HEIGHT = 48;

const TIMELINE_DESKTOP_MIN_WIDTH = 600;
const TIMELINE_SHORT_VIEWPORT_MAX_HEIGHT = 420;
const TIMELINE_DESKTOP_FALLBACK_MAX_HEIGHT = 240;
const TIMELINE_COMPACT_FALLBACK_MAX_HEIGHT = 220;
const TIMELINE_ADJACENT_MESSAGE_RESERVE = 72;
const TIMELINE_ALBUM_SHRINK_THRESHOLD = 180;
const TIMELINE_ALBUM_SHRINK_MULTIPLIER = 1.15;

export interface FlareImageFrame {
  width: number;
  height: number;
  tallCropped: boolean;
}

export interface TimelineImageMaxHeightOptions {
  desktop?: boolean;
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

/**
 * Resolves the timeline image maximum width (`min(290, timelineWidth * 0.75)`).
 */
export function resolveTimelineImageMaxWidth(timelineWidth?: number | null): number {
  if (timelineWidth == null || !Number.isFinite(timelineWidth) || timelineWidth <= 0) {
    return IMAGE_FRAME_MAX_WIDTH;
  }
  return Math.min(IMAGE_FRAME_MAX_WIDTH, timelineWidth * 0.75);
}

/**
 * Resolves `effectiveMaxHeight` from the message list's visible viewport dimensions (`spec/image-frame-vectors.json`):
 * - Short / phone landscape (`viewportHeight < 420`): `round(viewportHeight * 0.52)` clamped to `[120, 180]`,
 *   capped by `max(48, floor(viewportHeight - 72))` so ultra-short viewports keep adjacent-message headroom.
 * - Desktop (`desktop` pointer or `viewportWidth >= 600`): `round(viewportHeight * 0.38)` clamped to `[180, 260]` (fallback `240`).
 * - Compact portrait (`viewportWidth < 600` & `viewportHeight >= 420`): `round(viewportHeight * 0.36)` clamped to `[160, 240]` (fallback `220`).
 */
export function resolveTimelineImageMaxHeight(
  viewportHeight?: number | null,
  viewportWidth?: number | null,
  options: TimelineImageMaxHeightOptions = {},
): number {
  const hasWidth = viewportWidth != null && Number.isFinite(viewportWidth) && viewportWidth > 0;
  const isDesktop = Boolean(options.desktop) || (hasWidth && viewportWidth >= TIMELINE_DESKTOP_MIN_WIDTH);
  if (viewportHeight == null || !Number.isFinite(viewportHeight) || viewportHeight <= 0) {
    return hasWidth && !isDesktop ? TIMELINE_COMPACT_FALLBACK_MAX_HEIGHT : TIMELINE_DESKTOP_FALLBACK_MAX_HEIGHT;
  }
  if (viewportHeight < TIMELINE_SHORT_VIEWPORT_MAX_HEIGHT) {
    const bounded = clamp(Math.round(viewportHeight * 0.52), 120, 180);
    const headroomCap = Math.max(IMAGE_FRAME_MIN_HEIGHT, Math.floor(viewportHeight - TIMELINE_ADJACENT_MESSAGE_RESERVE));
    return Math.min(bounded, headroomCap);
  }
  if (isDesktop) {
    return clamp(Math.round(viewportHeight * 0.38), 180, 260);
  }
  return clamp(Math.round(viewportHeight * 0.36), 160, 240);
}

/**
 * Resolves the multi-image album maximum width for short viewports (`effectiveMaxHeight < 180`),
 * shrinking proportionally while preserving adjacent-message space in ultra-short viewports.
 */
export function resolveTimelineAlbumMaxWidth(
  baseAlbumWidth: number,
  effectiveMaxHeight: number,
  viewportHeight?: number | null,
): number {
  if (effectiveMaxHeight >= TIMELINE_ALBUM_SHRINK_THRESHOLD) return baseAlbumWidth;
  let bound = effectiveMaxHeight * TIMELINE_ALBUM_SHRINK_MULTIPLIER;
  if (viewportHeight != null && Number.isFinite(viewportHeight) && viewportHeight > 0) {
    const headroomCap = Math.max(IMAGE_FRAME_MIN_HEIGHT, Math.floor(viewportHeight - TIMELINE_ADJACENT_MESSAGE_RESERVE));
    bound = Math.min(bound, headroomCap);
  }
  return Math.min(baseAlbumWidth, bound);
}

/**
 * The proportional frame a timeline picture reserves before it loads (`spec/image-frame-vectors.json`).
 * Portrait screenshots scale to `maxHeight` without cropping when `scaledWidth >= minWidth`; taller images
 * clamp at `min(minWidth, maxWidth) x maxHeight` and align to the top edge (`tallCropped: true`).
 */
export function imageFrameSize(
  maxWidth: number,
  width?: number | null,
  height?: number | null,
  maxHeight = IMAGE_FRAME_MAX_HEIGHT,
  minWidth = IMAGE_FRAME_MIN_WIDTH,
  minHeight = IMAGE_FRAME_MIN_HEIGHT,
): FlareImageFrame {
  if (maxWidth <= 0) return { width: 0, height: 0, tallCropped: false };
  if (maxWidth < minHeight) return { width: maxWidth, height: maxWidth, tallCropped: false };
  if (!width || !height || width <= 0 || height <= 0) {
    return { width: maxWidth, height: Math.min(maxHeight, maxWidth * 0.75), tallCropped: false };
  }
  const idealHeight = (maxWidth * height) / width;
  if (idealHeight <= maxHeight) {
    return { width: maxWidth, height: Math.max(minHeight, idealHeight), tallCropped: false };
  }
  const floorWidth = Math.min(minWidth, maxWidth);
  const scaledWidth = (maxHeight * width) / height;
  if (scaledWidth >= floorWidth) {
    return { width: scaledWidth, height: maxHeight, tallCropped: false };
  }
  return { width: floorWidth, height: maxHeight, tallCropped: true };
}

/** The height a timeline picture `frameWidth` wide reserves before it loads (`spec/image-frame-vectors.json`). */
export function imageFrameHeight(
  frameWidth: number,
  width?: number | null,
  height?: number | null,
  maxHeight = IMAGE_FRAME_MAX_HEIGHT,
): number {
  return imageFrameSize(frameWidth, width, height, maxHeight).height;
}

/**
 * What the core tells a picture body before the picture itself loads: its pixel size (the full-size picture's, else
 * the thumbnail's) and `placeholderDataUrl`, the blurred placeholder it decoded from the message's blurhash; "" and 0
 * on an older message that has neither.
 */
export function imagePictureHints(payload: Record<string, unknown>): { width: number; height: number; placeholder: string } {
  const source = asRecord(payload.source);
  const thumbnail = asRecord(payload.thumbnail);
  const sized = [source, payload, thumbnail].find((record) => readNumber(record, 0, "width") > 0 && readNumber(record, 0, "height") > 0);
  return {
    width: sized ? readNumber(sized, 0, "width") : 0,
    height: sized ? readNumber(sized, 0, "height") : 0,
    placeholder: [source, thumbnail, payload].map((record) => readString(record, "placeholderDataUrl")).find(Boolean) ?? "",
  };
}

/** A CSS background drawing the placeholder stretched over its box, for an image still loading; none without one. */
export function placeholderBackground(placeholder: string): Record<string, string> | undefined {
  // Only the core's own data URLs: a payload address must never become a CSS url().
  if (!placeholder.startsWith("data:image/")) return undefined;
  return { backgroundImage: `url("${placeholder.replace(/["\\\s]/g, encodeURIComponent)}")`, backgroundSize: "cover", backgroundPosition: "center" };
}
