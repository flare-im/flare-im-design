<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from "vue";
import { FlareImagePreview, useFlareI18n } from "@flareim/design-vue";

const props = defineProps<{
  /** Reads one pending engine request. The returned bytes are owned by the viewer. */
  read: () => Promise<{ contentType: string; bytes: number[] }>;
}>();
const emit = defineEmits<{ opened: []; unavailable: []; close: [] }>();
const { t } = useFlareI18n();
const url = ref("");
const visible = ref(true);
const imageTypes = new Set(["image/jpeg", "image/png", "image/webp", "image/gif", "image/avif"]);
let opened = false;

function release(): void {
  if (url.value) URL.revokeObjectURL(url.value);
  url.value = "";
}
function finish(reason: "close" | "unavailable"): void {
  if (!visible.value) return;
  visible.value = false;
  release();
  if (reason === "close") emit("close");
  else emit("unavailable");
}
function show(): void {
  if (!visible.value || opened) return;
  opened = true;
  emit("opened");
}
function visibilityChanged(): void {
  if (document.hidden) finish("close");
}
function pageHidden(): void { finish("close"); }
async function load(): Promise<void> {
  try {
    const { contentType, bytes } = await props.read();
    try {
      if (!visible.value) return;
      if (!imageTypes.has(contentType) || bytes.length === 0 || bytes.length > 4 * 1024 * 1024) {
        finish("unavailable");
        return;
      }
      const buffer = Uint8Array.from(bytes);
      try { url.value = URL.createObjectURL(new Blob([buffer], { type: contentType })); }
      finally { buffer.fill(0); }
    } finally { bytes.fill(0); }
  } catch {
    finish("unavailable");
  }
}
onMounted(() => {
  document.addEventListener("visibilitychange", visibilityChanged);
  window.addEventListener("pagehide", pageHidden);
  visibilityChanged();
  if (visible.value) void load();
});
onBeforeUnmount(() => {
  visible.value = false;
  document.removeEventListener("visibilitychange", visibilityChanged);
  window.removeEventListener("pagehide", pageHidden);
  release();
});
</script>

<template>
  <FlareImagePreview :show="visible" :image-src="url" :loading="!url"
    :alt="t('pluginView.protectedMedia.view')" protected-content
    @loaded="show" @failed="finish('unavailable')" @update:show="finish('close')" />
</template>
