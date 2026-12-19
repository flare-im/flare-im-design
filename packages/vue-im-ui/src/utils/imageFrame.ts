import { asRecord, readNumber, readString } from "./contentData";

export const IMAGE_FRAME_MAX_WIDTH = 290;
export const IMAGE_FRAME_MAX_HEIGHT = 340;
export const IMAGE_FRAME_MIN_WIDTH = 96;
export const IMAGE_FRAME_MIN_HEIGHT = 48;

export interface FlareImageFrame {
  width: number;
  height: number;
  tallCropped: boolean;
}

/**
 * The proportional frame a timeline picture reserves before it loads (`spec/image-frame-vectors.json`).
 * Portrait screenshots scale to `maxHeight` without cropping; only ultra-tall images narrower than `minWidth`
 * clamp at `minWidth x maxHeight` and align to the top edge (`tallCropped: true`).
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
export function imageFrameHeight(frameWidth: number, width?: number | null, height?: number | null): number {
  return imageFrameSize(frameWidth, width, height).height;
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
