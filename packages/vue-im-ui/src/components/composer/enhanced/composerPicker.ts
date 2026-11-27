import { callPlatform, type FlarePlatformAdapter } from "../../../shared/platform/contract";

/** Attach intents the platform can serve itself, and what to ask it for. */
export const PICKER_INTENTS = {
  image: { operation: "pickImages", capability: "imagePicker" },
  // Taking a photo (the composer menu's `camera` item): the platform's camera where it has one. On the web adapter an
  // image input with `capture="environment"`; the photo goes the way picked pictures go (`files-drop`).
  camera: { operation: "pickImages", capability: "imagePicker", camera: true },
  video: { operation: "pickFiles", capability: "filePicker", accept: ["video/*"] },
  file: { operation: "pickFiles", capability: "filePicker" },
} as const;

/**
 * An attach action the platform can serve is served here (FR-053): the composer asks the adapter and
 * reports the files it got, so every host stops clicking a hidden input of its own. Anything the
 * platform cannot do stays an intent for the host, exactly as before — including a cancelled pick,
 * which is the person saying no and means nothing more.
 */
export async function pickThrough(adapter: FlarePlatformAdapter, picker: (typeof PICKER_INTENTS)[keyof typeof PICKER_INTENTS]): Promise<File[]> {
  const result = picker.operation === "pickImages"
    ? await callPlatform(adapter, "pickImages", "camera" in picker ? { camera: true } : { multiple: true })
    : await callPlatform(adapter, "pickFiles", "accept" in picker ? { accept: [...picker.accept] } : undefined);
  if (!result.ok) return [];
  const files = result.value.map((picked) => picked.file).filter((file): file is File => file instanceof File);
  return files;
}
