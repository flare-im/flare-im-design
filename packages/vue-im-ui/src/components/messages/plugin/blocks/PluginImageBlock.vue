<script setup lang="ts">
import { ref, watch } from "vue";
import FlareIcon from "../../../general/FlareIcon.vue";
import { useFlareI18nOptional } from "../../../../shared/i18n/useFlareI18n";
import {
  flarePluginImageRatio,
  flarePluginProtectedMediaSource,
  type FlarePluginImageBlock,
  type FlarePluginImageSource,
} from "../../../../shared/contracts/plugin-ui";

// A picture (vocabulary 2) at its declared aspect. The view holds no address: a package asset path or the id of a
// file the plugin uploaded privately, which the host's `resolve` turns into what it fetched (blob:, https:,
// data:image, or a Tauri host's asset:// / http://asset.localhost file address only). Until then, or when the host has nothing, the frame keeps its size and says so.
type ImageSource = string | Blob | undefined;
const props = defineProps<{
  block: FlarePluginImageBlock;
  resolve?: (source: FlarePluginImageSource) => ImageSource | Promise<ImageSource>;
  thumbnail?: boolean;
}>();
const { t } = useFlareI18nOptional();
const url = ref<string>();
const failed = ref(false);
watch(
  [() => props.block.asset, () => props.block.fileId, () => Boolean(props.resolve)],
  async (_, __, onCleanup) => {
    let active = true;
    let owned: string | undefined;
    onCleanup(() => {
      active = false;
      if (owned) URL.revokeObjectURL(owned);
    });
    url.value = undefined;
    failed.value = false;
    const source: FlarePluginImageSource = props.block.asset ? { asset: props.block.asset } : { fileId: props.block.fileId };
    if (!props.resolve || (!source.asset && !source.fileId)) {
      failed.value = true;
      return;
    }
    try {
      const answer = props.resolve(source);
      const result = typeof answer === "string" ? answer : await answer;
      if (!active) return;
      // Only URLs made here for private bytes belong to this view.
      if (result instanceof Blob) owned = URL.createObjectURL(result);
      url.value = flarePluginProtectedMediaSource(typeof result === "string" ? result : owned);
      failed.value = !url.value;
    } catch {
      if (active) failed.value = true;
    }
  },
  { immediate: true },
);
</script>

<template>
  <figure class="flare-plugin-image" :style="{ aspectRatio: String(flarePluginImageRatio(block.aspect)) }" :data-image-aspect="block.aspect">
    <img v-if="url" class="flare-plugin-image__img" :src="url" :alt="block.alt" loading="lazy" decoding="async" @error="failed = true; url = undefined" />
    <div v-else class="flare-plugin-image__placeholder" role="img" :aria-label="block.alt" :aria-busy="!failed || undefined">
      <FlareIcon name="image" :size="24" aria-hidden="true" />
      <span v-if="failed && !thumbnail" class="flare-plugin-image__note">{{ t("pluginView.imageUnavailable") }}</span>
    </div>
  </figure>
</template>

<style scoped>
.flare-plugin-image {
  position: relative;
  width: 100%;
  margin: 0;
  overflow: hidden;
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-tertiary);
}
.flare-plugin-image__img { display: block; width: 100%; height: 100%; object-fit: cover; }
.flare-plugin-image__placeholder {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--flare-size-spacing-xs);
  width: 100%;
  height: 100%;
  color: var(--flare-color-text-tertiary);
}
.flare-plugin-image__note { font-size: var(--flare-size-font-size-sm); }
</style>
