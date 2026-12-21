<script lang="ts">
export interface FlareComposerMediaPreviewItem {
  id: string;
  kind: string;
  name: string;
  previewUrl?: string;
  mimeType?: string;
  size?: number;
}
</script>

<script setup lang="ts">
// 发送前的附件确认 —— 走组件库自己的模态面(`presentation="auto"`):手机上是底部
// 面板,指针设备上是居中弹窗。以前这里是一张写死的 naive 模态卡片,于是手机上也弹出
// 一张桌面卡片;而且它不在共用的模态栈里,滚动锁和 Escape 的层序都各算各的。
import { computed, getCurrentInstance, ref, useId, watch } from "vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareMediaUpload from "../media/FlareMediaUpload.vue";
import { vAttachmentFrame } from "../media/attachment-frame";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import FlareTextarea from "../form/FlareTextarea.vue";
import { flareIcons } from "../../shared/icons";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
const { t } = useFlareI18n();

const props = withDefaults(defineProps<{
  show: boolean;
  kind: string;
  items: readonly FlareComposerMediaPreviewItem[];
  loading?: boolean;
  /** Keep an open selection and its caption if the connection drops. */
  sendBlocked?: boolean;
  /** Seed the field when reopening a selection after a failed send. */
  initialDescription?: string;
  /** Restore read-once when reopening the same selection after a failed send. */
  initialReadOnce?: boolean;
  /** Restore 原图 when reopening the same selection after a failed send. */
  initialOriginal?: boolean;
  showDescription?: boolean;
  /** The host supports sending one still image without a caption as a single-use message. */
  allowReadOnce?: boolean;
  /**
   * The host can send pictures uncompressed: shows 原图 for images (off on a new selection, preserved on retry).
   * Its value rides on `submit`; the core compresses unless it is set.
   */
  allowOriginal?: boolean;
  notice?: string;
  error?: string;
}>(), { initialDescription: "", initialReadOnce: undefined, initialOriginal: undefined, showDescription: true });

const emit = defineEmits<{
  (event: "update:show", value: boolean): void;
  (event: "cancel"): void;
  (event: "remove", id: string): void;
  /** `readOnce`: send the one photo as a single-use message. `original`: send the pictures uncompressed (原图). */
  (event: "submit", description: string, readOnce: boolean, original: boolean): void;
}>();

const instance = getCurrentInstance();
const readOnceHintId = useId();
const canRemove = computed(() => !!instance?.vnode.props?.onRemove);
const uploadItems = computed(() => props.items.map(item => ({ ...item, state: "selected" as const, statusText: t("pluginFileSelected") })));
const description = ref(props.initialDescription);
const readOnce = ref(Boolean(props.initialReadOnce));
const original = ref(Boolean(props.initialOriginal));
const captionOpen = ref(Boolean(props.initialDescription.trim()));
const captionAutofocus = ref(false);
const mediaFailed = ref<Record<string, boolean>>({});
const previewId = ref<string | null>(null);
const isImage = (item: FlareComposerMediaPreviewItem) => item.kind === "image" || item.kind === "imageGroup";
const isVideo = (item: FlareComposerMediaPreviewItem) => item.kind === "video";
const previewImages = computed(() => props.items.filter(item => isImage(item) && item.previewUrl && !mediaFailed.value[item.id]));
const previewIndex = computed(() => previewImages.value.findIndex(item => item.id === previewId.value));
const previewItem = computed(() => previewImages.value[previewIndex.value]);
watch([() => props.show, previewItem], () => { if (!props.show || !previewItem.value) previewId.value = null; });
watch(
  () => props.items.map(item => `${item.id}:${item.previewUrl ?? ""}`).join("|"),
  () => { mediaFailed.value = {}; },
);

function markMediaFailed(id: string): void {
  mediaFailed.value = { ...mediaFailed.value, [id]: true };
}
function movePreview(offset: number) {
  const item = previewImages.value[previewIndex.value + offset];
  if (item) previewId.value = item.id;
}

