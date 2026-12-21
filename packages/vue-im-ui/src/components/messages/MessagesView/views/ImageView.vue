<script setup lang="ts">
import { computed, ref, watchEffect } from "vue";
import { DownloadOutline } from "../../../../shared/icon-glyphs";
import { flareIcons } from "../../../../shared/icons";
import type { ContentElem } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import { imageInfoIsMotion } from "../../../../utils/motionImage";
import { imageMessagePayload, imageSourceRequest, imageThumbnailRequest } from "../../../../utils/imageRequests";
import { IMAGE_FRAME_MAX_HEIGHT, IMAGE_FRAME_MAX_WIDTH, imageFrameSize, imagePictureHints } from "../../../../utils/imageFrame";
import { useResolvedMediaUrl } from "../../../../composables/useMediaResolver";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";
import ImagePreviewModal from "../../../message-preview/ImagePreviewModal.vue";
import FlareImageMessage from "../../standalone/FlareImageMessage.vue";
import MediaUnavailableView from "./MediaUnavailableView.vue";
import type { MessageMediaDownloadUiState } from "../../MessageBubble.vue";
import { injectTimelineImageGallery } from "../../timelineImageGallery";
import { injectTimelineImageMetrics } from "../../timelineImageMetrics";

// Timeline adapter: image payload → thumbnail / full-size resolution → the
// contract body (flexible mode). The body owns load-failure + retry; the
// caption stays here, and so does the preview of a body outside a message list.
// In a list the image opens the list's gallery, which this body tells what it
// resolved and how the image is saved.
const props = defineProps<{
  content: ContentElem;
  isSelf: boolean;
  messageId?: string;
  playAnimated?: boolean;
  /** The download the host offers for this image; the preview shows a download button only then. */
  mediaAction?: "download" | "openFolder" | null;
  mediaState?: MessageMediaDownloadUiState | null;
}>();
const emit = defineEmits<{ (event: "media-action", action: "download" | "openFolder"): void }>();
const { t } = useFlareI18n();
const saved = computed(() =>
  props.mediaAction === "openFolder" || props.mediaState === "openFolder" || props.mediaState === "downloaded",
);
const canReveal = computed(() => saved.value && Boolean(props.mediaAction));
const canDownload = computed(() => props.mediaAction === "download" && !saved.value);
// The preview's key: a download while the picture is not saved, its folder once it is.
const primaryIcon = computed(() => (canReveal.value ? flareIcons.folder : canDownload.value ? DownloadOutline : undefined));
const primaryTitle = computed(() =>
  canReveal.value ? t("common.showInFolder") : canDownload.value ? t("media.downloadImage") : "",
);
function primaryAction(): void {
  if (canReveal.value) emit("media-action", "openFolder");
  else if (canDownload.value) emit("media-action", "download");
}

const previewOpen = ref(false);
const failedThumbnail = ref("");

const payload = computed(() => imageMessagePayload(props.content));
const thumbnailRequest = computed(() => imageThumbnailRequest(payload.value, props.messageId));
const resolvedThumb = useResolvedMediaUrl(thumbnailRequest);
const thumbnailUrl = computed(() => failedThumbnail.value === resolvedThumb.url.value ? "" : resolvedThumb.url.value);
const sourceRequest = computed(() => previewOpen.value || (!thumbnailUrl.value && !resolvedThumb.loading.value)
  ? imageSourceRequest(payload.value, props.messageId)
  : null);
const resolvedFull = useResolvedMediaUrl(sourceRequest);
const thumbUrl = computed(() => thumbnailUrl.value || resolvedFull.url.value);
const fullUrl = computed(() => resolvedFull.url.value || thumbnailUrl.value);
const resolving = computed(() => !thumbUrl.value && (resolvedThumb.loading.value || resolvedFull.loading.value));
// Nothing to load and nothing still loading: the picture says it is not available rather than waiting forever.
const unavailable = computed(() => !thumbUrl.value && !resolving.value);

// The frame is reserved proportionally from the picture's size before it loads, 4:3 when the message has none.
const timelineMetrics = injectTimelineImageMetrics();
const effectiveMaxWidth = computed(() => timelineMetrics?.value.maxWidth ?? IMAGE_FRAME_MAX_WIDTH);
const effectiveMaxHeight = computed(() => timelineMetrics?.value.maxHeight ?? IMAGE_FRAME_MAX_HEIGHT);
const hints = computed(() => imagePictureHints(payload.value));
const frame = computed(() => imageFrameSize(effectiveMaxWidth.value, hints.value.width, hints.value.height, effectiveMaxHeight.value));
const aspectRatio = computed(() => frame.value.width / frame.value.height);
const frameMaxWidth = computed(() => `min(${Number(frame.value.width.toFixed(2))}px, 75cqw)`);
const frameMaxHeight = computed(() => `${Number(frame.value.height.toFixed(2))}px`);

