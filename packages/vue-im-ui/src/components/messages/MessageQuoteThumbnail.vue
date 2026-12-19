<script lang="ts">
import type { ComputedRef, InjectionKey } from "vue";
import type { ImageCopySource, QuotedImagePreview } from "../../shared/contracts/image-copy";

export const quoteImagePreviewKey: InjectionKey<ComputedRef<{
  image: QuotedImagePreview;
  source?: ImageCopySource;
} | undefined>> = Symbol("quoteImagePreview");
</script>

<script setup lang="ts">
import { computed, inject, ref, watch } from "vue";
import { useLongPress } from "../../composables/useLongPress";
import { imageCopyAction, sameCopyImageTarget, type CopyImageTarget } from "../../shared/contracts/image-copy";
import type { FlareActionItem } from "../../shared/contracts/action-menu";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareIcon from "../general/FlareIcon.vue";

const props = defineProps<{ locate?: () => void }>();
const projection = inject(quoteImagePreviewKey, undefined);
const image = computed(() => projection?.value?.image);
const source = computed(() => projection?.value?.source);
const action = computed(() => imageCopyAction(source.value, image.value?.target));
const { t } = useFlareI18nOptional();
const thumb = ref<HTMLElement | null>(null);
const open = ref(false);
let openedTarget: CopyImageTarget | undefined;
const items = computed<FlareActionItem<string>[]>(() => [
  ...(action.value ? [{
    id: "copyImage", icon: "copy",
    label: t(action.value.state === "preparing" ? "media.imageCopyPreparing" : "common.copy"),
    enabled: action.value.state === "available",
  }] : []),
  ...(source.value?.onSaveQuotedImage ? [{ id: "save", icon: "download", label: t("media.downloadImage") }] : []),
  ...(props.locate ? [{ id: "locate", icon: "locate", label: t("media.locateQuotedImage") }] : []),
]);
watch(image, (next, before) => {
  if (!sameCopyImageTarget(next?.target, before?.target)) open.value = false;
});
watch(items, next => {
  if (!next.length) open.value = false;
});

function showMenu() {
  if (!image.value || !items.value.length) return;
  openedTarget = image.value.target;
  open.value = true;
}
useLongPress(thumb, { enabled: () => items.value.length > 0,
  source: () => JSON.stringify(image.value?.target), onLongPress: showMenu });

function activate() {
  const target = image.value?.target;
  if (target && source.value?.onOpenQuotedImage) source.value.onOpenQuotedImage(target);
  else showMenu();
}
function onMenuKey(event: KeyboardEvent) {
  if (event.defaultPrevented || event.isComposing || !items.value.length) return;
  if (event.key !== "ContextMenu" && !(event.shiftKey && event.key === "F10")) return;
  event.preventDefault();
  event.stopPropagation();
  showMenu();
}
function select(id: string) {
  const target = image.value?.target;
  if (!target || !sameCopyImageTarget(target, openedTarget)) return;
  if (id === "copyImage" && imageCopyAction(source.value, target)?.state === "available") {
    source.value?.onCopyImage(target);
  } else if (id === "save") {
    source.value?.onSaveQuotedImage?.(target);
  } else if (id === "locate") {
    props.locate?.();
  }
}
</script>

<template>
  <div v-if="image" ref="thumb" class="quote-image-thumb" data-quote-image
    @touchstart.stop @touchend.stop @contextmenu.prevent.stop="showMenu" @dblclick.stop>
    <FlareActionMenu v-model:open="open" :items="items" :label="t('media.quotedImage')" trigger="manual" @select="select">
      <button type="button" :aria-label="t('media.quotedImage')"
        :disabled="!source?.onOpenQuotedImage && !items.length" @click.stop="activate" @keydown="onMenuKey">
        <img v-if="image.previewUrl" :src="image.previewUrl" alt="" referrerpolicy="no-referrer" draggable="false" />
        <FlareIcon v-else name="image" />
        <span v-if="image.additionalImages" aria-hidden="true">+{{ image.additionalImages }}</span>
      </button>
    </FlareActionMenu>
  </div>
</template>

<style scoped>
.quote-image-thumb { flex: none; }
.quote-image-thumb button {
  position: relative;
  display: grid;
  place-items: center;
  min-inline-size: var(--flare-size-layout-touch-target);
  min-block-size: var(--flare-size-layout-touch-target);
  padding: 0;
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  color: inherit;
  background: transparent;
  cursor: pointer;
}
.quote-image-thumb button:focus-visible { outline: 2px solid var(--flare-color-border-selected); }
.quote-image-thumb img {
  display: block;
  width: var(--flare-size-layout-touch-target-min);
  height: var(--flare-size-layout-touch-target-min);
  object-fit: cover;
  border-radius: var(--flare-size-radius-sm);
}
.quote-image-thumb span {
  position: absolute;
  inset-inline-end: var(--flare-size-spacing-xs);
  inset-block-end: var(--flare-size-spacing-xs);
  padding-inline: var(--flare-size-spacing-xs);
  border-radius: var(--flare-size-radius-sm);
  background: var(--flare-color-media-stage);
  color: var(--flare-color-media-on-stage);
  font-size: var(--flare-size-font-size-xs);
}
</style>
