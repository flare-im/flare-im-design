<script setup lang="ts">
import { vFlareMotion } from "../../composables/motion";
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from "vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareSlider from "../form/FlareSlider.vue";
import { flareIcons } from "../../shared/icons";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { canFocusFlareModalTarget } from "../../shared/useModalSurface";
import { formatVoiceDuration, useVoiceInterruption, type VoiceRecorder } from "../../composables/composer/useVoiceRecorder";

// Shared voice composer: explicit tap-to-record, review, resume and send.
// Capture state lives in the injected recorder; this panel only owns preview playback.
const props = defineProps<{
  recorder: VoiceRecorder;
  /** A send is in flight; every control freezes until it settles. */
  submitting?: boolean;
  /** Offline. The person can still record, pause and play the local clip. */
  sendBlocked?: boolean;
  sendLabel: string;
}>();
const emit = defineEmits<{
  (event: "start"): void;
  (event: "pause"): void;
  (event: "resume"): void;
  (event: "discard"): void;
  (event: "send"): void;
  (event: "close"): void;
  (event: "previewFailed"): void;
  (event: "previewStarted"): void;
  (event: "tooShort"): void;
}>();
const { t } = useFlareI18n();

const returnButton = ref<InstanceType<typeof FlareIconButton> | null>(null);
onMounted(() => {
  // The editor and its toolbar are hidden while voice mode is open.
  const button = returnButton.value?.$el as HTMLButtonElement | undefined;
  if (button && canFocusFlareModalTarget(button)) button.focus({ preventScroll: true });
});

const audio = ref<HTMLAudioElement | null>(null);
const playing = ref(false);
const playbackPending = ref(false);
const playbackMs = ref(0);
const scrub = ref<number>();
const position = computed(() => Math.min(elapsedMs.value, Math.max(0, scrub.value ?? playbackMs.value)));
const remaining = computed(() => elapsedMs.value - position.value);
const clock = (ms: number) => `${formatVoiceDuration(ms)}.${Math.floor(ms / 100) % 10}`;
const { recording, paused, requestPending, elapsedMs, levels, preview, previewUrl, hasSession, atLimit, maxMs } = props.recorder;
/** Shorter than this is not a message (the shared 250 ms floor). */
const MIN_VOICE_MS = 250;
const idle = computed(() => !recording.value && !paused.value && !requestPending.value && !hasSession.value);
const tooShort = computed(() => elapsedMs.value < MIN_VOICE_MS);
// P6-7: a discard asks in place first. The recording is paused while the question is open; keeping it
// returns to that paused clip.
const confirmingDiscard = ref(false);
function askDiscard(): void {
  // Nothing recorded yet (no clip, or the microphone prompt is still open): nothing to lose, no question.
  if (props.submitting) return;
  if (requestPending.value || (!hasSession.value && !preview.value)) { emit("close"); return; }
  if (recording.value) emit("pause");
  pausePlayback();
  confirmingDiscard.value = true;
}
function confirmDiscard(): void { confirmingDiscard.value = false; emit("discard"); }
function pauseTap(): void {
  emit("pause");
  if (tooShort.value) emit("tooShort");
}

let playbackGeneration = 0;
function pausePlayback(): void { playbackGeneration++; audio.value?.pause(); playing.value = false; playbackPending.value = false; }
async function togglePlayback(): Promise<void> {
  if (playing.value || playbackPending.value) { pausePlayback(); return; }
  const node = audio.value;
  if (!node || !preview.value) return;
  const mine = ++playbackGeneration;
  playbackPending.value = true;
  try {
    if (node.ended) { node.currentTime = 0; playbackMs.value = 0; }
    await node.play();
    if (mine !== playbackGeneration) { node.pause(); return; }
    playing.value = true;
    emit("previewStarted");
  } catch { if (mine === playbackGeneration) emit("previewFailed"); }
  finally { if (mine === playbackGeneration) playbackPending.value = false; }
}
function seek(value: number): void {
  scrub.value = undefined;
  const node = audio.value;
  if (!node || props.submitting || !preview.value) return;
  const seconds = Math.max(0, Math.min(value, elapsedMs.value)) / 1000;
  try { node.currentTime = seconds; playbackMs.value = seconds * 1000; } catch { emit("previewFailed"); }
}
function ended() {
  playing.value = false;
  playbackMs.value = 0;
  scrub.value = undefined;
}
watch(previewUrl, () => { pausePlayback(); ended(); });
watch(hasSession, (session) => { if (!session && !preview.value) confirmingDiscard.value = false; });
watch(() => props.submitting, (busy) => { if (busy) pausePlayback(); });
useVoiceInterruption(pausePlayback);
onBeforeUnmount(pausePlayback);
const shown = computed(() => formatVoiceDuration(elapsedMs.value));
const keyboardLabel = computed(() => hasSession.value || preview.value || requestPending.value
  ? t('composer.returnKeyboard') : t('composer.returnKeyboardIdle'));
