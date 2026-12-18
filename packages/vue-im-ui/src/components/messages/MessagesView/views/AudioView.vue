<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from "vue";
import { useVoicePlayback } from "../../voice-playback";
import FlareIcon from "../../../general/FlareIcon.vue";
import FlareVoicePlayer from "../../FlareVoicePlayer.vue";
import { formatVoiceDuration } from "../../../../composables/composer/useVoiceRecorder";
import MediaUnavailableView from "./MediaUnavailableView.vue";
import type { ContentElem } from "../../../../utils/contentElem";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { asRecord, readNumber, readString } from "../../../../utils/contentData";
import { buildMediaResolveRequest, readMediaLocalPath } from "../../../../utils/mediaResolveRequest";
import { useResolvedMediaUrl } from "../../../../composables/useMediaResolver";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";

const props = defineProps<{ content: ContentElem; isSelf: boolean; messageId?: string }>();
const { t } = useFlareI18n();

const payload = computed(() => {
  const nested = pickNestedPayload(props.content, "audio");
  return Object.keys(nested).length ? nested : (props.content as Record<string, unknown>);
});

const source = computed(() => asRecord(payload.value.source));
const fileName = computed(() => readString(source.value, "fileName", "name", "title") || readString(payload.value, "fileName", "name", "title"));
const audioRef = ref<HTMLAudioElement | null>(null);
const isPlaying = ref(false);
const played = ref(false);
const currentSeconds = ref(0);
const loadedDurationSeconds = ref(0);
const playbackError = ref(false);

const payloadDurationSeconds = computed(() => {
  const ms = readNumber(payload.value, 0, "durationMs", "duration_ms", "durationMillis", "duration_millis")
    || readNumber(source.value, 0, "durationMs", "duration_ms", "durationMillis", "duration_millis");
  if (ms > 0) return Math.max(1, Math.round(ms / 1000));
  const seconds = readNumber(payload.value, 0, "durationSeconds", "duration_seconds", "duration");
  return seconds > 0 ? Math.max(1, Math.round(seconds)) : 0;
});

const durationSeconds = computed(() => loadedDurationSeconds.value || payloadDurationSeconds.value);
const sourceId = computed(() =>
  readString(
    payload.value,
    "audioId",
    "fileId",
    "mediaId",
    "id",
    "uuid",
  ) || readString(source.value, "audioId", "fileId", "mediaId", "id", "uuid"),
);
const sourceDirectUrl = computed(() =>
  readString(
    payload.value,
    "url",
    "mediaUrl",
    "media_url",
    "downloadUrl",
    "download_url",
    "previewUrl",
    "preview_url",
    "src",
  ) || readString(source.value, "url", "mediaUrl", "media_url", "downloadUrl", "download_url"),
);
const sourceRequest = computed(() =>
  buildMediaResolveRequest({
    kind: "audio",
    messageId: props.messageId,
    url: sourceDirectUrl.value,
    id: sourceId.value,
    localPath: readMediaLocalPath(source.value, payload.value),
    mimeType: readString(source.value, "mimeType") || readString(payload.value, "mimeType"),
    fileName: fileName.value,
  }),
);
const resolvedAudio = useResolvedMediaUrl(sourceRequest);
const audioUrl = computed(() => resolvedAudio.url.value);
// Nothing to play and nothing still resolving: the voice message says it is not available rather than a dead player.
const unavailable = computed(() => !audioUrl.value && !resolvedAudio.loading.value);
const progressRatio = computed(() => {
  if (!durationSeconds.value) return 0;
  return Math.min(1, Math.max(0, currentSeconds.value / durationSeconds.value));
});
// P6-6: the kit player with 1× / 1.5× / 2×. At rest it shows the length; once started, what is left (0:08).
const SPEEDS = [1, 1.5, 2] as const;
const playback = useVoicePlayback();
const speed = playback.speed;
watch(speed, (rate) => {
  if (audioRef.value && playback.owns(stop)) audioRef.value.playbackRate = rate;
});
const started = computed(() => isPlaying.value || currentSeconds.value > 0);
const durationLabel = computed(() => {
  const shown = started.value ? Math.max(0, durationSeconds.value - currentSeconds.value) : durationSeconds.value;
  return formatVoiceDuration(Math.ceil(shown) * 1000);
});
function cycleSpeed(): void {
  speed.value = SPEEDS[(SPEEDS.indexOf(speed.value as (typeof SPEEDS)[number]) + 1) % SPEEDS.length];
  if (audioRef.value) audioRef.value.playbackRate = speed.value;
}

