<template>
  <Teleport :to="overlayContainer">
    <Transition appear :css="false" @enter="enter" @leave="leave">
    <div
      v-if="show"
      ref="surfaceEl"
      class="image-preview-modal"
      :class="{ 'image-preview-modal--phone': isPhone }"
      :style="backdrop"
      role="dialog"
      :aria-label="alt || t('mediaMessage.image')"
      aria-modal="true"
      @click.self="requestClose"
      @contextmenu="blockExport"
      @copy="blockExport"
      @cut="blockExport"
      @dragstart="blockExport"
    >
      <div v-if="isPhone" class="image-preview-modal__backdrop" aria-hidden="true">
        <img
          v-if="phoneBackdropSrc"
          class="image-preview-modal__backdrop-img"
          :src="phoneBackdropSrc"
          alt=""
          draggable="false"
        />
        <div class="image-preview-modal__backdrop-scrim" />
      </div>

      <div
        v-if="isPhone && !protectedContent && (author || pages)"
        class="image-preview-modal__toolbar image-preview-modal__toolbar--phone"
      >
        <div v-if="author" class="image-preview-modal__meta image-preview-modal__meta--phone image-preview-modal__phone-pill">
          <span class="image-preview-modal__author">{{ author }}</span>
        </div>
        <span v-else class="image-preview-modal__phone-spacer" aria-hidden="true" />
        <span v-if="pages" class="image-preview-modal__position image-preview-modal__phone-pill" role="status" aria-live="polite">
          <span aria-hidden="true">{{ positionText }}</span>
          <span class="image-preview-modal__sr">{{ positionLabel }}</span>
        </span>
      </div>

      <div v-else-if="!isPhone" class="image-preview-modal__toolbar">
        <div v-if="!protectedContent" class="image-preview-modal__toolbar-left">
          <button
            type="button"
            class="image-preview-modal__icon-btn"
            :title="t('imagePreviewModal.zoomOut')"
            :aria-label="t('imagePreviewModal.zoomOut')"
            :disabled="!canTransform"
            @click="zoomOut"
          >
            <n-icon aria-hidden="true" :size="20" :component="flareIcons['zoom-out']" />
          </button>
          <span class="image-preview-modal__zoom-label" aria-live="polite">{{ zoomPercentLabel }}</span>
          <button
            type="button"
            class="image-preview-modal__icon-btn"
            :title="t('imagePreviewModal.zoomIn')"
            :aria-label="t('imagePreviewModal.zoomIn')"
            :disabled="!canTransform"
            @click="zoomIn"
          >
            <n-icon aria-hidden="true" :size="20" :component="flareIcons['zoom-in']" />
          </button>
          <button
            type="button"
            class="image-preview-modal__icon-btn image-preview-modal__icon-btn--text"
            :title="t('imagePreviewModal.actualSize')"
            :aria-label="t('imagePreviewModal.actualSize')"
            :disabled="!canTransform"
            @click="actualSize"
          >
            1:1
          </button>
          <button
            type="button"
            class="image-preview-modal__icon-btn"
            :title="t('imagePreviewModal.resetView')"
            :aria-label="t('imagePreviewModal.resetView')"
            :disabled="!canTransform"
            @click="resetView"
          >
            <n-icon aria-hidden="true" :size="20" :component="flareIcons.collapse" />
          </button>
          <button
            type="button"
            class="image-preview-modal__icon-btn"
            :title="t('imagePreviewModal.rotate')"
            :aria-label="t('imagePreviewModal.rotate')"
            :disabled="!canTransform"
            @click="rotateCw"
          >
            <n-icon aria-hidden="true" :size="20" :component="flareIcons.rotate" />
          </button>
        </div>
        <div v-if="!protectedContent && (author || timeLabel)" class="image-preview-modal__meta">
          <span v-if="author" class="image-preview-modal__author">{{ author }}</span>
          <span v-if="timeLabel" class="image-preview-modal__time">{{ timeLabel }}</span>
        </div>
        <span v-if="pages" class="image-preview-modal__position" role="status" aria-live="polite">
          <span aria-hidden="true">{{ positionText }}</span>
          <span class="image-preview-modal__sr">{{ positionLabel }}</span>
        </span>
        <div class="image-preview-modal__toolbar-right">
          <button v-if="visibleCopyAction" type="button" class="image-preview-modal__icon-btn"
            :aria-disabled="visibleCopyAction.state === 'preparing' || undefined"
            :aria-label="t(visibleCopyAction.state === 'preparing' ? 'media.imageCopyPreparing' : 'media.copyImage')"
            :title="t(visibleCopyAction.state === 'preparing' ? 'media.imageCopyPreparing' : 'media.copyImage')"
            @click="copyImage">
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.copy" />
          </button>
          <button
            v-if="primaryActionIcon && !protectedContent"
            type="button"
            class="image-preview-modal__icon-btn"
            :disabled="primaryActionDisabled"
            :title="primaryActionTitle"
            :aria-label="primaryActionTitle"
            @click="emitPrimary"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="primaryActionIcon" />
          </button>
          <button
            type="button"
            class="image-preview-modal__icon-btn"
            ref="closeButton"
            :title="t('imagePreviewModal.close')"
            :aria-label="t('imagePreviewModal.close')"
            @click="requestClose"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.close" />
          </button>
        </div>
      </div>

      <div class="image-preview-modal__body" @click.stop>
        <div v-if="!imageSrc.trim()" class="image-preview-modal__state" :role="loading ? 'status' : 'alert'">
          <img v-if="thumbnail" class="image-preview-modal__fallback" :src="thumbnail" :alt="alt" />
          <span>{{ loading ? strings.loading : strings.error }}</span>
          <button v-if="!loading && retryOriginal" type="button" class="image-preview-modal__retry" @click="retryImage">{{ strings.retry }}</button>
        </div>
        <div v-else class="image-preview-modal__stage" :data-image-state="imageState">
          <div v-if="downloading" class="image-preview-modal__progress">
            <span class="image-preview-modal__progress-label">{{ progressLabel || t('messageMenu.downloadingMedia') }}</span>
            <FlareProgressBar
              class="image-preview-modal__track"
              :label="progressLabel || t('messageMenu.downloadingMedia')"
              :indeterminate="progressIndeterminate"
              :value="progressPct == null ? null : progressPct / 100"
            />
          </div>
          <div
            ref="viewportRef"
            class="image-preview-modal__viewport"
            :class="{
              'is-swiping': scale <= 1,
              'image-preview-modal__viewport--long': isPhoneLongScrollable,
            }"
            :data-phone-fit="isPhone ? phoneFit.mode : undefined"
            tabindex="0"
            @wheel="onViewportWheel"
            @dblclick.stop="toggleZoom"
            @pointerdown="onPointerDown($event, startTransform($event))"
            @pointermove="onPointerMove($event); moveTransform($event)"
            @pointerup="onPointerUp($event); endTransform($event)"
            @pointercancel="onPointerUp($event); endTransform($event)"
            @lostpointercapture="onPointerUp($event); endTransform($event)"
          >
            <div
              ref="transformEl"
              class="image-preview-modal__transform"
              :class="{
                'is-rotated': rotateDeg % 180 !== 0,
                'image-preview-modal__transform--long': isPhoneLongScrollable,
              }"
              :style="[transformStyle, swipeStyle]"
            >
              <img
                :key="imageRenderKey"
                ref="imageRef"
                :src="imageSrc"
                :alt="alt"
                draggable="false"
                class="image-preview-modal__img"
                :class="{ 'is-ready': imageState === 'ready' }"
                :style="phoneFit.style"
                @load="onImageLoad"
                @error="onImageError"
              />
            </div>
          </div>
          <!-- The thumbnail stands in, fitted to the stage, until the full size has loaded. -->
          <img v-if="(loading || imageState === 'loading') && thumbnail && thumbnail !== imageSrc"
            class="image-preview-modal__underlay" :src="thumbnail" alt="" draggable="false" />
          <div v-if="loading || imageState === 'loading'" class="image-preview-modal__state image-preview-modal__state--overlay" role="status" aria-live="polite">{{ strings.loading }}</div>
          <div v-else-if="imageState === 'error'" class="image-preview-modal__state image-preview-modal__state--overlay" role="alert">
            <img v-if="thumbnail && thumbnail !== imageSrc" class="image-preview-modal__fallback" :src="thumbnail" :alt="alt" />
            <span>{{ strings.error }}</span>
            <button type="button" class="image-preview-modal__retry" @click="retryImage">{{ strings.retry }}</button>
          </div>
        </div>
      </div>

      <div
        v-if="isPhone"
        class="image-preview-modal__bottom-bar"
        :class="{ 'image-preview-modal__bottom-bar--protected': protectedContent }"
        @click.stop
      >
        <div v-if="!protectedContent" class="image-preview-modal__bottom-actions">
          <button
            type="button"
            class="image-preview-modal__icon-btn image-preview-modal__icon-btn--phone"
            :title="t('imagePreviewModal.rotate')"
            :aria-label="t('imagePreviewModal.rotate')"
            :disabled="!canTransform"
            @click="rotateCw"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.rotate" />
          </button>
          <button
            v-if="zoomMax > 1"
            type="button"
            class="image-preview-modal__icon-btn image-preview-modal__icon-btn--phone"
            :title="scale > 1 ? t('imagePreviewModal.resetView') : t('imagePreviewModal.zoomIn')"
            :aria-label="scale > 1 ? t('imagePreviewModal.resetView') : t('imagePreviewModal.zoomIn')"
            :disabled="!canTransform"
            @click="toggleZoomFromCenter"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="scale > 1 ? flareIcons['zoom-out'] : flareIcons['zoom-in']" />
          </button>
          <button
            v-if="primaryActionIcon"
            type="button"
            class="image-preview-modal__icon-btn image-preview-modal__icon-btn--phone"
            :disabled="primaryActionDisabled"
            :title="primaryActionTitle"
            :aria-label="primaryActionTitle"
            @click="emitPrimary"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="primaryActionIcon" />
          </button>
          <button
            v-if="visibleCopyAction"
            type="button"
            class="image-preview-modal__icon-btn image-preview-modal__icon-btn--phone"
            :aria-disabled="visibleCopyAction.state === 'preparing' || undefined"
            :aria-label="t(visibleCopyAction.state === 'preparing' ? 'media.imageCopyPreparing' : 'media.copyImage')"
            :title="t(visibleCopyAction.state === 'preparing' ? 'media.imageCopyPreparing' : 'media.copyImage')"
            @click="copyImage"
          >
            <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.copy" />
          </button>
        </div>
        <button
          type="button"
          class="image-preview-modal__icon-btn image-preview-modal__icon-btn--phone image-preview-modal__close--phone"
          ref="closeButton"
          :title="t('imagePreviewModal.close')"
          :aria-label="t('imagePreviewModal.close')"
          @click="requestClose"
        >
          <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.close" />
        </button>
      </div>

      <div v-if="strip && !isPhone" ref="stripEl" class="image-preview-modal__strip" @click.stop>
        <button
          v-for="(thumb, index) in thumbnails"
          :key="index"
          type="button"
          class="image-preview-modal__thumb"
          :class="{ 'is-current': index === galleryIndex }"
          :aria-label="t('imagePreviewModal.position', { index: index + 1, count: galleryCount ?? 0 })"
          :aria-current="index === galleryIndex ? 'true' : undefined"
          @click="emit('select', index)"
        >
          <img v-if="thumb" :src="thumb" alt="" draggable="false" loading="lazy" decoding="async" class="image-preview-modal__thumb-img" />
          <n-icon v-else aria-hidden="true" size="var(--flare-size-icon-size-md)" :component="flareIcons.image" />
        </button>
      </div>

      <template v-if="pages">
        <button
          type="button"
          class="image-preview-modal__page image-preview-modal__page--previous"
          :title="t('imagePreviewModal.previous')"
          :aria-label="t('imagePreviewModal.previous')"
          :disabled="!hasPrevious"
          @click.stop="emit('previous')"
        >
          <n-icon aria-hidden="true" :size="24" :component="flareIcons['chevron-left']" />
        </button>
        <button
          type="button"
          class="image-preview-modal__page image-preview-modal__page--next"
          :title="t('imagePreviewModal.next')"
          :aria-label="t('imagePreviewModal.next')"
          :disabled="!hasNext"
          @click.stop="emit('next')"
        >
          <n-icon aria-hidden="true" :size="24" :component="flareIcons['chevron-right']" />
        </button>
      </template>
    </div>
    </Transition>
  </Teleport>
