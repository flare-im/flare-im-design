<script setup lang="ts">
import { animateFlare, animateFlareFrames, motionTiming, stopMotion } from "../../composables/motion";
import { voiceHintMs } from "./enhanced/voice-press";
import { computed, onBeforeUnmount, onMounted, ref, watch } from "vue";
import { formatVoiceDuration, type VoiceRecorder } from "../../composables/composer/useVoiceRecorder";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import FlareIcon from "../general/FlareIcon.vue";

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
const countdown = computed(() => !props.cancelling && !props.offline && seconds.value > 0 && seconds.value <= 10);
const tip = computed(() => Boolean(props.hint || requestPending.value));
const phoneCue = computed(() => props.phone && !tip.value);
const heldLevels = ref<number[]>();
const result = computed(() => props.cancelling ? t("voicePress.cancel")
  : props.offline ? t("voicePress.keep") : t("voicePress.send"));
const helper = computed(() => props.cancelling
  ? (props.phone ? t("voicePress.slideBack") : t("voicePress.moveBack"))
  : (props.phone ? t("voicePress.slide") : t("voicePress.move")));

const cue = ref<HTMLElement>();
let observer: ResizeObserver | undefined;
let pane: HTMLElement | null;
function place() {
  const node = cue.value;
  const root = node?.parentElement;
  if (!node || !root) return;
  const area = root.getBoundingClientRect();
  if (phoneCue.value) {
    const top = Math.max(0, pane?.getBoundingClientRect().top ?? 0);
    node.style.setProperty("--pane-height", (area.bottom - top) + "px");
    node.style.setProperty("--composer-height", area.height + "px");
    return;
  }
  const key = root.querySelector(".composer-toolbar__voice");
  if (!key) return;
  const mic = key.getBoundingClientRect();
  const middle = mic.left + mic.width / 2 - area.left;
  const left = Math.max(8, Math.min(middle - node.offsetWidth / 2, area.width - node.offsetWidth - 8));
  node.style.setProperty("--left", left + "px");
  node.style.setProperty("--tip", Math.max(18, Math.min(middle - left, node.offsetWidth - 18)) + "px");
  // Anchor to the visible key inside the larger pointer target.
  const inset = parseFloat(getComputedStyle(key).paddingTop) || 0;
  node.style.setProperty("--key-top", (area.bottom - mic.top - inset) + "px");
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
  const node = cue.value;
  const root = node?.parentElement;
  if (!node || !root) return;
  // Skip wrappers that only contain the composer. The chat may be one pane in a split view.
  pane = root.parentElement;
  while (pane && pane.clientHeight <= root.offsetHeight) pane = pane.parentElement;
  enter();
  if (typeof ResizeObserver !== "undefined") {
    observer = new ResizeObserver(place);
    observer.observe(node);
    observer.observe(root);
    if (pane) observer.observe(pane);
  }
});
watch([() => props.hint, requestPending], enter, { flush: "post" });
watch(() => props.cancelling, cancelling => {
  heldLevels.value = cancelling ? levels.value : undefined;
  stopCue();
});
onBeforeUnmount(() => { stopCue(); observer?.disconnect(); });
</script>

<template>
  <div ref="cue" class="voice-cue" :class="{
    'is-hint': tip, 'is-phone': phoneCue, 'is-mouse': !phone && !tip, 'is-cancel': cancelling,
  }">
    <span v-if="tip" role="status">{{ hint || t('composer.requestingMicrophone') }}</span>
    <template v-else>
      <div class="voice-orb">
        <span class="voice-meter" aria-hidden="true">
          <i v-for="(peak, i) in heldLevels ?? levels" :key="i" :style="{ height: (12 + peak * 88) + '%' }" />
        </span>
        <time role="timer" aria-live="off">{{ formatVoiceDuration(elapsedMs) }}</time>
      </div>
      <div :class="{ 'voice-floor': phone }">
        <div class="voice-instruction">
          <strong role="status">{{ result }}</strong>
          <span class="voice-move">
            <span aria-hidden="true">{{ cancelling ? '↓' : '↑' }}</span>
            <span>{{ helper }}<template v-if="countdown"> · {{ t('voicePress.countdown', { count: seconds }) }}</template></span>
          </span>
        </div>
        <div v-if="phone" class="voice-grip" aria-hidden="true">
          <FlareIcon :name="cancelling ? 'close' : 'mic'" :size="26" />
        </div>
      </div>
    </template>
  </div>
</template>

