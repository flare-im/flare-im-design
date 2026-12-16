import { asRecord, readNumber, readString } from "./contentData";

/** The height a timeline picture `frameWidth` wide reserves before it loads (`spec/image-frame-vectors.json`). */
export function imageFrameHeight(frameWidth: number, width?: number | null, height?: number | null): number {
  if (!width || !height || width <= 0 || height <= 0) return frameWidth * 0.75;
  return Math.min(Math.max((frameWidth * height) / width, 48), frameWidth);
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