</template>

<script setup lang="ts">
// 全屏图片查看器是一张模态面 —— 栈、滚动锁、焦点陷阱、Escape 和平台返回键都来自
// 共用的 `useFlareModalSurface`。以前它自己写 `document.body.style.overflow = ''`,
// 不计数也不还原:从一张面板里点开图片再关掉,面板还开着,背后的页面却又能滚了;
// 而且 Escape 两边各听各的 document,一次按键会连着关两层。
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useFlareModalSurface } from "../../shared/useModalSurface";
import { useDismissibleOverlayMotion } from "../general/overlay-motion";
import { NIcon } from 'naive-ui';
import type { Component } from 'vue';
import { flareIcons } from "../../shared/icons";
import FlareProgressBar from "../general/FlareProgressBar.vue";
import type { CopyImageTarget, ImageCopyAction } from "../../shared/contracts/image-copy";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { useOptionalViewport } from "../../composables/useViewport";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import { detectWebCapabilities } from "../../shared/platform/web-adapter";
import { useImagePreviewPaging } from "./useImagePreviewPaging";
import { useImagePreviewViewportHeight } from "./useImagePreviewViewportHeight";
import { useImagePreviewZoom } from "./useImagePreviewZoom";

const { t } = useFlareI18nOptional();

const props = withDefaults(
  defineProps<{
    show: boolean;
    imageSrc: string;
    loading?: boolean;
    alt?: string;
    /** Host-owned private image. Hide export controls and suppress browser image actions. */
    protectedContent?: boolean;
    copyAction?: ImageCopyAction;
    /** 下载 / 在文件夹中显示 */
    primaryActionIcon?: Component;
    primaryActionTitle?: string;
    primaryActionDisabled?: boolean;
    downloading?: boolean;
    progressLabel?: string;
    progressPct?: number;
    progressIndeterminate?: boolean;
    zoomMin?: number;
    zoomMax?: number;
    loadingText?: string;
    errorText?: string;
    retryText?: string;
    /** In a gallery: the position (from 0) of the image on screen, of `galleryCount`. */
    galleryIndex?: number;
    galleryCount?: number;
    /** Who sent the picture on screen and when, as the timeline shows them (P6-9). */
    author?: string;
    timeLabel?: string;
    fileName?: string;
    /** A smaller copy, drawn while the full size loads and in its place when that fails. */
    thumbnail?: string;
    retryOriginal?: () => void;
    /** Bumped by a caller when a retry settles on the same URL so `<img>` remounts and re-fetches. */
    reloadKey?: number | string;
    /** In a gallery: a thumbnail address per picture ("" draws a placeholder); two or more add a strip (`select`). */
    thumbnails?: readonly string[];
  }>(),
  {
    loading: false,
    alt: '',
    primaryActionTitle: '',
    primaryActionDisabled: false,
    downloading: false,
    progressLabel: '',
    progressIndeterminate: false,
    zoomMin: 0.1,
    zoomMax: 8,
  },
);

