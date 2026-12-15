<script setup lang="ts">
// 全屏播放器是一张模态面 —— 栈、滚动锁、焦点陷阱、Escape 和平台返回键都来自共用的
// `useFlareModalSurface`。以前它自己写 `document.body.style.overflow = ''`,不计数
// 也不还原:开在一张面板之上再关掉,面板还开着,背后的页面却又能滚了。
import { computed, getCurrentInstance, ref, watch, type VNode } from "vue";
import { useDismissibleOverlayMotion } from "../general/overlay-motion";
import { CloseOutline, DownloadOutline } from "../../shared/icon-glyphs";
import { flareIcons } from "../../shared/icons";
import { NIcon } from "naive-ui";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlareModalSurface } from "../../shared/useModalSurface";
import FlareButton from "../general/FlareButton.vue";

const props = withDefaults(
  defineProps<{
    show: boolean;
    videoSrc: string;
    loading?: boolean;
    poster?: string;
    title?: string;
    /** A save is in progress: the download key shows `progressPct` instead. */
    downloading?: boolean;
    cancelSave?: () => void;
    progressPct?: number;
    /** The video is saved on this device: the key shows it in its folder (`reveal`) instead of downloading it again. */
    saved?: boolean;
  }>(),
  { poster: "", downloading: false, saved: false },
);
const { t } = useFlareI18n();

const emit = defineEmits<{ "update:show": [value: boolean]; download: []; reveal: []; "load-error": [url: string]; retry: [] }>();

// 下载键（右上角，与图片预览一致）只在宿主处理 download 时出现：没人接的键点了什么也不会发生。
// 已保存（saved）且宿主处理 reveal 时换成文件夹键：在文件夹中显示，而不是再下一份。
const instance = getCurrentInstance();
function handlesDownload(): boolean {
  return Boolean(instance?.vnode.props?.onDownload);
}
function showsFolder(): boolean {
  return props.saved && Boolean(instance?.vnode.props?.onReveal);
}
const progress = computed(() => props.progressPct != null && Number.isFinite(props.progressPct)
  ? Math.round(Math.min(100, Math.max(0, props.progressPct))) : undefined);
const progressLabel = computed(() => progress.value === undefined ? t("messageMenu.downloadingMedia") : `${progress.value}%`);

const videoRef = ref<HTMLVideoElement | null>(null);
watch(videoRef, (video, _, cleanup) => {
  if (!video) return;
  const pauseHidden = () => { if (document.hidden) video.pause(); };
  document.addEventListener("visibilitychange", pauseHidden);
  cleanup(() => document.removeEventListener("visibilitychange", pauseHidden));
});
const surfaceEl = ref<HTMLElement | null>(null);
const failed = ref(false);
const retryPlayback = ref(false);
const canRetry = computed(() => failed.value || (!props.videoSrc.trim() && instance?.vnode.props?.onRetry));
watch([() => props.show, () => props.videoSrc], () => { failed.value = false; });

function loadFailed(event: Event): void {
  if (event.target !== videoRef.value) return;
  failed.value = true;
  emit("load-error", props.videoSrc);
}

function retry(): void {
  failed.value = false;
  retryPlayback.value = true;
  emit("retry");
}

const displayTitle = computed(() => props.title?.trim() || t("videoPlayerModal.title"));

const { requestClose, enter, leave } = useDismissibleOverlayMotion("media", () => emit("update:show", false));

const { overlayContainer } = useFlareModalSurface({
  open: () => props.show,
  surface: surfaceEl,
  onRequestClose: requestClose,
});

// Release the decoder before a closing surface fades, including replacement, failure and row disposal.
function release(node: VNode) {
  const video = node.el as HTMLVideoElement;
  video.pause();
  video.hidden = true;
  video.removeAttribute("poster");
  video.removeAttribute("src");
  video.load();
}

watch(() => props.show, (open) => {
  if (!open) retryPlayback.value = false;
});
</script>

