<script setup lang="ts">
// The call control bar (docs/plugin-experience.md §3.3, §3.6): round keys of component.callControlSize on the call
// stage. Microphone, hang-up and speaker split the bottom row in three equal columns (a third of the bar, at most three
// keys wide), hang-up in the middle; camera, flip (phone video), switch to video and add member stand in a centred row
// above that never wraps. A long press (touch, or a held mouse button) or a right click on the microphone or speaker
// key opens that key's own device list (the `devices` slot, given `kind` and `close`); their captions name the device
// in use. Pointer devices with a keyboard get M (mic), V (camera) and Ctrl/⌘+Shift+H (hang up).
import { computed, onBeforeUnmount, onMounted, ref, useSlots, watch } from "vue";
import { NPopover, NIcon } from "naive-ui";
import { flareIcons } from "../../shared/icons";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import { useCallPhone } from "./useCallPhone";

type ListKind = "microphone" | "speaker";

const props = withDefaults(
  defineProps<{
    muted?: boolean;
    cameraOn?: boolean;
    speakerOn?: boolean;
    /** The speaker key opens the speaker list instead of switching the loudspeaker (a PC, or a phone with a headset). */
    speakerPicker?: boolean;
    /** The microphone and speaker in use, as their keys' captions; absent captions the key with its name. */
    microphoneName?: string;
    speakerName?: string;
    mode?: "audio" | "video";
    /** Show the "add participant" button (group calls). */
    showAddMember?: boolean;
    /** Show the "switch to video" button in an audio call; it emits `startVideo` and the host turns the call into video. */
    canStartVideo?: boolean;
    /** Media controls are unavailable; ending the call remains possible. */
    disabled?: boolean;
  }>(),
  { muted: false, cameraOn: true, speakerOn: false, speakerPicker: false, mode: "video", showAddMember: false, canStartVideo: false, disabled: false },
);
const emit = defineEmits<{
  (e: "toggleMute"): void;
  (e: "toggleCamera"): void;
  (e: "toggleSpeaker"): void;
  /** A device list opened on its key, so the host can refresh that kind's devices. */
  (e: "pickDevices", kind: ListKind): void;
  (e: "switchCamera"): void;
  (e: "addMember"): void;
  (e: "startVideo"): void;
  (e: "hangup"): void;
}>();
defineSlots<{ devices?(props: { kind: ListKind; close: () => void }): unknown }>();

const { t } = useFlareI18n();
const slots = useSlots();
const platform = useFlarePlatformSafe();
const micIcon = computed(() => (props.muted ? flareIcons["mic-off"] : flareIcons.mic));
const camIcon = computed(() => (props.cameraOn ? flareIcons.video : flareIcons["camera-off"]));
const speakerIcon = computed(() => (props.speakerPicker || props.speakerOn ? flareIcons.speaker : flareIcons["speaker-off"]));
// §3.3: flip (switch-camera) only in a phone's video call; the row above stands spacing.lg apart on phones.
const phone = useCallPhone();
const named = (label: string, device?: string) => (device ? `${label} · ${device}` : label);

// ── Device lists (§3.6): one per key, anchored on it ──
const openKind = ref<ListKind | null>(null);
const micKey = ref<HTMLButtonElement | null>(null);
const speakerKey = ref<HTMLButtonElement | null>(null);
const anchorOf = (kind: ListKind) => (kind === "microphone" ? micKey : speakerKey).value;
watch(() => props.disabled, disabled => { if (disabled) openKind.value = null; });
function openList(kind: ListKind): void {
  if (props.disabled || !slots.devices || openKind.value === kind) return;
  openKind.value = kind;
  emit("pickDevices", kind);
}
function closeList(): void { openKind.value = null; }
function closeOnEscape(event: KeyboardEvent): void {
  if (!openKind.value) return;
  event.preventDefault();
  event.stopPropagation();
  const anchor = anchorOf(openKind.value);
  closeList();
  anchor?.focus();
}
/** A press outside the list closes it; a press on its own key is that key's click to decide. */
function outside(event: MouseEvent | TouchEvent): void {
  if (openKind.value && !anchorOf(openKind.value)?.contains(event.target as Node)) closeList();
}
function contextMenu(kind: ListKind, event: MouseEvent): void {
  if (props.disabled || !slots.devices) return;
  event.preventDefault();
  openList(kind);
}
const LONG_PRESS_MS = 500;
let pressTimer: number | undefined;
let longPressed = false;
function pressStart(kind: ListKind, event: PointerEvent): void {
  longPressed = false;
  if (event.button !== 0) return;
  pressEnd();
  pressTimer = window.setTimeout(() => { pressTimer = undefined; longPressed = true; openList(kind); }, LONG_PRESS_MS);
}
function pressEnd(): void {
  if (pressTimer !== undefined) window.clearTimeout(pressTimer);
  pressTimer = undefined;
}
// The click that ends a long press belongs to the list; a touch long press may fire none, hence the reset.
function pressRelease(): void {
  pressEnd();
  window.setTimeout(() => { longPressed = false; });
}
function keyClick(action: () => void): void {
  if (longPressed) { longPressed = false; return; }
  action();
}
function micClick(): void { closeList(); emit("toggleMute"); }
function speakerClick(): void {
  if (!props.speakerPicker) { closeList(); emit("toggleSpeaker"); return; }
  if (openKind.value === "speaker") closeList();
  else { closeList(); openList("speaker"); }
}
onBeforeUnmount(pressEnd);

