<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { bodyImageCopyTarget, imageCopyAction, sameCopyImageTarget, type CopyImageTarget } from "../../shared/contracts/image-copy";
import type { MessageMenuConfig } from "../../shared/config/messageMenu";
import { CloseOutline, DownloadOutline } from "../../shared/icon-glyphs";
import { flareIcons } from "../../shared/icons";
import { useResolvedMediaUrl } from "../../composables/useMediaResolver";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { downloadUrlWithFileName } from "../../utils/browserDownload";
import { imageInfoIsMotion } from "../../utils/motionImage";
import { flareImageGalleryAlt, flareImageGalleryRequest, type FlareImageGalleryItem } from "../../utils/imageGallery";
import { imageGroupItemFileName, imageGroupItemRequest, imageGroupItemThumbnailRequest, imageThumbnailRequest } from "../../utils/imageRequests";
import { imagePictureHints } from "../../utils/imageFrame";
import { formatMessageTime, timelineDateLabel } from "../../shared/timeline-label";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import type { TimelineImageGallery } from "./timelineImageGallery";

// The full-screen preview of a message list's gallery: one picture at a time, at the address its body resolved —
// or resolved here when its body is not drawn. Save actions follow the visible picture.
const props = defineProps<{ gallery: TimelineImageGallery; menuConfig?: MessageMenuConfig; currentUserId?: string }>();
const { t, locale } = useFlareI18n();

const current = computed(() => {
  const at = props.gallery.position.value;
  return at == null ? null : props.gallery.pictures.value[at] ?? null;
});
const entry = computed(() => (current.value ? props.gallery.entry(current.value) : undefined));
const message = computed(() => current.value ? props.gallery.messageOf(current.value) : undefined);
const original = computed(() => current.value && flareImageGalleryRequest(current.value));
function currentCopyAction() {
  const item = current.value;
  const source = props.menuConfig?.imageCopy;
  return item && imageCopyAction(source, bodyImageCopyTarget(source, item.messageId, item.index));
}
const copyAction = computed(currentCopyAction);
function copyImage(target: CopyImageTarget) {
  const action = currentCopyAction();
  if (action?.state === "available" && sameCopyImageTarget(target, action.target)) {
    props.menuConfig?.imageCopy?.onCopyImage(target);
  }
}
const retrying = ref(false);
watch(current, () => { retrying.value = false; });
watch(() => props.currentUserId, () => props.gallery.close());
const request = computed(() => {
  if (retrying.value && original.value) return { ...original.value, skipLocalPreview: true };
  return !entry.value?.fullUrl ? original.value : null;
});
const resolved = useResolvedMediaUrl(request);
function retryOriginal() {
  retrying.value = true;
  resolved.retry();
}
const src = computed(() => (!retrying.value && entry.value?.fullUrl) || resolved.url.value);
const alt = computed(() => {
  const text = entry.value?.alt || (current.value ? flareImageGalleryAlt(current.value) : "") || t("mediaMessage.image");
  return imageInfoIsMotion(current.value?.image) && !text.includes(t("imageAnimated")) ? text + " " + t("imageAnimated") : text;
});
const transfer = computed(() => message.value && props.menuConfig?.mediaSave?.(message.value,
  current.value?.kind === "imageGroupItem" ? current.value.index : undefined));
const canSave = computed(() => message.value && props.menuConfig?.availability?.(message.value)?.canSave !== false);
const busy = computed(() => transfer.value?.downloading ?? Boolean(entry.value?.downloading));
const download = computed<(() => void) | null>(() => {
  if (props.menuConfig?.mediaSave) return canSave.value && !transfer.value?.saved ? transfer.value?.run ?? null : null;
  if (entry.value?.download) return entry.value.download;
  const item = current.value;
  const url = src.value;
  if (item?.kind !== "imageGroupItem" || !url) return null;
  return () => void downloadUrlWithFileName(url, imageGroupItemFileName(item.image, item.index));
});
const reveal = computed(() => props.menuConfig?.mediaSave
  ? (canSave.value && transfer.value?.saved ? transfer.value.run : null) : entry.value?.reveal ?? null);
const primaryIcon = computed(() => transfer.value?.cancel ? CloseOutline : (reveal.value ? flareIcons.folder : download.value ? DownloadOutline : undefined));
const primaryTitle = computed(() =>
  transfer.value?.cancel ? t("media.cancelSave") : reveal.value ? t("common.showInFolder") : download.value ? t("media.downloadImage") : "",
);
function primaryAction(): void {
  if (transfer.value?.cancel) transfer.value.cancel();
  else if (reveal.value) reveal.value();
  else download.value?.();
}
// P6-9: who sent the picture on screen and when, from its own message.
const author = computed(() => String(message.value?.senderDisplayName ?? "").trim() || message.value?.senderId || "");
const timeLabel = computed(() => {
  const at = message.value?.createdAt;
  if (!at) return "";
  const day = timelineDateLabel(at, locale.value, { today: t("common.today"), yesterday: t("common.yesterday") });
  return `${day} ${formatMessageTime(at, locale.value)}`;
});
// A thumbnail is what its body drew, else a thumbnail address the message carries, else the core's blurred
// placeholder; none is an icon. The strip never asks the host's resolver, so a long gallery opens without a lookup
// per picture.
function thumbnailOf(item: FlareImageGalleryItem): string {
  const drawn = props.gallery.entry(item)?.thumbnail || props.gallery.entry(item)?.fullUrl;
  if (drawn) return drawn;
  const request = item.kind === "image"
    ? imageThumbnailRequest(item.image, item.messageId)
    : imageGroupItemThumbnailRequest(item.image, item.index, item.messageId)
      ?? imageGroupItemRequest(item.image, item.index, item.messageId);
  return request?.url || imagePictureHints(item.image).placeholder;
}
const thumbnails = computed(() => props.gallery.pictures.value.map(thumbnailOf));
// Drawn under the full-size picture until it loads: the strip's thumbnail of the picture on screen.
const thumbnail = computed(() => {
  const at = props.gallery.position.value;
  return at == null ? undefined : thumbnails.value[at] || undefined;
});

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
    :reload-key="resolved.revision.value"
    :loading="!src && resolved.loading.value"
    :alt="alt"
    :gallery-index="gallery.position.value ?? undefined"
    :gallery-count="gallery.pictures.value.length"
    :author="author"
    :file-name="transfer?.fileName"
    :thumbnail="thumbnail"
    :retry-original="original?.fileId && original.kind !== 'imageThumbnail' ? retryOriginal : undefined"
    :time-label="timeLabel"
    :thumbnails="thumbnails"
    :copy-action="copyAction || undefined"
    @copy-image="copyImage"
    :primary-action-icon="primaryIcon"
    :primary-action-title="primaryTitle"
    :primary-action-disabled="busy && !transfer?.cancel"
    :downloading="busy"
    @primary-action="primaryAction"
    @previous="gallery.page(-1)"
    @next="gallery.page(1)"
    @select="gallery.show($event)"
  />
</template>
