<script setup lang="ts">
import { computed, getCurrentInstance, ref, watch } from "vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { useStickerMessageSize } from "./use-sticker-message-size";
import FrozenStickerThumb from "../../composer/FrozenStickerThumb/index.vue";

type AssetUrlLoader = () => Promise<string | undefined>;

// Presentational sticker body. Contract props: `emoji` (glyph fallback) and `src`.
// Vue-only additions used by the timeline dispatcher: `loadSrc` (async asset resolver),
// `animated` (play instead of showing the frozen first frame) and `fallbackText`.
const props = withDefaults(
  defineProps<{
    emoji?: string;
    src?: string;
    width?: number;
    height?: number;
    loadSrc?: AssetUrlLoader;
    animated?: boolean;
    fallbackText?: string;
    alt?: string;
  }>(),
  { emoji: "🐱", src: "", animated: false, fallbackText: "", alt: "" },
);
const emit = defineEmits<{ (e: "click"): void }>();
const instance = getCurrentInstance();
// Only a body the host listens to is a button; a sticker in the timeline is plain content.
const interactive = computed(() => Boolean(instance?.vnode.props?.onClick));
const { t } = useFlareI18nOptional();
const failureLabel = computed(() => props.fallbackText || t("stickerLoadFailed"));
const failed = ref(false);
const triedPack = ref(false);
const pack = computed(() => triedPack.value ? undefined : props.loadSrc);
function onFailed() {
  if (pack.value && props.src) triedPack.value = true;
  else failed.value = true;
}
watch(() => [props.src, props.loadSrc], () => { failed.value = triedPack.value = false; });
const hasImage = computed(() => Boolean(props.src || props.loadSrc));
const { sizeStyle, measure } = useStickerMessageSize(props);
// The pack takes precedence. A missing pack address falls through to the remote image or the failure label.
const loaded = ref("");
watch(
  () => [props.animated, props.src, pack.value] as const,
  async ([animated, , load], _previous, onCleanup) => {
    loaded.value = "";
    if (!animated || !load) return;
    let live = true;
    onCleanup(() => { live = false; });
    const url = (await load().catch(() => undefined))?.trim() ?? "";
    if (live) {
      if (url) loaded.value = url;
      else onFailed();
    }
  },
  { immediate: true },
);
const playing = computed(() => (props.animated ? pack.value ? loaded.value : props.src : ""));
</script>
<template>
  <component :is="interactive ? 'button' : 'div'" class="fm-sticker" :type="interactive ? 'button' : undefined" @click="interactive && emit('click')">
    <span v-if="failed" role="img" :aria-label="failureLabel" class="fm-sticker__fallback">{{ failureLabel }}</span>
    <img v-else-if="playing" @error="onFailed" :style="sizeStyle" :src="playing" :alt="alt" loading="lazy" decoding="async" @load="measure" />
    <FrozenStickerThumb v-else-if="hasImage && !animated" @failed="onFailed" message-size :style="sizeStyle" class="fm-sticker__thumb" :src="pack ? undefined : src" :load-src="pack" :alt="alt" object-fit="contain" @load.capture="measure" />
    <span v-else-if="hasImage" aria-busy="true"></span>
    <span v-else-if="fallbackText" role="img" :aria-label="fallbackText" class="fm-sticker__fallback">{{ fallbackText }}</span>
    <span v-else>{{ emoji }}</span>
  </component>
</template>
<style scoped>
.fm-sticker { display: inline-flex; justify-content: center; border: none; background: none; padding: 0; font-size: 72px; line-height: 1; color: inherit; }
button.fm-sticker { cursor: pointer; }
.fm-sticker img, .fm-sticker__thumb { font-size: var(--flare-size-font-size-lg); object-fit: contain; }
.fm-sticker__fallback { display: inline-flex; max-width: min(220px, 100%); min-width: 0; color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-xl); line-height: 1.35; overflow-wrap: anywhere; text-align: center; }
</style>