// ── PC shortcuts: only with a keyboard, never while the viewer types somewhere ──
const keys = computed(() => platform.capabilities.value.keyboardShortcut);
const hint = (label: string, key: string) => (keys.value ? `${label} (${key})` : label);
function typing(target: EventTarget | null): boolean {
  const el = target as HTMLElement | null;
  return Boolean(el?.closest?.("input, textarea, select, [contenteditable='true'], [contenteditable='']"));
}
function shortcut(event: KeyboardEvent): void {
  if (!keys.value || event.repeat || event.defaultPrevented || typing(event.target)) return;
  const key = event.key.toLowerCase();
  if (key === "h" && event.shiftKey && (event.ctrlKey || event.metaKey) && !event.altKey) {
    event.preventDefault();
    emit("hangup");
    return;
  }
  if (props.disabled || event.ctrlKey || event.metaKey || event.altKey || event.shiftKey) return;
  if (key === "m") emit("toggleMute");
  else if (key === "v" && props.mode === "video") emit("toggleCamera");
}
onMounted(() => window.addEventListener("keydown", shortcut));
onBeforeUnmount(() => window.removeEventListener("keydown", shortcut));

const popover = {
  trigger: "manual",
  placement: "top",
  showArrow: false,
  to: false,
  style: "width: var(--flare-size-component-call-device-panel-width)",
  themeOverrides: { color: "var(--flare-color-call-popover)", textColor: "var(--flare-color-call-on-stage)", borderRadius: "var(--flare-size-radius-card)", padding: "var(--flare-size-spacing-md)" },
} as const;
</script>

<template>
  <div class="flare-call-controls" :class="{ 'is-phone': phone }" @keydown.esc="closeOnEscape">
    <!-- §3.3 reading order follows the screen: the row above, then microphone, hang-up, speaker. -->
    <div v-if="mode === 'video' || canStartVideo || showAddMember" class="flare-call-controls__extras">
      <template v-if="mode === 'video'">
        <button type="button" class="flare-call-controls__btn" :disabled="disabled" role="switch" :aria-checked="cameraOn" :title="hint(t('call.camera'), 'V')" @click="emit('toggleCamera')">
          <span class="ico" :class="{ 'ico--active': !cameraOn }"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="camIcon" /></span>
          <span class="lbl">{{ t("call.camera") }}</span>
        </button>
        <button v-if="phone" type="button" class="flare-call-controls__btn" :disabled="disabled" @click="emit('switchCamera')">
          <span class="ico"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons['switch-camera']" /></span>
          <span class="lbl">{{ t("call.flip") }}</span>
        </button>
      </template>
      <button v-if="mode === 'audio' && canStartVideo" type="button" class="flare-call-controls__btn" :disabled="disabled" @click="emit('startVideo')">
        <span class="ico"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons.video" /></span>
        <span class="lbl">{{ t("call.switchToVideo") }}</span>
      </button>
      <button v-if="showAddMember" type="button" class="flare-call-controls__btn" :disabled="disabled" @click="emit('addMember')">
        <span class="ico"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons['person-add']" /></span>
        <span class="lbl">{{ t("call.addMember") }}</span>
      </button>
    </div>

    <div class="flare-call-controls__main">
      <NPopover v-bind="popover" :show="openKind === 'microphone'" @clickoutside="outside">
        <template #trigger>
          <button
            ref="micKey" type="button" class="flare-call-controls__btn" :disabled="disabled" role="switch" :aria-checked="!muted"
            :aria-label="t('call.microphone')" :title="hint(named(t('call.microphone'), microphoneName), 'M')"
            @pointerdown="pressStart('microphone', $event)" @pointerup="pressRelease" @pointerleave="pressEnd" @pointercancel="pressEnd"
            @contextmenu="contextMenu('microphone', $event)" @click="keyClick(micClick)"
          >
            <span class="ico" :class="{ 'ico--active': muted }"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="micIcon" /></span>
            <span class="lbl">{{ microphoneName || t("call.microphone") }}</span>
          </button>
        </template>
        <slot name="devices" kind="microphone" :close="closeList" />
      </NPopover>

      <button type="button" class="flare-call-controls__btn flare-call-controls__hangup" :title="hint(t('call.hangUp'), 'Ctrl/⌘+Shift+H')" @click="emit('hangup')">
        <span class="ico ico--end"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="flareIcons['end-call']" /></span>
        <span class="lbl">{{ t("call.hangUp") }}</span>
      </button>

      <NPopover v-bind="popover" :show="openKind === 'speaker'" @clickoutside="outside">
        <template #trigger>
          <button
            ref="speakerKey" type="button" class="flare-call-controls__btn" :disabled="disabled || (speakerPicker && !$slots.devices)"
            :role="speakerPicker ? 'button' : 'switch'" :aria-checked="speakerPicker ? undefined : speakerOn" :aria-haspopup="speakerPicker ? 'dialog' : undefined"
            :aria-expanded="speakerPicker ? openKind === 'speaker' : undefined" :aria-label="t('call.speaker')" :title="named(t('call.speaker'), speakerName)"
            @pointerdown="pressStart('speaker', $event)" @pointerup="pressRelease" @pointerleave="pressEnd" @pointercancel="pressEnd"
            @contextmenu="contextMenu('speaker', $event)" @click="keyClick(speakerClick)"
          >
            <span class="ico" :class="{ 'ico--active': !speakerPicker && speakerOn }"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)" :component="speakerIcon" /></span>
            <span class="lbl">{{ speakerName || t("call.speaker") }}</span>
          </button>
        </template>
        <slot name="devices" kind="speaker" :close="closeList" />
      </NPopover>
    </div>
  </div>
