<script setup lang="ts">
import { computed, ref, watch } from "vue";
import MessagePicture from "./MessagePicture.vue";
import ImageBadge from "./ImageBadge.vue";
import MsgIcon from "./MsgIcon.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { flareImageGroupLayout } from "../../../utils/imageGroupLayout";
import {
  IMAGE_FRAME_MAX_HEIGHT,
  IMAGE_FRAME_MAX_WIDTH,
  imageFrameSize,
  resolveTimelineAlbumMaxWidth,
} from "../../../utils/imageFrame";
import { injectTimelineImageMetrics } from "../timelineImageMetrics";

/** One image of an album, as the body draws it. */
export interface FlareImageGroupItem {
  /** The full-size image. */
  src?: string;
  /** A smaller image to draw in the tile; `src` when there is none. */
  thumbnailSrc?: string;
  /** Pixel dimensions and the blurred image data URL from the core. */
  width?: number;
  height?: number;
  placeholder?: string;
  animated?: boolean;
  /** What the image shows, in words. */
  alt?: string;
}

/**
 * image group — an album: tiles laid out by the shared rule (`spec/image-group-layout-vectors.json`),
 * the last drawn tile reading `+N` when the album holds more images than tiles, and the album's description
 * under them. Presentational: a tile emits `open` with its image's index and the host decides what opens —
 * one image, or the conversation's gallery. A host that resolves its images itself draws each tile through
 * the `image` slot; the tile keeps its button, label and `+N` cover either way.
 */
const props = withDefaults(defineProps<{
  images?: readonly FlareImageGroupItem[];
  description?: string;
  self?: boolean;
}>(), { images: () => [], description: "", self: false });
const emit = defineEmits<{ (e: "open", index: number): void }>();
const { t } = useFlareI18nOptional();

const timelineMetrics = injectTimelineImageMetrics();
const effectiveMaxWidth = computed(() => timelineMetrics?.value.maxWidth ?? IMAGE_FRAME_MAX_WIDTH);
const effectiveMaxHeight = computed(() => timelineMetrics?.value.maxHeight ?? IMAGE_FRAME_MAX_HEIGHT);
const viewportHeight = computed(() => timelineMetrics?.value.viewportHeight ?? 0);

const count = computed(() => props.images.length);
const layout = computed(() => flareImageGroupLayout(count.value));
const tiles = computed(() => props.images.slice(0, layout.value.visible));

const singleLoaded = ref(false);
watch(
  () => [count.value, props.images[0]?.thumbnailSrc, props.images[0]?.src, props.images[0]?.width, props.images[0]?.height],
  () => { singleLoaded.value = false; },
);

const singleFrame = computed(() => {
  if (count.value !== 1) return null;
  const image = props.images[0];
  if (!image) return null;
  return imageFrameSize(effectiveMaxWidth.value, image.width, image.height, effectiveMaxHeight.value);
});

const ALBUM_GRID_GAP_PX = 4;
const ALBUM_ADJACENT_RESERVE_PX = 72;

const albumStyle = computed(() => {
  if (count.value === 1 && singleFrame.value) {
    return { "--fm-album-width": `min(${Number(singleFrame.value.width.toFixed(2))}px, 75cqw)` };
  }
  if (count.value > 1 && effectiveMaxHeight.value < 180) {
    let shrunk = resolveTimelineAlbumMaxWidth(
      Math.min(IMAGE_FRAME_MAX_WIDTH, effectiveMaxWidth.value),
      effectiveMaxHeight.value,
      viewportHeight.value || null,
    );
    const cols = count.value === 3 ? 2 : layout.value.columns;
    const rows = count.value === 3 ? 2 : Math.ceil(layout.value.visible / cols);
    if (rows === cols && viewportHeight.value > 0) {
      const headroomCap = Math.max(48, Math.floor(viewportHeight.value - ALBUM_ADJACENT_RESERVE_PX));
      if (shrunk >= headroomCap - cols) {
        const gaps = ALBUM_GRID_GAP_PX * (cols - 1);
        const tilePx = Math.max(1, Math.floor((shrunk - gaps) / cols));
        shrunk = tilePx * cols + gaps;
      }
    }
    return { "--fm-album-width": `min(${Number(shrunk.toFixed(2))}px, 72vw)` };
  }
  return undefined;
});

function tileStyle(index: number): Record<string, string> {
  if (count.value === 3 && index === 0) return { aspectRatio: "2.5" };
  if (count.value === 1 && singleFrame.value) {
    return {
      aspectRatio: String(singleFrame.value.width / singleFrame.value.height),
      maxHeight: `${Number(singleFrame.value.height.toFixed(2))}px`,
    };
  }
  return { aspectRatio: "1" };
}

const isSingleTallCropped = (index: number) => count.value === 1 && index === 0 && Boolean(singleFrame.value?.tallCropped);
const showSingleLongIndicators = (index: number) => isSingleTallCropped(index) && singleLoaded.value;

const covered = (index: number) => layout.value.more > 0 && index === layout.value.visible - 1;
const label = (index: number) =>
  covered(index)
    ? t("message.imageGroupItemMore", { index: index + 1, count: count.value, more: layout.value.more })
    : t("message.imageGroupItem", { index: index + 1, count: count.value });