const primaryItem = computed(() => props.items.length === 1 ? props.items[0] : undefined);
const primaryImageVisible = computed(() =>
  Boolean(primaryItem.value && isImage(primaryItem.value) && primaryItem.value.previewUrl && !mediaFailed.value[primaryItem.value.id]),
);
const primaryVideoVisible = computed(() =>
  Boolean(primaryItem.value && isVideo(primaryItem.value) && primaryItem.value.previewUrl && !mediaFailed.value[primaryItem.value.id]),
);
const primaryMediaFallbackReason = computed(() => {
  const item = primaryItem.value;
  if (!item) return "";
  if (isImage(item) && (!item.previewUrl || mediaFailed.value[item.id])) return t("mediaMessage.imageFailed");
  if (isVideo(item) && (!item.previewUrl || mediaFailed.value[item.id])) return t("mediaMessage.unavailableVideo");
  return "";
});

const canChooseReadOnce = computed(() => Boolean(props.allowReadOnce) && props.kind === "image" && primaryItem.value?.kind === "image");
const readOnceUnavailable = computed(() => readOnce.value && !canChooseReadOnce.value);
const showReadOnceControl = computed(() => canChooseReadOnce.value || readOnce.value);
const readOnceDisabled = computed(() =>
  props.loading || (!readOnce.value && (!!description.value.trim() || !canChooseReadOnce.value)),
);
const canChooseOriginal = computed(() => Boolean(props.allowOriginal) && (props.kind === "image" || props.kind === "imageGroup"));
const showOriginalControl = computed(() => canChooseOriginal.value && !readOnce.value);
const captionExpanded = computed(() =>
  props.showDescription && !readOnce.value && props.items.length > 0 && (captionOpen.value || !!description.value.trim()),
);
const showCaptionTrigger = computed(() =>
  props.showDescription && !readOnce.value && props.items.length > 0 && !captionExpanded.value,
);
const showControlsRow = computed(() =>
  props.items.length > 0 && (showOriginalControl.value || showReadOnceControl.value || showCaptionTrigger.value),
);
const submitDisabled = computed(() => props.sendBlocked || readOnceUnavailable.value || !props.items.length);

const title = computed(() => {
  if (props.kind === "image" || props.kind === "imageGroup") return t("composer.imageAttachmentPreview");
  if (props.kind === "video") return t("composer.videoAttachmentPreview");
  return t("composer.attachmentPreview");
});
const descriptionPlaceholder = computed(() => {
  if (props.kind === "file") return t("composer.fileCaption");
  if (props.kind === "video") return t("composer.videoCaption");
  if (props.kind === "imageGroup") return t("composer.imagesCaption");
  return t("composer.imageCaption");
});

watch(
  () => props.show,
  (open) => {
    if (!open) {
      captionAutofocus.value = false;
      return;
    }
    description.value = props.initialDescription;
    captionOpen.value = Boolean(props.initialDescription.trim());
    captionAutofocus.value = false;
    if (props.initialReadOnce !== undefined) {
      readOnce.value = props.initialReadOnce;
    }
    if (props.initialOriginal !== undefined) {
      original.value = props.initialOriginal;
    } else if (!props.error) {
      original.value = false;
    }
  },
);

function toggleReadOnce(): void {
  if (readOnceDisabled.value) return;
  readOnce.value = !readOnce.value;
}

function toggleOriginal(): void {
  if (props.loading || !showOriginalControl.value) return;
  original.value = !original.value;
}

function expandCaption(): void {
  if (props.loading || readOnce.value) return;
  captionAutofocus.value = true;
  captionOpen.value = true;
}

// 发送中不放行:scrim、Escape、平台返回键都从 FlareBottomSheet 的 dismissible 走同一条路。
function close(): void {
  if (props.loading) return;
  emit("update:show", false);
  emit("cancel");
}

function submit(): void {
  if (props.loading || submitDisabled.value) return;
  const sendOriginal = canChooseOriginal.value && !readOnce.value && original.value;
  if (readOnce.value) {
    if (canChooseReadOnce.value && !description.value.trim()) emit("submit", "", true, false);
    return;
  }
  emit("submit", props.showDescription ? description.value.trim() : "", false, sendOriginal);
}