</template>

<style scoped>
.flare-call-controls {
  --flare-call-key: var(--flare-size-component-call-control-size);
  --flare-call-gap: var(--flare-size-spacing-2xl);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-lg);
  width: 100%;
  min-width: 0;
}
.flare-call-controls.is-phone { --flare-call-gap: var(--flare-size-spacing-lg); }
/* Each key one gap wider than its disc, so discs stand a gap apart; a narrow screen shrinks the slack, never the discs. */
.flare-call-controls__extras {
  display: flex;
  justify-content: center;
  align-items: flex-start;
  width: 100%;
}
.flare-call-controls__extras .flare-call-controls__btn { flex: 0 1 calc(var(--flare-call-key) + var(--flare-call-gap)); }
/* A third of the bar, at most three keys wide: a device name gets its column, and a wide window keeps the three together. */
.flare-call-controls__main {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, calc(var(--flare-call-key) * 3)));
  justify-content: center;
  align-items: start;
  justify-items: center;
  width: 100%;
}
.flare-call-controls__btn {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-width: var(--flare-call-key);
  max-width: 100%;
  padding: 0;
  border: none;
  background: none;
  color: inherit;
  font: inherit;
  cursor: pointer;
  /* A long press opens the device list, not the system callout or a text selection. */
  -webkit-touch-callout: none;
  user-select: none;
  touch-action: manipulation;
}
/* The focus ring follows the round key, not a square around key and label. */
.flare-call-controls__btn:focus-visible { outline: none; }
.flare-call-controls__btn:focus-visible .ico {
  outline: var(--flare-size-component-focus-ring-width) solid var(--flare-color-border-selected);
  outline-offset: var(--flare-size-component-focus-ring-offset);
}
.ico {
  display: flex;
  flex: none;
  align-items: center;
  justify-content: center;
  box-sizing: border-box;
  width: var(--flare-call-key);
  height: var(--flare-call-key);
  border-radius: var(--flare-size-radius-full);
  color: var(--flare-color-call-on-stage);
  background: var(--flare-color-call-control);
  transition:
    transform var(--flare-transition-fast),
    background var(--flare-transition-fast),
    color var(--flare-transition-fast);
}
@media (hover: hover) {
  .flare-call-controls__btn:not(:disabled):hover .ico:not(.ico--active):not(.ico--end) { background: var(--flare-color-call-control-hover); }
}
/* Pressed: the hover fill on touch too, and the 0.98 press (colour only under reduced motion, below). */
.flare-call-controls__btn:not(:disabled):active .ico { transform: scale(var(--flare-size-component-press-scale)); }
.flare-call-controls__btn:not(:disabled):active .ico:not(.ico--active):not(.ico--end) { background: var(--flare-color-call-control-hover); }
/* "off/on" state: filled, so a muted mic / a camera that is off reads at a glance. */
.ico--active {
  color: var(--flare-color-call-on-control-active);
  background: var(--flare-color-call-control-active);
}
.ico--end {
  color: var(--flare-color-call-on-stage);
  background: var(--flare-color-call-hangup);
}
.flare-call-controls__btn:active .ico--end { background: var(--flare-color-call-hangup-pressed); }
/* Up to two lines in the key's width ("Switch to video" on a phone); a device name gets the whole column before it is cut. */
.lbl {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  line-clamp: 2;
  max-width: 100%;
  overflow: hidden;
  overflow-wrap: break-word;
  text-align: center;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-call-on-stage-secondary);
}
.flare-call-controls__btn:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
@media (prefers-reduced-motion: reduce) {
  .flare-call-controls__btn:not(:disabled):active .ico { transform: none; }
}
</style>
