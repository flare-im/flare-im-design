<script setup lang="ts">
import { computed, ref, watch } from "vue";
import type { FlareImageGroupItem } from "../../standalone/FlareImageGroupMessage.vue";
import { imageGroupItemFileName, imageGroupItemRequest, imageGroupItemThumbnailRequest } from "../../../../utils/imageRequests";
import MessagePicture from "../../standalone/MessagePicture.vue";
import { useResolvedMediaUrl } from "../../../../composables/useMediaResolver";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";
import MsgIcon from "../../standalone/MsgIcon.vue";

/** What a tile learnt about its image: the full-size address the preview opens, and a file name to save it as. */
export interface ImageGroupCellResolution {
  index: number;
  fullUrl: string;
  thumbnail: string;
  fileName: string;
  alt: string;
}

// One album tile's picture: resolves the core's image ids through the host's media resolver and draws the
// thumbnail, or a placeholder while it resolves or after it fails. The tile's button, label and `+N` cover
// belong to FlareImageGroupMessage, which draws this in its `image` slot.
const props = defineProps<{
  image: Record<string, unknown>;
  index: number;
  tile: FlareImageGroupItem;
  messageId?: string;
}>();
const emit = defineEmits<{ (event: "resolved", value: ImageGroupCellResolution): void }>();
const { t } = useFlareI18n();

const failed = ref(false);
const fileName = computed(() => imageGroupItemFileName(props.image, props.index));
const fullRequest = computed(() => imageGroupItemRequest(props.image, props.index, props.messageId));
const thumbnailRequest = computed(() => imageGroupItemThumbnailRequest(props.image, props.index, props.messageId));
const resolvedThumbnail = useResolvedMediaUrl(thumbnailRequest);
const resolvedFull = useResolvedMediaUrl(fullRequest);
// The resolver retains an old URL across refreshes. A reused album slot can now refer to another picture.
const fullUrl = computed(() => resolvedFull.loading.value ? "" : resolvedFull.url.value);
const thumbnailUrl = computed(() => resolvedThumbnail.loading.value ? "" : resolvedThumbnail.url.value);
const url = computed(() => thumbnailUrl.value || fullUrl.value);

function imageFailed(): void {
  failed.value = true;
  resolvedThumbnail.fallbackFromLocal(url.value);
  resolvedFull.fallbackFromLocal(url.value);
}

watch(url, () => { failed.value = false; });
watch(
  [fullUrl, thumbnailUrl],
  ([fullUrl, thumbnail]) => emit("resolved", { index: props.index, fullUrl, thumbnail, fileName: fileName.value, alt: props.tile.alt ?? "" }),
  { immediate: true },
);
</script>

<template>
  <MessagePicture :key="url" :tile="tile" :src="failed ? '' : url" :alt="tile.alt"
    :placeholder="failed ? '' : tile.placeholder" @error="imageFailed">
    <span class="im-image-group-cell__placeholder">
      <MsgIcon name="image" :size="22" />
      <small v-if="resolvedThumbnail.loading.value || resolvedFull.loading.value">{{ t('media.loading') }}</small>
    </span>
  </MessagePicture>
</template>

<style scoped>
.im-image-group-cell__placeholder {
  display: grid;
  place-items: center;
  align-content: center;
  gap: var(--flare-size-spacing-xs);
  width: 100%;
  height: 100%;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-xs);
}
</style>