const strings = computed(() => ({
  loading: props.loadingText ?? t('common.loading'),
  error: props.errorText ?? t('mediaMessage.imageFailed'),
  retry: props.retryText ?? t('common.retry'),
}));

const emit = defineEmits<{
  'update:show': [value: boolean];
  'primary-action': [];
  'copy-image': [target: CopyImageTarget];
  retry: [];
  loaded: [];
  failed: [];
  /** In a gallery: show the image before / after this one. */
  previous: [];
  next: [];
  /** In a gallery: show the picture at this position (a thumbnail was picked). */
  select: [index: number];
}>();

const viewportRef = ref<HTMLElement | null>(null);
const closeButton = ref<HTMLButtonElement | null>(null);
const surfaceEl = ref<HTMLElement | null>(null);
const imageRef = ref<HTMLImageElement | null>(null);
const imageState = ref<'loading' | 'ready' | 'error'>('loading');
const naturalSize = ref<{ width: number; height: number } | null>(null);
const viewportBox = ref<{ width: number; height: number }>({ width: 0, height: 0 });
const stripEl = ref<HTMLElement | null>(null);
const strip = computed(() => (props.thumbnails?.length ?? 0) > 1);
const imageRenderKey = computed(() => `${props.imageSrc}\0${props.reloadKey ?? ''}`);

