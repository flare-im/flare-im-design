<script setup lang="ts">
import { computed } from "vue";
import { DownloadOutline } from "../../shared/icon-glyphs";
import { flareIcons } from "../../shared/icons";
import { useResolvedMediaUrl } from "../../composables/useMediaResolver";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { downloadUrlWithFileName } from "../../utils/browserDownload";
import { flareImageGalleryAlt, flareImageGalleryRequest, type FlareImageGalleryItem } from "../../utils/imageGallery";
import { imageGroupItemFileName, imageGroupItemThumbnailRequest, imageThumbnailRequest } from "../../utils/imageRequests";
import { formatMessageTime, timelineDateLabel } from "../../shared/timeline-label";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import type { TimelineImageGallery } from "./timelineImageGallery";

// The full-screen preview of a message list's gallery: one picture at a time, at the address its body resolved —
// or resolved here when its body is not drawn — with the download its body offers. An album's picture is always
// saved by the browser, as its album saves it.
const props = defineProps<{ gallery: TimelineImageGallery }>();
const { t, locale } = useFlareI18n();

const current = computed(() => {
  const at = props.gallery.position.value;
  return at == null ? null : props.gallery.pictures.value[at] ?? null;
});
const entry = computed(() => (current.value ? props.gallery.entry(current.value) : undefined));
const request = computed(() => (current.value && !entry.value?.fullUrl ? flareImageGalleryRequest(current.value) : null));
const resolved = useResolvedMediaUrl(request);
const src = computed(() => entry.value?.fullUrl || resolved.url.value);
const alt = computed(() => entry.value?.alt || (current.value ? flareImageGalleryAlt(current.value) : "") || t("mediaMessage.image"));
const download = computed<(() => void) | null>(() => {
  if (entry.value) return entry.value.download;
  const item = current.value;
  const url = src.value;
  if (item?.kind !== "imageGroupItem" || !url) return null;
  return () => void downloadUrlWithFileName(url, imageGroupItemFileName(item.image, item.index));
});
const reveal = computed(() => entry.value?.reveal ?? null);
const primaryIcon = computed(() => (reveal.value ? flareIcons.folder : download.value ? DownloadOutline : undefined));
const primaryTitle = computed(() =>
  reveal.value ? t("common.showInFolder") : download.value ? t("media.downloadImage") : "",
);
function primaryAction(): void {
  if (reveal.value) reveal.value();
  else download.value?.();
}
// P6-9: who sent the picture on screen and when, from its own message.
const message = computed(() => (current.value ? props.gallery.messageOf(current.value) : undefined));
const author = computed(() => String(message.value?.senderDisplayName ?? "").trim() || message.value?.senderId || "");
const timeLabel = computed(() => {
  const at = message.value?.createdAt;
  if (!at) return "";
  const day = timelineDateLabel(at, locale.value, { today: t("common.today"), yesterday: t("common.yesterday") });
  return `${day} ${formatMessageTime(at, locale.value)}`;
});
// A thumbnail is what its body drew, else a thumbnail address the message carries; none is a placeholder. The
// strip never asks the host's resolver, so a long gallery opens without a lookup per picture.
function thumbnailOf(item: FlareImageGalleryItem): string {
  const drawn = props.gallery.entry(item)?.fullUrl;
  if (drawn) return drawn;
  const request = item.kind === "image"
    ? imageThumbnailRequest(item.image, item.messageId)
    : imageGroupItemThumbnailRequest(item.image, item.index, item.messageId);
  return request?.url ?? "";
}
const thumbnails = computed(() => props.gallery.pictures.value.map(thumbnailOf));

const show = computed({
  get: () => current.value != null,
  set: (open: boolean) => {
    if (!open) props.gallery.close();
  },
});
</script>

<template>
  <ImagePreviewModal
    v-model:show="show"
    :image-src="src"
    :loading="!src && resolved.loading.value"
    :alt="alt"
    :gallery-index="gallery.position.value ?? undefined"
    :gallery-count="gallery.pictures.value.length"
    :author="author"
    :time-label="timeLabel"
    :thumbnails="thumbnails"
    :primary-action-icon="primaryIcon"
    :primary-action-title="primaryTitle"
    :primary-action-disabled="Boolean(entry?.downloading)"
    :downloading="Boolean(entry?.downloading)"
    @primary-action="primaryAction"
    @previous="gallery.page(-1)"
    @next="gallery.page(1)"
    @select="gallery.show($event)"
  />
</template>
