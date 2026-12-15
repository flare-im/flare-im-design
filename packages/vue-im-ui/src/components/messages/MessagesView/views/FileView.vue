<script setup lang="ts">
import { cancelMediaSaveKey } from "../../../../shared/config/messageMenu";
import { inject, computed, getCurrentInstance } from "vue";
import type { ContentElem } from "../../../../utils/contentElem";
import type { MessageMediaDownloadUiState } from "../../MessageBubble.vue";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { formatFileSize, readNumber, readString } from "../../../../utils/contentData";
import { buildMediaResolveRequest, readMediaLocalPath } from "../../../../utils/mediaResolveRequest";
import { useResolvedMediaUrl } from "../../../../composables/useMediaResolver";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";
import FlareFileMessage from "../../standalone/FlareFileMessage.vue";

// Timeline adapter: file payload + the host's download lifecycle → the file card. URL resolution and the media-action wiring stay here; the body only
// renders name / meta / state.
const props = defineProps<{
  content: ContentElem;
  isSelf: boolean;
  messageId?: string;
  mediaAction?: "download" | "openFolder" | null;
  mediaState?: MessageMediaDownloadUiState | null;
}>();

const emit = defineEmits<{
  (event: "media-action", action: "download" | "openFolder"): void;
  /** The card body was opened (the download and folder keys stay `media-action`). */
  (event: "openFile"): void;
}>();
const instance = getCurrentInstance();

const { t } = useFlareI18n();

const payload = computed(() => {
  const nested = pickNestedPayload(props.content, "file");
  return Object.keys(nested).length ? nested : (props.content as Record<string, unknown>);
});

const fileName = computed(() => readString(payload.value, "fileName", "title", "name") || t("mediaMessage.file"));
const fileSize = computed(() => formatFileSize(readNumber(payload.value, 0, "fileSize", "size")));
const fileExt = computed(() => {
  const explicit = readString(payload.value, "ext", "extension");
  if (explicit) return explicit.toUpperCase();
  const match = /\.([a-z0-9]{1,5})$/i.exec(fileName.value);
  return match ? match[1].toUpperCase() : "";
});
const description = computed(() => readString(payload.value, "description"));
const fileRequest = computed(() =>
  buildMediaResolveRequest({
    kind: "file",
    messageId: props.messageId,
    url: readString(payload.value, "url", "localPreviewUrl", "downloadUrl"),
    id: readString(payload.value, "fileId", "id"),
    localPath: readMediaLocalPath(payload.value, payload.value),
    mimeType: readString(payload.value, "mimeType"),
    fileName: fileName.value,
  }),
);
const resolvedFile = useResolvedMediaUrl(fileRequest);

type CardState = Exclude<MessageMediaDownloadUiState, "moved" | "failed">;
const lifecycle = computed<CardState>(() => {
  // A moved file or a failed download is said by the bubble's issue row; the card's key is a download again.
  if (props.mediaState === "moved" || props.mediaState === "failed") return "idle";
  if (props.mediaState) return props.mediaState;
  if (props.mediaAction === "openFolder") return "openFolder";
  return "idle";
});
const cancelSave = inject(cancelMediaSaveKey, null);
const state = computed<CardState | "unavailable">(() => {
  if (lifecycle.value !== "idle") return lifecycle.value;
  if (!props.mediaAction && !resolvedFile.url.value && !resolvedFile.loading.value) return "unavailable";
  return "idle";
});

function onDownload(): void {
  if (!props.mediaAction || state.value === "downloading") return;
  emit("media-action", "download");
}
function onReveal(): void {
  if (!props.mediaAction) return;
  emit("media-action", "openFolder");
}
// The key exists only when the host resolved a media action: a download, or the saved file's folder.
const downloadListeners = computed(() => (props.mediaAction ? { download: onDownload, reveal: onReveal } : {}));
// The card body is a key only while the host opens files; read at render time so a listener bound later counts.
function bodyListeners(): Record<string, () => void> {
  return instance?.vnode.props?.onOpenFile ? { open: () => emit("openFile") } : {};
}
</script>

<template>
  <div class="im-file" :class="{ 'im-file--self': isSelf }">
    <FlareFileMessage
      :name="fileName"
      :size="fileSize"
      :ext="fileExt"
      :description="description"
      :state="state"
      :cancel-save="cancelSave ?? undefined"
      v-on="{ ...downloadListeners, ...bodyListeners() }"
    />
  </div>
</template>

<style scoped>
/* The file is its own card surface (spec/message-surface-vectors.json): the card sets its width. */
.im-file {
  display: flex;
  max-width: 100%;
}
</style>