const unavailable = computed(() => props.submitting || requestPending.value);
const offlineHint = computed(() => props.sendBlocked ? t("composer.voiceOfflineHint") : undefined);
const countdown = computed(() => Math.ceil((maxMs - elapsedMs.value) / 1000));
function escape() {
  if (confirmingDiscard.value) confirmingDiscard.value = false;
  else askDiscard();
}
watch([confirmingDiscard, paused], () => {
  void nextTick(() => {
    const button = returnButton.value?.$el as HTMLButtonElement | undefined;
    const target = button?.parentElement?.querySelector<HTMLButtonElement>(
      confirmingDiscard.value ? ".voice-discard-confirm button" : paused.value ? ".voice-preview button:enabled" : ".voice-record",
    );
    if (target && canFocusFlareModalTarget(target)) target.focus({ preventScroll: true });
  });
});
</script>

<template>
  <section v-flare-motion="{ kind: 'peer', key: 'review', appear: paused }" @keydown.esc.stop.prevent="escape" class="composer-voice-inline" :class="{ 'is-preview': paused }" :aria-label="t('composer.voice')">
    <FlareIconButton ref="returnButton" size="md" :icon="flareIcons.keyboard" :disabled="submitting" :title="keyboardLabel" :ariaLabel="keyboardLabel" @click="askDiscard" />
    <div v-if="confirmingDiscard" class="voice-discard-confirm" role="group" :aria-label="t('composer.voiceDiscardConfirm')">
      <span class="voice-discard-question">{{ t('composer.voiceDiscardConfirm') }}</span>
      <FlareButton size="sm" variant="ghost" :disabled="submitting" @click="confirmingDiscard = false">{{ t('common.cancel') }}</FlareButton>
      <FlareButton size="sm" variant="danger" :disabled="submitting" @click="confirmDiscard">{{ t('composer.discardRecording') }}</FlareButton>
    </div>
    <template v-else-if="!paused">
      <FlareButton class="voice-record" size="md" variant="secondary"
        :icon="recording ? flareIcons.pause : flareIcons.mic" :disabled="unavailable" :loading="requestPending"
        :aria-label="requestPending ? t('composer.requestingMicrophone') : recording ? t('composer.pauseRecording') : t('composer.startRecording')"
        @click="recording ? pauseTap() : emit('start')">
        <span v-if="recording" class="voice-recording-dot" aria-hidden="true" />
        <span>{{ requestPending ? t('composer.requestingMicrophone') : recording ? t('composer.pauseRecording') : t('composer.startRecording') }}</span>
        <time v-if="recording" role="timer" aria-live="off">{{ shown }}</time>
      </FlareButton>
      <span v-if="recording" class="voice-levels" aria-hidden="true">
        <i v-for="(peak, i) in levels" :key="i" :style="{ height: (10 + peak * 90) + '%' }" />
      </span>
      <span v-if="recording && !sendBlocked && countdown <= 10" class="voice-limit">{{ t('voicePress.countdown', { count: countdown }) }}</span>
      <span v-if="idle" class="voice-limit">{{ t('composer.voiceMaxDuration', { seconds: Math.round(maxMs / 1000) }) }}</span>
      <FlareIconButton v-if="hasSession || requestPending" size="md" :icon="flareIcons.delete" :disabled="submitting" :title="t('composer.discardRecording')" :ariaLabel="t('composer.discardRecording')" @click="askDiscard" />
    </template>
    <template v-else>
      <span v-if="!offlineHint" class="voice-limit" role="status">{{ atLimit ? t("voicePress.full") : t("voicePress.paused") }}</span>
      <div class="voice-preview">
        <FlareIconButton size="md" :icon="playing ? flareIcons.pause : flareIcons.play" :disabled="!preview || submitting" :title="t('composer.previewRecording')" :ariaLabel="t('composer.previewRecording')" :toggle="true" :active="playing" :aria-busy="playbackPending" @click="togglePlayback" />
        <div class="voice-scrubber">
          <time aria-hidden="true">{{ formatVoiceDuration(position) }} −{{ formatVoiceDuration(remaining) }}</time>
          <span class="voice-levels" aria-hidden="true">
            <i v-for="(peak, i) in levels" :key="i" :style="{ height: (10 + peak * 90) + '%' }" :class="{ 'is-played': i * elapsedMs < position * levels.length }" />
          </span>
          <FlareSlider class="voice-seek" :min="0" :max="elapsedMs" :model-value="position"
            :disabled="!preview || submitting || !elapsedMs" :aria-label="t('composer.seekRecording')"
            :aria-value-text="t('voicePreviewTime', { elapsed: clock(position), remaining: clock(remaining) })"
            @update:model-value="scrub = $event" @change="seek" @pointercancel="scrub = undefined"
            @keydown.left.prevent="seek(position - 100)" @keydown.right.prevent="seek(position + 100)"
          />
        </div>
      </div>
      <div class="voice-review-actions">
        <FlareIconButton size="md" :icon="flareIcons.delete" :disabled="submitting" :title="t('composer.discardRecording')" :ariaLabel="t('composer.discardRecording')" @click="askDiscard" />
        <FlareIconButton v-if="hasSession && !atLimit" size="md" :icon="flareIcons.mic" :disabled="submitting" :title="t('composer.resumeRecording')" :ariaLabel="t('composer.resumeRecording')" @click="pausePlayback(); emit('resume')" />
        <FlareIconButton size="md" variant="solid" :icon="flareIcons.send" :disabled="!preview || sendBlocked || submitting || tooShort" :aria-busy="submitting" :title="offlineHint || sendLabel" :ariaLabel="sendLabel" :aria-description="offlineHint" @click="emit('send')" />
      </div>
    </template>
    <audio v-if="previewUrl" ref="audio" :src="previewUrl" @timeupdate="playbackMs = (audio?.currentTime ?? 0) * 1000" @ended="ended" @pause="playing = false" />
  </section>
  <p v-if="offlineHint" role="status" class="voice-offline">{{ offlineHint }}</p>
