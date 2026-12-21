<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { placeholderBackground } from "../../../utils/imageFrame";

const props = defineProps<{
  src?: string;
  fallbackSrc?: string;
  alt?: string;
  placeholder?: string;
  tile?: { width?: number; height?: number };
}>();
const emit = defineEmits<{ error: []; loaded: [] }>();
const failed = ref(false);
const useFallback = ref(false);
const src = computed(() => failed.value ? "" : useFallback.value ? props.fallbackSrc : props.src);
const loaded = ref(false);
const background = computed(() => loaded.value ? undefined : placeholderBackground(props.placeholder ?? ""));

// Decode only a visible tile, keeping the host's URL for the gallery.
const canvas = ref<HTMLCanvasElement>();
const width = ref(0);
const fallback = ref("");
const resize = computed(() => props.tile && src.value && fallback.value !== src.value
  && typeof createImageBitmap === "function" && typeof ResizeObserver === "function");
watch(canvas, (element, _, cleanUp) => {
  width.value = 0;
  if (!element) return;
  const size = new ResizeObserver(([entry]) => {
    width.value = Math.ceil(entry.contentRect.width * window.devicePixelRatio);
  });
  const visibility = typeof IntersectionObserver === "undefined" ? null : new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting) return;
    visibility?.disconnect();
    size.observe(element);
  });
  if (visibility) visibility.observe(element);
  else size.observe(element);
  cleanUp(() => { visibility?.disconnect(); size.disconnect(); });
});

// Bound the long edge so a tall picture cannot produce a canvas many screens high.
const portrait = computed(() => (props.tile?.height ?? 0) > (props.tile?.width ?? 0));
watch([canvas, width, src, portrait], async ([element, edge, src, tall], _, cleanUp) => {
  if (!element || !edge || !src || !resize.value) return;
  const controller = new AbortController();
  cleanUp(() => controller.abort());
  let bitmap: ImageBitmap | undefined;
  try {
    const response = await fetch(src, { signal: controller.signal, credentials: "omit", referrerPolicy: "no-referrer" });
    if (controller.signal.aborted) return;
    if (response.status === 404 || response.status === 410) {
      imageFailed();
      return;
    }
    if (!response.ok) throw new Error("Image unavailable");
    const blob = await response.blob();
    if (controller.signal.aborted) return;
    bitmap = await createImageBitmap(blob, tall ? { resizeHeight: edge } : { resizeWidth: edge });
    if (controller.signal.aborted) return;
    const context = element.getContext("2d");
    if (!context) throw new Error("Canvas unavailable");
    // Older messages can lack dimensions and some decoders ignore the requested size.
    const scale = Math.min(1, edge / Math.max(bitmap.width, bitmap.height));
    element.width = Math.ceil(bitmap.width * scale);
    element.height = Math.ceil(bitmap.height * scale);
    context.drawImage(bitmap, 0, 0, element.width, element.height);
    loaded.value = true;
    emit("loaded");
  } catch {
    // A cross-origin picture can be displayable by the browser but unreadable as a blob.
    if (!controller.signal.aborted) fallback.value = src;
  } finally {
    bitmap?.close();
  }
});
watch([() => props.src, () => props.fallbackSrc], () => {
  failed.value = false;
  useFallback.value = false;
  if (!props.src && !props.fallbackSrc) loaded.value = false;
});

function imageLoaded(): void {
  loaded.value = true;
  emit("loaded");
}

function imageFailed(): void {
  loaded.value = false;
  if (!useFallback.value && props.fallbackSrc && props.fallbackSrc !== props.src) {
    useFallback.value = true;
    return;
  }
  failed.value = true;
  emit("error");
}
</script>

<template>
  <canvas v-if="resize" ref="canvas" :style="background" :role="alt ? 'img' : 'presentation'" :aria-label="alt || undefined" />
  <img v-else-if="src" :src="src" :alt="alt ?? ''" :style="background" loading="lazy" decoding="async"
    @load="imageLoaded" @error="imageFailed" />
  <span v-else-if="background" class="ph--picture" :style="background" />
  <slot v-else />
</template>

<style scoped>
.ph--picture { display: block; width: 100%; height: 100%; }
</style>