function formatBytes(value: number): string {
  if (!Number.isFinite(value) || value <= 0) return "";
  const units = ["B", "KB", "MB", "GB"];
  let next = value;
  let index = 0;
  while (next >= 1024 && index < units.length - 1) {
    next /= 1024;
    index += 1;
  }
  return `${next >= 10 || index === 0 ? Math.round(next) : next.toFixed(1)} ${units[index]}`;
}
</script>

<template>
  <FlareBottomSheet
    :open="show"
    :title="title"
    :dismissible="!loading"
    max-height="calc(100dvh - 32px)"
    @close="close"
  >
    <div class="media-composer-preview" :aria-busy="loading || undefined">
      <div class="media-composer-preview__body">
        <FlareStatusBanner v-if="notice" :text="notice" />
        <FlareMediaUpload v-if="kind === 'imageGroup'" :items="uploadItems" layout="images" :show-picker="false"
          :title="title" :pick-label="t('pluginFileChoose')" :status-text="t('pluginFileSelected')"
          :disabled="loading" :remove-label="canRemove ? t('pluginFileRemove') : undefined" :preview-label="t('pluginFilePreview')"
          @remove="emit('remove', $event)" @preview="previewId = $event" />
        <article
          v-else-if="primaryItem"
          class="media-composer-preview__hero"
          :class="{ 'is-media': primaryImageVisible || primaryVideoVisible }"
        >
          <button
            v-if="primaryImageVisible"
            type="button"
            class="media-composer-preview__image-button"
            :aria-label="`${t('pluginFilePreview')}: ${primaryItem.name}`"
            :disabled="loading || readOnce"
            @click="previewId = primaryItem.id"
          >
            <img
              v-attachment-frame="primaryItem.previewUrl!"
              :src="primaryItem.previewUrl"
              :alt="primaryItem.name"
              @error="markMediaFailed(primaryItem.id)"
            />
          </button>
          <video
            v-else-if="primaryVideoVisible"
            :src="primaryItem.previewUrl"
            :aria-label="primaryItem.name"
            preload="metadata"
            controls
            playsinline
            @error="markMediaFailed(primaryItem.id)"
          />
          <FlareIconButton
            v-if="canRemove && (primaryImageVisible || primaryVideoVisible)"
            class="media-composer-preview__remove--overlay"
            size="sm"
            variant="tinted"
            :icon="flareIcons.close"
            :ariaLabel="`${t('pluginFileRemove')}: ${primaryItem.name}`"
            :disabled="loading"
            @click="emit('remove', primaryItem.id)"
          />
          <div v-if="!primaryImageVisible && !primaryVideoVisible" class="media-composer-preview__details">
            <FlareIcon
              :name="isImage(primaryItem) ? 'image' : isVideo(primaryItem) ? 'video' : 'file'"
              aria-hidden="true"
            />
            <div class="media-composer-preview__meta">
              <span class="media-composer-preview__filename">{{ primaryItem.name }}</span>
              <span v-if="primaryItem.mimeType || primaryItem.size" class="media-composer-preview__sub">
                <span v-if="primaryItem.mimeType">{{ primaryItem.mimeType }}</span>
                <small v-if="primaryItem.size">{{ formatBytes(primaryItem.size) }}</small>
              </span>
              <span v-if="primaryMediaFallbackReason" class="media-composer-preview__fallback" role="status">
                {{ primaryMediaFallbackReason }}
              </span>
            </div>
            <FlareIconButton
              v-if="canRemove"
              size="sm"
              variant="tinted"
              :icon="flareIcons.close"
              :ariaLabel="`${t('pluginFileRemove')}: ${primaryItem.name}`"
              :disabled="loading"
              @click="emit('remove', primaryItem.id)"
            />
          </div>
        </article>

        <div v-else-if="items.length" class="media-composer-preview__gallery">
          <article v-for="item in items" :key="item.id" class="media-composer-preview__thumb">
            <img
              v-if="isImage(item) && item.previewUrl && !mediaFailed[item.id]"
              v-attachment-frame="item.previewUrl"
              :src="item.previewUrl"
              :alt="item.name"
              @error="markMediaFailed(item.id)"
            />
            <video
              v-else-if="isVideo(item) && item.previewUrl && !mediaFailed[item.id]"
              :src="item.previewUrl"
              :aria-label="item.name"
              preload="metadata"
              controls
              playsinline
              @error="markMediaFailed(item.id)"
            />
            <div v-else class="media-composer-preview__file">
              <strong>{{ item.name }}</strong>
              <span v-if="item.mimeType">{{ item.mimeType }}</span>
              <span v-if="item.size">{{ formatBytes(item.size) }}</span>
            </div>
            <span v-if="!item.previewUrl || mediaFailed[item.id] || (!isImage(item) && !isVideo(item))" class="media-composer-preview__name">
              {{ item.name }}
            </span>
          </article>
        </div>

        <div v-if="showControlsRow" class="media-composer-preview__controls">
          <button
            v-if="showOriginalControl"
            type="button"
            role="switch"
            class="media-composer-preview__chip"
            :class="{ 'is-active': original }"
            :aria-checked="original"
            :aria-label="t('composer.originalImage')"
            :disabled="loading"
            @click="toggleOriginal"
          >
            <span class="media-composer-preview__indicator" aria-hidden="true">
              <FlareIcon v-if="original" name="check" :size="10" />
            </span>
            <span>{{ t("composer.originalImage") }}</span>
          </button>

          <button
            v-if="showReadOnceControl"
            type="button"
            role="switch"
            class="media-composer-preview__chip"
            :class="{ 'is-active': readOnce }"
            :aria-checked="readOnce"
            :aria-label="t('messageReadOnce')"
            :aria-describedby="readOnce && !readOnceUnavailable ? readOnceHintId : undefined"
            :disabled="readOnceDisabled"
            @click="toggleReadOnce"
          >
            <FlareIcon name="eye" size="sm" aria-hidden="true" />
            <span>{{ t("messageReadOnce") }}</span>
          </button>

          <button
            v-if="showCaptionTrigger"
            type="button"
            class="media-composer-preview__chip media-composer-preview__caption-trigger"
            :aria-label="descriptionPlaceholder"
            :aria-expanded="false"
            :disabled="loading"
            @click="expandCaption"
          >
            <FlareIcon name="edit" size="sm" aria-hidden="true" />
            <span>{{ descriptionPlaceholder }}</span>
          </button>
        </div>

        <p v-if="readOnce && !readOnceUnavailable" :id="readOnceHintId" class="media-composer-preview__hint">
          {{ t("messageReadOnceHint") }}
        </p>

        <FlareTextarea
          v-if="captionExpanded"
          v-model="description"
          :rows="2"
          :max-rows="4"
          :autofocus="captionAutofocus"
          :placeholder="descriptionPlaceholder"
          :aria-label="t('composer.caption')"
          :disabled="loading"
          @enter="submit"
        />

        <FlareStatusBanner v-if="sendBlocked" :text="t('composer.offlineHint')" tone="warning" />
        <FlareStatusBanner
          v-else-if="readOnceUnavailable"
          :text="`${t('messageReadOnce')} · ${t('composer.capabilityUnavailable')}`"
          tone="warning"
        />
        <FlareStatusBanner v-if="error && !sendBlocked" :text="error" tone="danger" />
      </div>

      <div class="media-composer-preview__footer">
        <FlareButton variant="secondary" :disabled="loading" @click="close">{{ t("common.cancel") }}</FlareButton>
        <FlareButton :loading="loading" :disabled="submitDisabled" @click="submit">
          {{ t("common.send") }}
        </FlareButton>
      </div>
    </div>
  </FlareBottomSheet>
  <ImagePreviewModal v-if="previewItem" :show="true" :image-src="previewItem.previewUrl!" :alt="previewItem.name"
    :loading-text="t('common.loading')" :error-text="t('mediaMessage.imageFailed')" :retry-text="t('common.retry')"
    :gallery-index="previewIndex" :gallery-count="previewImages.length" @update:show="previewId = null"
    @previous="movePreview(-1)" @next="movePreview(1)" />
