<script setup lang="ts">
import { computed, getCurrentInstance, onBeforeUnmount, ref, watch } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";

type AssetUrlLoader = () => Promise<string | undefined>;

// Presentational large-emoji body. Contract prop: `emoji` (a unicode glyph).
// Vue-only additions used by the timeline dispatcher for emoji-pack assets: `loadSrc`
// (async asset resolver) and `fallbackText` (bracket form when the pack key is unknown).
const props = withDefaults(
  defineProps<{ emoji?: string; loadSrc?: AssetUrlLoader; fallbackText?: string; alt?: string; animated?: boolean }>(),
  { emoji: "🎉", fallbackText: "", alt: "", animated: true },
);
const emit = defineEmits<{ (e: "click"): void }>();
const instance = getCurrentInstance();
const interactive = computed(() => Boolean(instance?.vnode.props?.onClick));
const resolvedSrc = ref("");
const side = flareDesignTokens.sizes.component.messageStickerSize;
let generation = 0;
watch(() => props.loadSrc, async (loader) => {
  const current = ++generation;
  resolvedSrc.value = "";
  const url = (await loader?.())?.trim() ?? "";
  if (current === generation) resolvedSrc.value = url;
}, { immediate: true });
onBeforeUnmount(() => { generation += 1; });
</script>
<template>
  <component :is="interactive ? 'button' : 'div'" class="fm-emoji" :type="interactive ? 'button' : undefined" @click="interactive && emit('click')">
    <img v-if="loadSrc && animated && resolvedSrc" class="fm-emoji__thumb" :style="{ width: side, height: side }" :src="resolvedSrc" :alt="alt" loading="lazy" decoding="async" />
    <span v-else-if="fallbackText" class="fm-emoji__fallback">{{ fallbackText }}</span>
    <span v-else>{{ emoji }}</span>
  </component>
</template>
<style scoped>
.fm-emoji { display: inline-flex; justify-content: center; border: none; background: none; padding: 0; font-size: 40px; line-height: 1; color: inherit; }
button.fm-emoji { cursor: pointer; }
.fm-emoji__thumb { font-size: var(--flare-size-font-size-lg); object-fit: contain; }
.fm-emoji__fallback { display: inline-flex; max-width: 100%; min-width: 0; overflow-wrap: anywhere; font-size: var(--flare-size-font-size-3xl); color: var(--flare-color-text-secondary); line-height: 1.35; text-align: center; }
</style>