function tileAriaLabel(image: FlareImageGroupItem, index: number): string {
  const parts = [label(index)];
  if (image.animated) parts.push(t("imageAnimated"));
  if (isSingleTallCropped(index)) parts.push(t("mediaMessage.longImage"));
  return parts.join(" ");
}

function tileBadge(image: FlareImageGroupItem, index: number): string {
  if (image.animated) return t("imageAnimated");
  if (showSingleLongIndicators(index)) return t("mediaMessage.longImage");
  return "";
}

function onTileLoaded(index: number): void {
  if (count.value === 1 && index === 0) singleLoaded.value = true;
}

function onTileError(index: number): void {
  if (count.value === 1 && index === 0) singleLoaded.value = false;
}

function onTileLoadCapture(event: Event, index: number): void {
  if (count.value === 1 && index === 0 && event.target instanceof HTMLImageElement) {
    singleLoaded.value = true;
  }
}

function onTileErrorCapture(event: Event, index: number): void {
  if (count.value === 1 && index === 0 && event.target instanceof HTMLImageElement) {
    singleLoaded.value = false;
  }
}
</script>

<template>
  <div v-if="count" class="fm-album" :class="{ 'is-self': self }" :style="albumStyle" role="group" :aria-label="t('message.imageGroupLabel', { count })">
    <div class="fm-album__grid" :class="{ 'fm-album__grid--single': count === 1, 'fm-album__grid--featured': count === 3 }" :style="{ '--fm-album-columns': String(count === 3 ? 2 : layout.columns) }">
      <div v-for="(image, index) in tiles" :key="index" class="fm-album__tile"
        :class="{ 'fm-album__tile--crop-top': isSingleTallCropped(index) }"
        :data-album-index="index"
        :style="tileStyle(index)"
        @load.capture="onTileLoadCapture($event, index)"
        @error.capture="onTileErrorCapture($event, index)">
        <slot name="image" :image="image" :index="index" :on-loaded="() => onTileLoaded(index)" :on-error="() => onTileError(index)">
          <MessagePicture :key="image.thumbnailSrc || image.src" :tile="image"
            :src="image.thumbnailSrc || image.src" :fallback-src="image.src" :alt="image.alt" :placeholder="image.placeholder"
            @loaded="onTileLoaded(index)" @error="onTileError(index)">
            <span class="fm-album__placeholder"><MsgIcon name="image" size="lg" /></span>
          </MessagePicture>
        </slot>
        <span v-if="showSingleLongIndicators(index)" class="fm-album__long-fade" aria-hidden="true" />
        <button type="button" class="fm-album__open" :aria-label="tileAriaLabel(image, index)" @click="emit('open', index)">
          <span v-if="covered(index)" class="fm-album__more" aria-hidden="true">+{{ layout.more }}</span>
        </button>
        <ImageBadge v-if="tileBadge(image, index)">{{ tileBadge(image, index) }}</ImageBadge>
      </div>
    </div>
    <p v-if="description.trim()" class="fm-album__description">{{ description.trim() }}</p>
  </div>
</template>

<style scoped>
.fm-album {
  display: inline-flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-2xs);
  width: var(--fm-album-width, min(var(--flare-component-media-image-max-width), 72vw));
  max-width: 100%;
}
.fm-album__grid {
  display: grid;
  grid-template-columns: repeat(var(--fm-album-columns), minmax(0, 1fr));
  gap: var(--flare-size-spacing-xs);
  overflow: hidden;
  border-radius: var(--flare-size-radius-lg);
}
.fm-album__grid--featured .fm-album__tile:first-child {
  grid-column: 1 / -1;
}
.fm-album__tile {
  position: relative;
  overflow: hidden;
  align-self: start;
  width: 100%;
  min-height: 0;
  background: var(--flare-color-bg-tertiary);
  color: var(--flare-color-text-tertiary);
}
.fm-album__grid--single .fm-album__tile {
  min-height: 48px;
}
.fm-album__tile :deep(img),
.fm-album__tile :deep(canvas) {
  position: absolute;
  inset: 0;
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.fm-album__tile--crop-top :deep(img),
.fm-album__tile--crop-top :deep(canvas) {
  object-position: top center;
}
.fm-album__long-fade {
  position: absolute;
  inset-inline: 0;
  bottom: 0;
  height: var(--flare-size-spacing-2xl);
  background: linear-gradient(to bottom, transparent, rgb(0 0 0 / 22%));
  pointer-events: none;
}
.fm-album__placeholder {
  display: grid;
  place-items: center;
  width: 100%;
  height: 100%;
}
.fm-album__open {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  padding: 0;
  border: 0;
  background: transparent;
  cursor: zoom-in;
}
.fm-album__open:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
/* The covered last tile: its own image dimmed under the count of the images not drawn. */
.fm-album__more {
  display: grid;
  place-items: center;
  width: 100%;
  height: 100%;
  background: rgb(0 0 0 / 45%);
  color: #fff;
  font-size: var(--flare-size-font-size-2xl);
  font-weight: 700;
}
.fm-album__description {
  margin: 0;
  color: inherit;
  font-size: var(--flare-size-font-size-md);
  line-height: 1.45;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}
</style>