function syncViewportBox() {
  const el = viewportRef.value;
  const width = el?.clientWidth || (typeof window !== 'undefined' ? window.innerWidth : 0);
  const height = el?.clientHeight || (typeof window !== 'undefined' ? window.innerHeight : 0);
  if (width > 0 && height > 0) viewportBox.value = { width, height };
}

let viewportObserver: ResizeObserver | null = null;
watch(viewportRef, (el) => {
  viewportObserver?.disconnect();
  viewportObserver = null;
  if (!el) return;
  syncViewportBox();
  if (typeof ResizeObserver !== 'undefined') {
    viewportObserver = new ResizeObserver(syncViewportBox);
    viewportObserver.observe(el);
  }
});
onBeforeUnmount(() => viewportObserver?.disconnect());

const platform = useFlarePlatformSafe();
const adaptive = useFlareAdaptiveSafe();
const hasProvider = Boolean(useOptionalViewport());
const standalonePhoneInput = ref(false);

function syncStandalonePhoneInput() {
  if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') {
    standalonePhoneInput.value = false;
    return;
  }
  const caps = detectWebCapabilities();
  standalonePhoneInput.value = caps.pointer === 'coarse' && !caps.hover;
}

onMounted(() => {
  if (hasProvider || typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
  const queries = ['(pointer: fine)', '(pointer: coarse)', '(any-pointer: fine)', '(hover: hover)'];
  const lists = queries.map((query) => window.matchMedia(query));
  lists.forEach((list) => list.addEventListener?.('change', syncStandalonePhoneInput));
  syncStandalonePhoneInput();
  onBeforeUnmount(() => lists.forEach((list) => list.removeEventListener?.('change', syncStandalonePhoneInput)));
});

// Phone form factor follows explicit H5 mode or coarse non-hover touch input — never viewport width alone,
// so a narrow desktop/Tauri window keeps desktop controls and mouse/keyboard ergonomics.
const isPhone = computed(() => {
  if (adaptive.layoutMode.value === 'h5') return true;
  if (adaptive.layoutMode.value === 'pc') return false;
  if (hasProvider) {
    return platform.capabilities.value.pointer === 'coarse' && !platform.capabilities.value.hover;
  }
  return standalonePhoneInput.value;
});

// The strip keeps the picture on screen in view, in the middle when it can.
watch(() => [props.show, props.galleryIndex, isPhone.value] as const, ([open, , phone]) => {
  if (open && !phone) void nextTick(() => stripEl.value?.querySelector<HTMLElement>('.is-current')?.scrollIntoView?.({ block: 'nearest', inline: 'center' }));
});

const canTransform = computed(
  () => props.show && !props.loading && imageState.value === 'ready' && Boolean(props.imageSrc.trim()),
);

const { transformEl, toggleZoom, toggleZoomFromCenter, startTransform, moveTransform, endTransform, scale, rotateDeg, zoomPercentLabel, transformStyle, zoomIn, zoomOut, actualSize, resetView, rotateCw, onWheel, panBy } =
  useImagePreviewZoom(props, viewportRef, canTransform);

// Softened ambient backdrop for necessary letterbox margins on phones; protected images never leak pixels.
const phoneBackdropSrc = computed(() => {
  if (!isPhone.value || props.protectedContent) return '';
  if (props.thumbnail?.trim()) return props.thumbnail.trim();
  if (imageState.value === 'ready' && props.imageSrc.trim()) return props.imageSrc.trim();
  return '';
});

// Four-class phone image adaptation:
// 1. Small images (nw <= vw && nh <= vh): natural 1:1 centered, no upscaling.
// 2. Long tall images (fit-width height > 1.12 * vh): fit-width (<= 1x), top-aligned, scrollable to end.
// 3. Screen-proportioned / standard / wide images: proportional contain within 100% viewport (<= 1x), centered.
const phoneFit = computed<{ mode: 'default' | 'small' | 'long' | 'wide' | 'fit'; style?: Record<string, string>; isLong: boolean }>(() => {
  if (!isPhone.value || !naturalSize.value) return { mode: 'default', isLong: false };
  const { width: nw, height: nh } = naturalSize.value;
  const vw = viewportBox.value.width || (typeof window !== 'undefined' ? window.innerWidth : 0);
  const vh = viewportBox.value.height || (typeof window !== 'undefined' ? window.innerHeight : 0);
  if (nw <= 0 || nh <= 0 || vw <= 0 || vh <= 0) return { mode: 'default', isLong: false };
  const rotated = rotateDeg.value % 180 !== 0;
  if (rotated) {
    const fitScale = Math.min(1, vw / nh, vh / nw);
    return {
      mode: 'fit',
      isLong: false,
      style: { width: `${+(nw * fitScale).toFixed(2)}px`, height: `${+(nh * fitScale).toFixed(2)}px`, maxWidth: 'none', maxHeight: 'none' },
    };
  }
  if (nw <= vw && nh <= vh) {
    return {
      mode: 'small',
      isLong: false,
      style: { width: `${nw}px`, height: `${nh}px`, maxWidth: 'none', maxHeight: 'none' },
    };
  }
  const fitW = Math.min(nw, vw);
  const fitH = fitW * (nh / nw);
  if (nh / nw >= 2.2 && fitH > vh * 1.12) {
    return {
      mode: 'long',
      isLong: true,
      style: { width: `${+fitW.toFixed(2)}px`, height: `${+fitH.toFixed(2)}px`, maxWidth: 'none', maxHeight: 'none' },
    };
  }
  const fitScale = Math.min(1, vw / nw, vh / nh);
  return {
    mode: nw / nh >= 1.8 ? 'wide' : 'fit',
    isLong: false,
    style: { width: `${+(nw * fitScale).toFixed(2)}px`, height: `${+(nh * fitScale).toFixed(2)}px`, maxWidth: 'none', maxHeight: 'none' },
  };
});

const isPhoneLongScrollable = computed(() => isPhone.value && phoneFit.value.isLong && scale.value <= 1);

function onViewportWheel(e: WheelEvent) {
  if (isPhoneLongScrollable.value && !e.ctrlKey && !e.metaKey) return;
  e.preventDefault();
  onWheel(e);
}

const { requestClose, enter, leave } = useDismissibleOverlayMotion("media", () => emit('update:show', false));
const { pages, hasPrevious, hasNext, positionText, positionLabel, swipeStyle, backdrop, onPointerDown, onPointerMove, onPointerUp, cancelSwipe } =
  useImagePreviewPaging(props, { t, scale, viewportRef, isLongScrollable: isPhoneLongScrollable, onPrevious: () => emit('previous'), onNext: () => emit('next'), onClose: requestClose });
watch([() => props.show, () => props.imageSrc, scale], cancelSwipe);

function blockExport(event: Event): void {
  if (props.protectedContent) event.preventDefault();
}

// autoFocus 关掉:焦点要落在可滚的图片视口上,放大之后方向键才推得动它。
// 共用实现默认送到第一个可聚焦元素(工具栏第一颗按钮),那样方向键就不滚图了。
const { overlayContainer, isTopmost } = useFlareModalSurface({
  open: () => props.show,
  surface: surfaceEl,
  autoFocus: false,
  onRequestClose: requestClose,
  onKeydown: (event) => onPreviewKeydown(event),
});

watch([surfaceEl, viewportRef, () => props.show], () => {
  const surface = surfaceEl.value;
  if (!props.show || !surface || !isTopmost() || surface.contains(document.activeElement)) return;
  (viewportRef.value ?? closeButton.value)?.focus({ preventScroll: true });
}, { flush: "post" });

function onImageLoad(event: Event) {
  if (event.target !== imageRef.value || !props.show) return;
  const img = imageRef.value;
  if (!img?.naturalWidth) { onImageError(); return; }
  naturalSize.value = { width: img.naturalWidth, height: img.naturalHeight || img.naturalWidth };
  syncViewportBox();
  imageState.value = 'ready';
  emit('loaded');
}

function onImageError(event?: Event) {
  if (event && (event.target !== imageRef.value || !props.show)) return;
  naturalSize.value = null;
  imageState.value = 'error';
  emit('failed');
}

function retryImage() {
  imageState.value = 'loading';
  emit('retry');
  if (props.retryOriginal) return props.retryOriginal();
  const image = imageRef.value;
  if (!image) return;
  const source = image.src;
  image.removeAttribute('src');
  requestAnimationFrame(() => {
    if (image === imageRef.value && props.show) image.setAttribute('src', source);
  });
}

const visibleCopyAction = computed(() => props.show && !props.protectedContent &&
  props.copyAction?.state !== "unavailable" ? props.copyAction : undefined);
function copyImage() {
  if (visibleCopyAction.value?.state === "available") emit("copy-image", visibleCopyAction.value.target);
}

function emitPrimary() {
  emit('primary-action');
}

// 只在这张面处于栈顶时被调用;Escape 与 Tab 已经由共用实现收掉。
function onPreviewKeydown(e: KeyboardEvent) {
  if (!e.defaultPrevented && !e.isComposing && (e.metaKey || e.ctrlKey) && !e.shiftKey && !e.altKey &&
      e.key.toLowerCase() === "c" && visibleCopyAction.value?.state === "available" &&
      !(e.target instanceof Element && e.target.closest('input, textarea, [contenteditable="true"]')) &&
      document.getSelection()?.isCollapsed !== false) {
    e.preventDefault();
    if (!e.repeat) copyImage();
    return;
  }
  // The arrow keys page while the image is not zoomed in; zoomed in, they move around it.
  if ((e.key === 'ArrowLeft' || e.key === 'ArrowRight') && pages.value && scale.value <= 1) {
    const forward = e.key === 'ArrowRight';
    if (forward && hasNext.value) {
      e.preventDefault();
      emit('next');
    } else if (!forward && hasPrevious.value) {
      e.preventDefault();
      emit('previous');
    }
    return;
  }
  if (!canTransform.value) return;
  if (e.key === '+' || e.key === '=') {
    e.preventDefault();
    zoomIn();
  } else if (e.key === '-' || e.key === '_') {
    e.preventDefault();
    zoomOut();
  } else if (e.key === '0' && (e.metaKey || e.ctrlKey)) {
    e.preventDefault();
    resetView();
  } else if (isPhoneLongScrollable.value && viewportRef.value) {
    const step = 80;
    const pageStep = Math.max(160, Math.round((viewportRef.value.clientHeight || 400) * 0.75));
    if (e.key === 'ArrowDown') { e.preventDefault(); viewportRef.value.scrollBy?.({ top: step }); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); viewportRef.value.scrollBy?.({ top: -step }); }
    else if (e.key === 'PageDown') { e.preventDefault(); viewportRef.value.scrollBy?.({ top: pageStep }); }
    else if (e.key === 'PageUp') { e.preventDefault(); viewportRef.value.scrollBy?.({ top: -pageStep }); }
  } else if (scale.value > 1) {
    const step = 80;
    const pageStep = Math.max(160, Math.round((viewportRef.value?.clientHeight ?? 400) * 0.75));
    if (e.key === 'ArrowDown') { e.preventDefault(); panBy(0, -step); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); panBy(0, step); }
    else if (e.key === 'PageDown') { e.preventDefault(); panBy(0, -pageStep); }
    else if (e.key === 'PageUp') { e.preventDefault(); panBy(0, pageStep); }
    else if (e.key === 'ArrowRight') { e.preventDefault(); panBy(-step, 0); }
    else if (e.key === 'ArrowLeft') { e.preventDefault(); panBy(step, 0); }
  }
}

const { listenVisualViewport, unlistenVisualViewport } = useImagePreviewViewportHeight();

watch(
  () => props.show,
  (open) => {
    if (typeof document === 'undefined') return;
    if (open) {
      resetView();
      naturalSize.value = null;
      imageState.value = 'loading';
      listenVisualViewport();
    } else {
      unlistenVisualViewport();
    }
  },
  { immediate: true },
);

watch(() => props.galleryIndex, resetView);
watch(
  [() => props.imageSrc, () => props.reloadKey],
  () => {
    naturalSize.value = null;
    imageState.value = 'loading';
    resetView();
  },
);
</script>

<style scoped src="./image-preview-modal.css"></style>