<style scoped>
.voice-cue {
  --signal: var(--flare-color-primary);
  position: absolute;
  z-index: 21;
  left: var(--left);
  bottom: calc(var(--key-top) + 10px);
  width: min(226px, 96%, 100% - 16px);
  box-sizing: border-box;
  padding: 13px 16px 14px;
  color: var(--flare-color-message-status-on-outgoing);
  background: var(--signal);
  border-radius: 19px;
  text-align: center;
  overflow-wrap: anywhere;
  line-height: 1.4;
  user-select: none;
  pointer-events: none;
  font-family: var(--flare-component-font-family);
  font-size: max(.8125rem, var(--flare-size-font-size-md));
  font-weight: 500;
  box-shadow: var(--flare-shadow-md);
}
.is-cancel { --signal: var(--flare-color-error); }
.is-mouse::after, .is-hint::after, .is-phone .voice-orb::after {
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
.voice-orb { display: flex; align-items: center; gap: 14px; font-size: max(.9375rem, var(--flare-size-font-size-xl)); }
.voice-orb time { font-variant-numeric: tabular-nums; white-space: nowrap; letter-spacing: .01em; }
.voice-meter { display: flex; flex: 1; min-width: 0; justify-content: space-between; align-items: center; height: 29px; }
.voice-meter i { width: 2.5px; border-radius: var(--flare-size-radius-full); background: currentColor; }
.voice-instruction { display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 4px 14px; }
.voice-move { display: inline-flex; align-items: center; gap: 4px; }
.voice-move [aria-hidden] { flex: none; width: 14px; }
.is-phone .voice-move [aria-hidden] { width: 16px; }
.is-mouse .voice-instruction { margin-top: 9px; }
.is-mouse strong { font-weight: 500; }
.is-phone {
  container-type: size;
  inset: auto 0 0;
  width: 100%; height: var(--pane-height);
  display: flex; flex-direction: column; justify-content: end; align-items: center;
  overflow: hidden; padding: 0; border-radius: 0; box-shadow: none;
  background: linear-gradient(
    rgb(from var(--flare-color-scrim) r g b / var(--flare-opacity-voice-hint)),
    rgb(from var(--flare-color-scrim) r g b / var(--flare-opacity-back))
  );
  -webkit-backdrop-filter: blur(2px);
  backdrop-filter: blur(2px);
}
.is-phone .voice-orb {
  --tip: 50%;
  position: relative; background: var(--signal); padding: 14px 20px; gap: 16px;
  width: min(246px, 82%); min-height: 68px; font-size: max(1.0625rem, 17px); font-weight: 600;
  box-sizing: border-box; border-radius: 24px; box-shadow: var(--flare-shadow-md);
}
.is-phone .voice-meter { height: 36px; }
.is-phone .voice-meter i { width: 3px; }
.voice-floor {
  position: relative; isolation: isolate; box-sizing: border-box;
  /* The curved edge dips 10px at the sides. Let the floor shrink in very short panes. */
  flex-basis: calc(var(--composer-height) + 10px);
  display: flex; flex-direction: column; justify-content: center;
  width: 100%; margin-top: 28px; padding: 22px 12px max(18px, env(safe-area-inset-bottom));
  font-size: max(.9375rem, var(--flare-size-font-size-xl)); color: var(--flare-color-text-secondary);
}
.voice-floor::before {
  content: ""; position: absolute; z-index: -1; inset: 0 -18% -1px;
  background: var(--flare-color-bg-primary); border-radius: 50% 50% 0 0 / 30px 30px 0 0;
}
.voice-floor .voice-instruction { column-gap: 18px; }
.voice-floor strong {
  font-size: max(1.0625rem, 17px); font-weight: 600; letter-spacing: .015em; color: var(--flare-color-text-primary);
}
.voice-grip {
  display: grid; place-items: center; width: 52px; height: 52px; border-radius: 50%; margin: 14px auto 0;
  background: var(--flare-color-bg-selected); color: var(--flare-color-primary-text);
}
.is-cancel .voice-grip {
  color: var(--flare-color-error-text);
  background: color-mix(in srgb, currentColor calc(100% * var(--flare-opacity-tint-weak)), var(--flare-color-bg-primary));
}
.is-phone.is-cancel strong { color: var(--flare-color-error-text); }
@container (max-height: 320px) {
  .is-phone .voice-orb { min-height: 54px; padding-block: 6px; }
  .voice-floor { margin-top: 16px; padding: 10px; }
  .voice-floor .voice-instruction { min-height: var(--flare-size-layout-touch-target-min); }
  .voice-floor strong { font-size: max(1rem, var(--flare-size-font-size-2xl)); }
  .voice-grip { display: none; }
}
@media (prefers-reduced-transparency: reduce), (prefers-contrast: more) {
  .is-phone { background: var(--flare-color-bg-secondary); -webkit-backdrop-filter: none; backdrop-filter: none; }
}
@media (prefers-reduced-motion: reduce) {
  .voice-meter i { height: 30% !important; }
}
</style>
