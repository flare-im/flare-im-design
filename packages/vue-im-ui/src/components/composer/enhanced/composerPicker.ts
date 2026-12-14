import { onScopeDispose, watch } from "vue";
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

type Picker = (typeof PICKER_INTENTS)[keyof typeof PICKER_INTENTS];

/** Only the composer that opened the picker may present its result. Cancellation is silent. */
export function useComposerPicker(
  conversation: () => string | undefined,
  blocked: () => boolean,
  context: { onFiles(files: File[]): void; onCameraError(reason: "unavailable" | "failed"): void },
) {
  let generation = 0;
  watch([conversation, blocked], () => { generation++; });
  onScopeDispose(() => { generation++; });
  return async (adapter: FlarePlatformAdapter, picker: Picker) => {
    const mine = ++generation;
    const camera = "camera" in picker;
    const result = picker.operation === "pickImages"
      ? await callPlatform(adapter, "pickImages", camera ? { camera: true } : { multiple: true })
      : await callPlatform(adapter, "pickFiles", "accept" in picker ? { accept: [...picker.accept] } : undefined);
    if (mine !== generation) return;
    if (!result.ok) {
      const { code } = result.error;
      if (camera && code !== "CANCELLED") {
        context.onCameraError(code === "UNSUPPORTED" || code === "PERMISSION_DENIED" ? "unavailable" : "failed");
      }
      return;
    }
    const files = result.value.map(picked => picked.file).filter((file): file is File => file instanceof File);
    if (camera) {
      // Check the captured file is readable before presenting a send confirmation.
      try {
        const sample = await files[0]?.slice(0, 1).arrayBuffer();
        if (!sample?.byteLength) throw new Error("Empty capture");
      } catch {
        if (mine === generation) context.onCameraError("failed");
        return;
      }
    }
    if (mine === generation && files.length) context.onFiles(files);
  };
}