const description = computed(() => readString(payload.value, "description", "caption", "title"));
const isMotion = computed(() => imageInfoIsMotion(payload.value as { animated?: boolean; format?: number; mimeType?: string }));
const badge = computed(() => isMotion.value ? (readString(payload.value, "mimeType").toLowerCase() === "image/gif" ? "GIF" : t("imageAnimated")) : "");
const alt = computed(() => [...new Set([description.value || t("mediaMessage.image"), badge.value])].join(" ").trim());

const gallery = injectTimelineImageGallery();
watchEffect((onCleanup) => {
  const messageId = props.messageId;
  if (!gallery || !messageId) return;
  gallery.report(messageId, 0, {
    fullUrl: resolvedFull.url.value,
    thumbnail: thumbnailUrl.value,
    alt: alt.value,
    download: canDownload.value ? () => emit("media-action", "download") : null,
    reveal: canReveal.value ? () => emit("media-action", "openFolder") : null,
    downloading: props.mediaState === "downloading",
  });
  onCleanup(() => gallery.report(messageId, 0, undefined));
});

function openPreview(): void {
  if (props.messageId && gallery?.open(props.messageId, 0)) return;
  if (!fullUrl.value) return;
  previewOpen.value = true;
}

function imageFailed(url: string): void {
  if (url === thumbnailUrl.value) {
    resolvedThumb.fallbackFromLocal(url);
    failedThumbnail.value = url;
  } else {
    resolvedFull.fallbackFromLocal(url);
  }
}

function retryImage(): void {
  const failedUrl = thumbUrl.value;
  if (sourceRequest.value) {
    if (failedUrl) resolvedFull.fallbackFromLocal(failedUrl);
    resolvedFull.retry();
    return;
  }
  if (failedUrl) resolvedThumb.fallbackFromLocal(failedUrl);
  failedThumbnail.value = "";
  resolvedThumb.retry();
}
</script>

<template>
  <div class="im-image" :class="{ 'im-image--captioned': description }">
    <MediaUnavailableView v-if="unavailable" kind="image" />
    <FlareImageMessage
      v-else
      :src="thumbUrl"
      :alt="alt"
      :badge="badge"
      :loading="resolving"
      :aspect-ratio="aspectRatio"
      :placeholder="hints.placeholder"
      :crop-align="frame.tallCropped ? 'top' : 'center'"
      :tall-cropped="frame.tallCropped"
      :max-width="frameMaxWidth"
      :max-height="frameMaxHeight"
      @click="openPreview"
      @load-error="imageFailed"
      @retry="retryImage"
    />
    <p v-if="description" class="im-media-caption">{{ description }}</p>
    <ImagePreviewModal
      v-model:show="previewOpen"
      :image-src="fullUrl"
      :alt="alt"
      :primary-action-icon="primaryIcon"
      :primary-action-title="primaryTitle"
      :primary-action-disabled="mediaState === 'downloading'"
      :downloading="mediaState === 'downloading'"
      @primary-action="primaryAction"
    />
  </div>
</template>

<style scoped>
/* The frame requests the timeline share. Both the wrapper and FlareImageMessage's own max-width
   still cap it at the available bubble width, including in a standalone preview (FR-157). */
.im-image {
  position: relative;
  display: inline-flex;
  flex-direction: column;
  gap: 7px;
  max-width: 100%;
}

/* The prototype's photo frame: every picture is min(290px, 75% of the timeline) wide whatever its file size, and
   its height follows the aspect up to the height cap (the frame crops past it). The width carries the timeline bound
   (`cqw`) rather than a percentage, which intrinsic sizing would ignore. */
.im-image--captioned {
  gap: 0;
  box-sizing: border-box;
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-card);
  overflow: hidden;
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
}
.im-image--captioned :deep(.fm-img--flex) { border-radius: 0; }
.im-image--captioned .im-media-caption {
  margin: 0;
  padding: var(--flare-size-spacing-sm);
  font-size: var(--flare-text-caption-font-size);
}
.im-image :deep(.fm-img--flex) {
  width: var(--fm-img-max-w);
}

.im-image :deep(.fm-img--flex img) {
  width: 100%;
  object-fit: cover;
}
</style>
