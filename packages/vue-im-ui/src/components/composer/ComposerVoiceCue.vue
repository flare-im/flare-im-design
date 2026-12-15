<script setup lang="ts">
import { animateFlare, animateFlareFrames, motionTiming, stopMotion } from "../../composables/motion";
import { voiceHintMs } from "./enhanced/voice-press";
import { computed, onBeforeUnmount, onMounted, ref, watch } from "vue";
import { formatVoiceDuration, type VoiceRecorder } from "../../composables/composer/useVoiceRecorder";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

const props = defineProps<{
  hint: string;
  phone: boolean;
  cancelling: boolean;
  offline: boolean;
  recorder: VoiceRecorder;
}>();
const { t } = useFlareI18n();
const { elapsedMs, levels, maxMs, requestPending } = props.recorder;
const seconds = computed(() => Math.ceil((maxMs - elapsedMs.value) / 1000));
const result = computed(() => props.cancelling ? t("voicePress.cancel")
  : props.offline ? t("voicePress.keep") : t("voicePress.send"));
const helper = computed(() => props.cancelling
  ? (props.phone ? t("voicePress.slideBack") : t("voicePress.moveBack"))
  : (props.phone ? t("voicePress.slide") : t("voicePress.move")));

const cue = ref<HTMLElement>();
let observer: ResizeObserver | undefined;
function place() {
  const node = cue.value;
  const root = node?.parentElement;
  const key = root?.querySelector(".composer-toolbar__voice");
  if (!node || !root || !key) return;
  const area = root.getBoundingClientRect(), mic = key.getBoundingClientRect();
  const middle = mic.left + mic.width / 2 - area.left;
  const left = Math.max(8, Math.min(middle - node.offsetWidth / 2, area.width - node.offsetWidth - 8));
  node.style.left = left + "px";
  node.style.setProperty("--tip", (middle - left) + "px");
  node.style.setProperty("--key-top", (area.bottom - mic.top) + "px");
}
function stopCue() {
  const node = cue.value;
  if (!node) return;
  stopMotion(node);
  for (const part of node.querySelectorAll<HTMLElement>(".voice-orb, .voice-instruction")) stopMotion(part);
}
function enter() {
  place();
  const node = cue.value;
  if (!node || props.cancelling) return;
  const fast = motionTiming(node, "fast");
  if (!fast.duration) return;
  if (props.hint) {
    const edge = fast.duration / voiceHintMs;
    animateFlareFrames(node, [
      { opacity: 0, translate: "0 var(--flare-size-component-voice-tip-offset)", easing: fast.easing },
      { opacity: 1, translate: "0 0", offset: edge },
      { opacity: 1, offset: 1 - edge, easing: fast.easing },
      { opacity: 0 },
    ], { duration: voiceHintMs });
    return;
  }
  if (requestPending.value) return;
  const orb = props.phone ? node.querySelector<HTMLElement>(".voice-orb") : node;
  if (orb) animateFlare(orb, {
    opacity: "var(--flare-opacity-voice)", translate: "0 var(--flare-size-component-voice-offset)",
    scale: "var(--flare-size-component-voice-scale)",
  }, "fast");
  const note = node.querySelector<HTMLElement>(".voice-instruction");
  if (!props.phone || !note) return;
  const normal = motionTiming(node, "normal");
  if (normal.duration) animateFlareFrames(note, [
    { translate: "0 var(--flare-size-component-voice-hint-offset)", opacity: "var(--flare-opacity-voice-hint)", easing: normal.easing },
    { opacity: 1, offset: fast.duration / normal.duration },
    { translate: "0 0", opacity: 1 },
  ], { duration: normal.duration });
}
onMounted(() => {
  enter();
  if (typeof ResizeObserver !== "undefined" && cue.value?.parentElement) {
    observer = new ResizeObserver(place);
    observer.observe(cue.value);
    observer.observe(cue.value.parentElement);
  }
});
watch([() => props.hint, requestPending], enter, { flush: "post" });
watch(() => props.cancelling, stopCue);
onBeforeUnmount(() => { stopCue(); observer?.disconnect(); });
</script>