<template>
  <Teleport :to="overlayContainer">
    <Transition appear :css="false" @enter="enter" @leave="leave">
    <div v-if="show" ref="surfaceEl" class="video-player-modal" role="dialog" aria-modal="true" :aria-label="displayTitle" tabindex="-1" @click.self="requestClose">
      <header class="video-player-modal__header">
        <strong class="video-player-modal__title">{{ displayTitle }}</strong>
        <div class="video-player-modal__actions">
          <button
            v-if="showsFolder()"
            type="button"
            class="video-player-modal__close"
            :title="t('common.showInFolder')"
            :aria-label="t('common.showInFolder')"
            @click="emit('reveal')"
          >
            <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="flareIcons.folder" />
          </button>
          <template v-else-if="handlesDownload()">
            <button v-if="downloading && cancelSave" type="button" class="video-player-modal__close" :title="t('media.cancelSave')" :aria-label="t('media.cancelSave')" @click="cancelSave()"><n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="CloseOutline" /></button>
            <span v-else-if="downloading" class="video-player-modal__progress" role="progressbar"
              :aria-label="t('media.downloadVideo')" :aria-valuenow="progress" :aria-valuetext="progressLabel">{{ progressLabel }}</span>
            <button
              v-else
              type="button"
              class="video-player-modal__close"
              :title="t('media.downloadVideo')"
              :aria-label="t('media.downloadVideo')"
              @click="emit('download')"
            >
              <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="DownloadOutline" />
            </button>
          </template>
          <button type="button" class="video-player-modal__close" :aria-label="t('common.close')" @click="requestClose">
            <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="CloseOutline" />
          </button>
        </div>
      </header>
      <div class="video-player-modal__body" @click.stop>
        <div v-if="loading" class="video-player-modal__empty" role="status">{{ t("common.loading") }}</div>
        <video
          v-else-if="videoSrc.trim() && !failed"
          :key="videoSrc"
          ref="videoRef"
          class="video-player-modal__video"
          :src="videoSrc"
          :poster="poster || undefined"
          :autoplay="retryPlayback"
          controls
          playsinline
          preload="metadata"
          @error="loadFailed"
          @vue:before-unmount="release"
        />
        <div v-else class="video-player-modal__empty" role="alert">
          <span>{{ t('mediaMessage.unavailableVideo') }}</span>
          <div v-if="canRetry" class="video-player-modal__actions">
            <FlareButton :label="t('common.retry')" size="lg" @click="retry" />
            <FlareButton :label="t('common.close')" size="lg" variant="secondary" @click="requestClose" />
          </div>
        </div>
      </div>
    </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.video-player-modal {
  position: fixed;
  inset: 0;
  z-index: var(--flare-z-index-media);
  display: flex;
  flex-direction: column;
  background: rgba(0, 0, 0, 0.88);
  padding: 16px;
  box-sizing: border-box;
}

.video-player-modal__header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  color: #fff;
}

.video-player-modal__title {
  font-size: 15px;
  font-weight: 600;
}

.video-player-modal__actions {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
}

/* 与旁边的关闭键同宽，数字换位时不挤动它。 */
.video-player-modal__progress {
  min-width: 36px;
  font-size: var(--flare-size-font-size-sm);
  font-variant-numeric: tabular-nums;
  text-align: center;
}

.video-player-modal__close {
  display: grid;
  place-items: center;
  width: 36px;
  height: 36px;
  border: 0;
  border-radius: 8px;
  background: rgba(255, 255, 255, 0.08);
  color: #fff;
  cursor: pointer;
}

.video-player-modal__body {
  flex: 1;
  min-height: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  margin-top: 12px;
}

.video-player-modal__video {
  width: min(100%, 960px);
  max-height: calc(100vh - 96px);
  border-radius: 8px;
  background: #000;
}

.video-player-modal__empty {
  display: grid;
  gap: var(--flare-size-spacing-lg);
  justify-items: center;
  color: rgba(255, 255, 255, 0.9);
  font-size: 14px;
}
</style>