</template>

<style scoped>
.media-composer-preview__body {
  display: grid;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-lg) var(--flare-size-spacing-sm);
}
.media-composer-preview__hero {
  position: relative;
  margin: 0;
  min-width: 0;
  overflow: hidden;
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
}
.media-composer-preview__image-button {
  display: block;
  width: 100%;
  padding: 0;
  border: 0;
  background: transparent;
  cursor: zoom-in;
}
.media-composer-preview__image-button:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
}
.media-composer-preview__remove--overlay {
  position: absolute;
  inset-block-start: var(--flare-size-spacing-xs);
  inset-inline-end: var(--flare-size-spacing-xs);
  z-index: 1;
}
.media-composer-preview__hero img,
.media-composer-preview__hero video {
  display: block;
  width: 100%;
  height: min(40dvh, var(--flare-size-component-media-image-max-width));
  object-fit: contain;
}
.media-composer-preview__details {
  display: flex;
  align-items: center;
  min-width: 0;
  gap: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-md);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
}
.media-composer-preview__meta {
  display: grid;
  flex: 1;
  min-width: 0;
  gap: var(--flare-size-spacing-3xs);
}
.media-composer-preview__filename {
  color: var(--flare-color-text-primary);
  font-weight: 500;
  overflow-wrap: anywhere;
}
.media-composer-preview__sub {
  display: flex;
  flex-wrap: wrap;
  gap: var(--flare-size-spacing-xs);
  color: var(--flare-color-text-secondary);
}
.media-composer-preview__sub small {
  font-size: inherit;
}
.media-composer-preview__fallback {
  color: var(--flare-color-error-text);
}
.media-composer-preview__gallery {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(148px, 100%), 1fr));
  gap: var(--flare-size-spacing-sm);
}
.media-composer-preview__thumb {
  position: relative;
  display: grid;
  grid-template-rows: 140px auto;
  min-width: 0;
  margin: 0;
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
  overflow: hidden;
}
.media-composer-preview__thumb img,
.media-composer-preview__thumb video {
  width: 100%;
  height: 140px;
  object-fit: contain;
}
.media-composer-preview__file {
  display: grid;
  align-content: center;
  gap: var(--flare-size-spacing-xs);
  padding: var(--flare-size-spacing-md);
  min-width: 0;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  overflow-wrap: anywhere;
}
.media-composer-preview__name {
  min-width: 0;
  padding: var(--flare-size-spacing-sm);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.media-composer-preview__controls {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-width: 0;
}
.media-composer-preview__chip {
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  max-width: 100%;
  min-height: var(--flare-size-layout-control-height-sm);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-md);
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-full);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  font-weight: 500;
  line-height: 1.25;
  text-align: start;
  cursor: pointer;
}
[data-flare-presentation="sheet"] .media-composer-preview__chip {
  min-height: var(--flare-size-layout-touch-target);
}
.media-composer-preview__chip:hover:not(:disabled) {
  border-color: var(--flare-color-border-hover);
  color: var(--flare-color-text-primary);
}
.media-composer-preview__chip.is-active {
  border-color: var(--flare-color-border-selected);
  background: var(--flare-color-bg-selected);
  color: var(--flare-color-primary-text);
}
.media-composer-preview__chip:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}
.media-composer-preview__chip:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: 2px;
}
.media-composer-preview__indicator {
  display: inline-grid;
  place-items: center;
  flex-shrink: 0;
  width: 14px;
  height: 14px;
  border: 1.5px solid currentColor;
  border-radius: var(--flare-size-radius-full);
}
.media-composer-preview__chip.is-active .media-composer-preview__indicator {
  border-color: var(--flare-color-primary);
  background: var(--flare-color-primary);
  color: #fff;
}
.media-composer-preview__caption-trigger {
  border-style: dashed;
}
.media-composer-preview__hint {
  margin: 0;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-xs);
}
.media-composer-preview__footer {
  display: flex;
  position: sticky;
  bottom: 0;
  z-index: 1;
  gap: var(--flare-size-spacing-sm);
  margin-inline: var(--flare-size-spacing-lg);
  padding-block: var(--flare-size-spacing-md) var(--flare-size-spacing-sm);
  border-top: 1px solid var(--flare-color-border-secondary);
  background: var(--flare-color-bg-primary);
}
/* 手机上这排键是这张面的底,拇指够得着才行:平分整行。桌面收在末端。 */
[data-flare-presentation="sheet"] .media-composer-preview__footer > * {
  flex: 1;
}
[data-flare-presentation="dialog"] .media-composer-preview__footer {
  justify-content: flex-end;
}
</style>