<template>
  <div ref="cue" class="voice-cue" :class="{
    'is-hint': hint || requestPending, 'is-phone': phone, 'is-cancel': cancelling,
  }">
    <span v-if="hint || requestPending" role="status">{{ hint || t('composer.requestingMicrophone') }}</span>
    <template v-else>
      <div class="voice-orb">
        <span v-if="cancelling" class="voice-cross" aria-hidden="true">×</span>
        <span class="voice-meter" aria-hidden="true">
          <i v-for="(peak, i) in levels" :key="i" :style="{ height: (12 + peak * 88) + '%' }" />
        </span>
        <time role="timer" aria-live="off">{{ formatVoiceDuration(elapsedMs) }}</time>
      </div>
      <div class="voice-instruction">
        <strong role="status">{{ result }}</strong>
        <span><span aria-hidden="true">{{ cancelling ? '↓' : '↑' }}</span> {{ helper }}</span>
        <span v-if="!cancelling && !offline && seconds <= 10">{{ t('voicePress.countdown', { count: seconds }) }}</span>
      </div>
    </template>
  </div>
</template>

<style scoped>
.voice-cue {
  --signal: var(--flare-color-primary);
  --status: max(.9375rem, var(--flare-size-font-size-xl));
  --helper: max(.8125rem, var(--flare-size-font-size-md));
  position: absolute;
  z-index: 21;
  bottom: calc(var(--key-top) + 10px);
  width: min(226px, 100% - 16px);
  box-sizing: border-box;
  padding: 13px 16px;
  color: var(--flare-color-message-outgoing-foreground);
  background: var(--signal);
  border-radius: 19px;
  text-align: center;
  overflow-wrap: anywhere;
  line-height: 1.4;
  user-select: none;
  pointer-events: none;
  font-size: var(--helper);
  font-weight: 500;
  box-shadow: var(--flare-shadow-md);
}
.is-cancel { --signal: var(--flare-color-error); }
.is-phone { --status: max(1.0625rem, var(--flare-size-font-size-2xl)); }
.voice-cue::after, .is-phone .voice-orb::after {
  content: ""; position: absolute; left: var(--tip); bottom: -6px;
  width: 16px; height: 16px; border-radius: 4px; transform: translateX(-50%) rotate(45deg); background: inherit;
}
.voice-cue.is-hint {
  bottom: calc(100% + var(--flare-size-spacing-sm));
  width: max-content; max-width: calc(100% - 16px); padding: 8px 13px;
  border-radius: var(--flare-size-radius-lg);
  color: var(--flare-color-bg-primary); background: var(--flare-color-text-primary);
  font-size: max(.875rem, var(--flare-size-font-size-lg));
}
.is-hint::after { width: 9px; height: 9px; bottom: -4px; border-radius: 2px; }
.voice-orb { display: flex; align-items: center; gap: 14px; font-size: var(--status); }
.voice-orb time { font-variant-numeric: tabular-nums; white-space: nowrap; font-weight: 600; }
.voice-meter { display: flex; flex: 1; justify-content: space-between; align-items: center; height: 29px; }
.voice-meter i { width: 2.5px; border-radius: var(--flare-size-radius-full); background: currentColor; }
.voice-cross { font-size: 1.6em; line-height: 1; }
.voice-instruction { display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 4px 14px; margin-top: 9px; }
.voice-instruction strong { font-size: var(--status); }
.is-phone:not(.is-hint) {
  width: min(246px, 100% - 16px); bottom: calc(100% + 12px);
  padding: 0; background: transparent; box-shadow: none;
}
.is-phone:not(.is-hint)::after { display: none; }
.is-phone .voice-orb {
  position: relative; background: var(--signal); padding: 14px 20px; min-height: 68px;
  box-sizing: border-box; border-radius: 24px; box-shadow: var(--flare-shadow-md);
}
.is-phone .voice-meter { height: 36px; }
.is-phone .voice-meter i { width: 3px; }
.is-phone .voice-instruction {
  margin-top: 18px; padding: 10px; border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-primary); color: var(--flare-color-text-secondary); box-shadow: var(--flare-shadow-md);
}
.is-phone strong { color: var(--flare-color-text-primary); }
.is-phone.is-cancel strong { color: var(--flare-color-error-text); }
@media (prefers-reduced-motion: reduce) {
  .voice-meter i { height: 30% !important; }
}
</style>