function stop(): void {
  audioRef.value?.pause();
  if (audioRef.value) audioRef.value.currentTime = 0;
  onEnded();
}

function onPlay(): void {
  // A play event queued before another row took over must not reclaim the timeline.
  if (!playback.owns(stop)) return;
  isPlaying.value = true;
  played.value = true;
  if (audioRef.value) audioRef.value.playbackRate = speed.value;
}

async function togglePlay(): Promise<void> {
  const node = audioRef.value;
  if (!node || !audioUrl.value) return;
  playbackError.value = false;
  if (isPlaying.value) {
    node.pause();
    return;
  }
  playback.select(stop);
  try {
    await node.play();
  } catch {
    if (!playback.owns(stop) || node !== audioRef.value) return;
    playbackError.value = true;
    isPlaying.value = false;
  }
}

function onLoadedMetadata(): void {
  const duration = audioRef.value?.duration ?? 0;
  loadedDurationSeconds.value = Number.isFinite(duration) ? Math.max(0, duration) : 0;
}

function onTimeUpdate(): void {
  const current = audioRef.value?.currentTime ?? 0;
  currentSeconds.value = Number.isFinite(current) ? current : 0;
}

function onSeek(ratio: number): void {
  const node = audioRef.value;
  if (!node || !durationSeconds.value) return;
  playback.select(stop);
  node.currentTime = Math.min(1, Math.max(0, ratio)) * durationSeconds.value;
  currentSeconds.value = node.currentTime;
}

function onEnded(): void {
  playback.release(stop);
  isPlaying.value = false;
  currentSeconds.value = 0;
}

watch(audioUrl, stop);
onBeforeUnmount(stop);
</script>

<template>
  <div class="im-audio" :class="{ 'im-audio--self': isSelf }">
    <p v-if="fileName" class="im-audio__name"><FlareIcon name="waveform" size="sm" aria-hidden="true" />{{ fileName }}</p>
    <MediaUnavailableView v-if="unavailable" kind="audio" />
    <FlareVoicePlayer
      v-else
      :framed="false"
      :outbound="isSelf"
      :duration-label="durationLabel"
      :unplayed="!isSelf && payload.unplayed === true && !played"
      :playing="isPlaying"
      :progress="progressRatio"
      :speed="speed"
      :disabled="!audioUrl"
      @toggle="togglePlay"
      @seek="onSeek"
      @cycle-speed="cycleSpeed"
    />
    <p v-if="playbackError" class="im-audio__error" role="status">
      {{ t("voicePlayer.playbackError") }}
    </p>
    <audio
      v-if="audioUrl"
      ref="audioRef"
      :src="audioUrl"
      preload="metadata"
      class="im-audio__player"
      @loadedmetadata="onLoadedMetadata"
      @durationchange="onLoadedMetadata"
      @timeupdate="onTimeUpdate"
      @play="onPlay"
      @pause="isPlaying = false"
      @ended="onEnded"
      @error="playbackError = true"
    />
  </div>
</template>

<style scoped>
.im-audio {
  display: inline-grid;
  max-width: 100%;
  gap: 5px;
  color: inherit;
}

.im-audio__error {
  max-width: 240px;
  margin: 0;
  color: var(--flare-color-error-text);
  font-size: 11px;
  line-height: 1.3;
}

.im-audio--self .im-audio__error {
  color: inherit;
}

.im-audio__player {
  display: none;
}
.im-audio__name { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); margin: 0; padding-inline: var(--flare-size-spacing-sm); font-weight: 600; overflow-wrap: anywhere; }
</style>