</template>

<style scoped>
.composer-voice-inline {
  --voice-control-gap: var(--flare-size-spacing-xs);
  display: flex; align-items: center; gap: var(--voice-control-gap); flex-wrap: wrap;
  min-height: var(--flare-size-layout-touch-target); width: 100%; box-sizing: border-box;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
}
.composer-voice-inline > :first-child, .voice-review-actions { flex: none; }
.composer-voice-inline :deep(button) {
  min-width: var(--flare-size-layout-touch-target);
  min-height: var(--flare-size-layout-touch-target);
  height: auto;
  white-space: normal;
}
.voice-record { flex: 1 1 max-content; min-width: 0; max-width: 100%; }
.voice-record :deep(span) { flex-wrap: wrap; overflow-wrap: anywhere; }
.composer-voice-inline time { color: var(--flare-color-text-secondary); font-size: max(.8125rem, var(--flare-size-font-size-md)); font-variant-numeric: tabular-nums; white-space: nowrap; }
.composer-voice-inline audio { display: none; }
.voice-preview { display: flex; flex: 1 1 10rem; align-items: center; min-width: 0; gap: var(--voice-control-gap); }
.voice-scrubber { position: relative; display: flex; flex: 1; flex-direction: column; justify-content: center; min-width: var(--flare-size-layout-touch-target); height: var(--flare-size-layout-touch-target); }
.voice-levels { display: flex; flex: 1; align-items: center; gap: 1px; height: var(--flare-size-icon-size-md); color: var(--flare-color-primary-text); }
.voice-levels i { flex: 1; background: currentColor; border-radius: var(--flare-size-radius-full); }
.voice-scrubber .voice-levels { position: absolute; inset: auto 0 0; pointer-events: none; }
.voice-scrubber i:not(.is-played) { opacity: .35; }
.voice-scrubber time { position: absolute; inset: 0 0 auto; text-align: center; line-height: 1; pointer-events: none; }
.voice-seek { width: 100%; min-width: 0; min-height: var(--flare-size-layout-touch-target); margin: 0; height: var(--flare-size-layout-touch-target); box-sizing: border-box; padding: 0; cursor: pointer; }
.voice-review-actions { display: flex; flex-wrap: wrap; margin-inline-start: auto; align-items: center; gap: var(--voice-control-gap); }
.voice-limit { color: var(--flare-color-text-secondary); font-size: max(.8125rem, var(--flare-size-font-size-md)); overflow-wrap: anywhere; }
.voice-offline {
  margin: 0;
  padding-block-end: var(--flare-size-spacing-xs);
  color: var(--flare-color-warning-text);
  text-align: center;
  font-size: var(--flare-size-font-size-sm);
}
.voice-discard-confirm { display: flex; flex-wrap: wrap; flex: 1; align-items: center; min-width: 0; gap: var(--flare-size-spacing-xs); }
.voice-discard-question { flex: 1 1 8rem; min-width: 0; color: var(--flare-color-text-primary); font-size: var(--flare-size-font-size-md); }
.voice-recording-dot { width: var(--flare-size-spacing-xs); height: var(--flare-size-spacing-xs); border-radius: var(--flare-size-radius-full); background: var(--flare-color-error); animation: voice-record-pulse 1s ease-in-out infinite alternate; }
@keyframes voice-record-pulse { to { opacity: 0.35; } }
@container flare-composer (max-width: 639px) { .composer-voice-inline { padding-inline: 0; } }
@container flare-composer (max-width: 22em) {
  .composer-voice-inline.is-preview { flex-wrap: wrap; }
  .is-preview .voice-preview { display: contents; }
  .is-preview .voice-scrubber { order: -1; flex-basis: 100%; }
  .voice-review-actions { margin-inline-start: auto; }
}
@media (prefers-reduced-motion: reduce) { .voice-recording-dot { animation: none; } }
</style>
