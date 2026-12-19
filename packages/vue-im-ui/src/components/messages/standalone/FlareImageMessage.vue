<script setup lang="ts">
import { computed, ref, watch } from "vue";
import ImageBadge from "./ImageBadge.vue";
import MsgIcon from "./MsgIcon.vue";
import FlareIcon from "../../general/FlareIcon.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import MessagePicture from "./MessagePicture.vue";

// Presentational — emits `click`; the host opens the full-size viewer. A fixed
// `width` × `height` crops the thumbnail; give `maxWidth` / `maxHeight` instead
// to size within bounds preserving aspect (how the timeline dispatcher renders
// it). A failed load shows a placeholder and the next tap retries the load
// instead of emitting `click`. A new `src` keeps the last picture drawn until it
// loads; `placeholder` is drawn only until the first picture has.
const props = withDefaults(
  defineProps<{
    src?: string;
    width?: number;
    height?: number;
    maxWidth?: number | string;
    maxHeight?: number | string;
    alt?: string;
    badge?: string;
    loading?: boolean;
    /**
     * In the flexible mode: the frame's width / height, reserved before the picture loads so the timeline does not
     * jump (`spec/image-frame-vectors.json`); the picture then fills it. Omitted, the frame follows the picture.
     */
    aspectRatio?: number;
    /** The core's blurred placeholder (a `data:image/` URL), stretched over the frame until a picture has loaded. */
    placeholder?: string;
    /** Vertical alignment when a tall stitched picture is cropped (`top` avoids cutting off the header). */
    cropAlign?: "center" | "top";
  }>(),
  { src: "", width: 132, height: 92, alt: "", badge: "", loading: false, cropAlign: "center" },
);
const emit = defineEmits<{ click: []; "load-error": [url: string]; retry: [] }>();
const { t } = useFlareI18nOptional();

const failed = ref(false);
const retryKey = ref(0);
watch(
  () => props.src,
  () => {
    failed.value = false;
    retryKey.value = 0;
  },
);

const flexible = computed(() => props.maxWidth != null || props.maxHeight != null);
const framed = computed(() => flexible.value && Boolean(props.aspectRatio && props.aspectRatio > 0));
const css = (value: number | string | undefined) => (typeof value === "number" ? `${value}px` : value);
const sizeStyle = computed(() =>
  flexible.value
    ? {
        "--fm-img-max-w": css(props.maxWidth) ?? "100%",
        "--fm-img-max-h": css(props.maxHeight) ?? "none",
        ...(framed.value ? { aspectRatio: String(props.aspectRatio) } : {}),
      }
    : { width: `${props.width}px`, height: `${props.height}px` },
);
const showImage = computed(() => Boolean(props.src) && !failed.value);
const placeholderText = computed(() => {
  if (props.loading) return t("mediaMessage.loading");
  if (failed.value) return t("mediaMessage.imageFailed");
  return "";
});
const label = computed(() => {
  const base = props.alt || t("mediaMessage.image");
  if (failed.value) return `${base}, ${placeholderText.value}, ${t("mediaMessage.reloadImage")}`;
  return placeholderText.value ? `${base}, ${placeholderText.value}` : base;
});

function onClick(): void {
  if (failed.value) {
    failed.value = false;
    retryKey.value += 1;
    emit("retry");
    return;
  }
  emit("click");
}
</script>
<template>
  <button
    type="button"
    class="fm-img"
    :class="{ 'fm-img--flex': flexible, 'fm-img--framed': framed, 'fm-img--failed': failed, 'fm-img--crop-top': cropAlign === 'top' }"
    :style="sizeStyle"
    :aria-label="label"
    @click="onClick"
  >
    <!-- Keyed by retries only: a new src on the same element keeps the old picture on screen until it loads. -->
    <MessagePicture
      :key="retryKey"
      :src="showImage ? src : ''"
      :alt="alt"
      :placeholder="failed ? '' : placeholder"
      @error="failed = true; emit('load-error', src)"
    >
      <span class="ph">
        <MsgIcon name="image" size="lg" />
        <small v-if="placeholderText">{{ placeholderText }}</small>
        <span v-if="failed" class="fm-img__reload">
          <FlareIcon name="rotate" size="sm" />{{ t("mediaMessage.reloadImage") }}
        </span>
      </span>
    </MessagePicture>
    <ImageBadge v-if="badge && showImage">{{ badge }}</ImageBadge>
  </button>
</template>
<style scoped>
.fm-img { position: relative; padding: 0; border: none; border-radius: var(--flare-size-radius-card); overflow: hidden; background: var(--flare-color-bg-tertiary); display: grid; place-items: center; color: var(--flare-color-text-tertiary); cursor: pointer; }
.fm-img :deep(img) { display: block; width: 100%; height: 100%; object-fit: cover; }
.fm-img:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.fm-img--flex { width: auto; height: auto; min-width: min(96px, 100%); min-height: 48px; max-width: min(var(--fm-img-max-w), 100%); }
.fm-img--flex :deep(img) { width: auto; height: auto; min-height: 48px; max-width: 100%; max-height: var(--fm-img-max-h); object-fit: contain; }
.fm-img--framed { min-height: 48px; max-height: var(--fm-img-max-h); }
.fm-img--framed :deep(img) { width: 100%; height: 100%; min-height: 0; max-height: none; object-fit: cover; }
.fm-img--crop-top :deep(img) { object-position: top center; }
.fm-img--failed { max-width: min(100%, var(--flare-size-component-failed-image-width)); max-height: var(--flare-size-component-failed-image-height); }
.fm-img--failed.fm-img--flex {
  width: min(var(--fm-img-max-w), var(--flare-size-component-failed-image-width), 100%);
  height: var(--flare-size-component-failed-image-height);
  min-width: 0;
  min-height: 0;
  aspect-ratio: auto !important;
}
.ph { display: grid; place-items: center; gap: var(--flare-size-spacing-2xs); padding: var(--flare-size-spacing-md); color: var(--flare-color-text-secondary); }
.fm-img__reload { display: inline-flex; align-items: center; gap: var(--flare-size-spacing-xs); color: var(--flare-color-primary-text); font-size: var(--flare-size-font-size-sm); }
.ph small { font-size: var(--flare-size-font-size-xs); color: var(--flare-color-text-tertiary); text-align: center; }
</style>
