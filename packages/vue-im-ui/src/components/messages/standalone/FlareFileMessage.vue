<script setup lang="ts">
import { vFlareLoop } from "../../../composables/visible-loop";
import { computed, getCurrentInstance } from "vue";
import MsgIcon from "./MsgIcon.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";

// Presentational — the host owns the file URL and does the actual fetch on
// `download` (and `open` for the card); the component never touches the URL.
// The file is a card of its own in the timeline (spec/message-surface-vectors.json): a type badge naming the
// extension (override it with the `icon` slot), the name and size, and a round trailing key. `state` mirrors the
// host's download lifecycle so the trailing key reflects it. The key is a download until the file is saved
// (`openFolder`, or `downloaded` right after the save), then a folder that emits `reveal` — the host shows the file
// in its folder, or passes `idle` again when the file is gone. Without an `open` / `download` listener the matching
// affordance is not rendered.
type FileState = "idle" | "downloading" | "downloaded" | "openFolder" | "unavailable" | "moved" | "failed";

const props = withDefaults(
  defineProps<{
    name?: string;
    size?: string;
    ext?: string;
    description?: string;
    state?: FileState;
    cancelSave?: () => void;
    downloadLabel?: string;
  }>(),
  { name: "file", size: "", ext: "", description: "", state: "idle", downloadLabel: "" },
);
const emit = defineEmits<{ (e: "open"): void; (e: "download"): void; (e: "reveal"): void }>();
const { t } = useFlareI18nOptional();
const instance = getCurrentInstance();
// Read from the vnode at render time so a host that wires `download` later
// (once its media action resolves) gets the affordance.
const hasListener = (name: "onOpen" | "onDownload") => Boolean(instance?.vnode.props?.[name]);
const saved = computed(() => props.state === "openFolder" || props.state === "downloaded");

// The badge tone by type, from the tile tones: documents red, sheets green, every other file amber.
const SHEETS = new Set(["XLS", "XLSX", "CSV", "NUMBERS"]);
const badgeTone = computed(() => {
  const ext = props.ext.toUpperCase();
  if (ext === "PDF") return "red";
  return SHEETS.has(ext) ? "green" : "amber";
});
const storageLabel = computed(() => {
  if (saved.value) return t("mediaMessage.savedToDevice");
  if (props.state === "moved") return t("common.fileMoved");
  if (props.state === "failed") return t("common.downloadFailed");
  return "";
});
const actionLabel = computed(() => {
  if (saved.value) return t("common.showInFolder");
  switch (props.state) {
    case "downloading":
      return props.cancelSave ? t("media.cancelSave") : t("messageMenu.downloadingMedia");
    case "moved": return t("common.resave");
    case "failed": return t("common.retry");
    case "unavailable":
      return t("mediaMessage.noDownloadUrl");
    default:
      return props.downloadLabel || t("messageMenu.downloadMedia");
  }
});
const actionIcon = computed(() => (saved.value ? "folder" : storageLabel.value ? "refresh" : "download"));
const actionDisabled = computed(() => props.state === "downloading" && !props.cancelSave);

function onAction(): void {
  if (actionDisabled.value) return;
  if (props.state === "downloading") props.cancelSave?.();
  else if (saved.value) emit("reveal");
  else emit("download");
}
</script>
<template>
  <div v-flare-loop="state === 'downloading'" class="fm-file" :class="{ 'fm-file--saved': saved, [`fm-file--${state}`]: true }">
    <component
      :is="hasListener('onOpen') ? 'button' : 'div'"
      :type="hasListener('onOpen') ? 'button' : undefined"
      :title="name"
      class="main"
      @click="hasListener('onOpen') && emit('open')"
    >
      <slot name="icon">
        <span class="ic" :class="[`ic--${badgeTone}`, { 'ic--page': ext }]" aria-hidden="true">
          <span v-if="ext" class="extension">{{ ext }}</span>
          <MsgIcon v-else name="file" size="md" />
        </span>
      </slot>
      <span class="meta">
        <b>{{ name }}</b>
        <small v-if="storageLabel" class="file-storage-status">{{ storageLabel }}</small>
        <small v-if="description" class="desc">{{ description }}</small>
        <small v-if="size" class="sub">{{ size }}</small>
      </span>
    </component>
    <span v-if="state === 'unavailable'" class="dl" role="img" :aria-label="actionLabel" :title="actionLabel">
      <MsgIcon name="error" size="md" />
    </span>
    <button
      v-else-if="hasListener('onDownload')"
      type="button"
      class="dl"
      :disabled="actionDisabled"
      :aria-label="actionLabel"
      :title="actionLabel"
      @click.stop="onAction"
    >
      <MsgIcon v-if="state === 'downloading' && cancelSave" name="close" size="md" />
      <span v-else-if="state === 'downloading'" class="spin" aria-hidden="true" />
      <MsgIcon v-else :name="actionIcon" size="md" />
    </button>
    <span v-if="state === 'downloading'" class="bar" aria-hidden="true"><span /></span>
  </div>
</template>
<style scoped>
/* The prototype's file card: white, a hairline, r12, padding 6 8 6 5. */
.fm-file {
  position: relative;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 3px;
  box-sizing: border-box;
  width: min(var(--flare-component-rich-card-width), 100%);
  padding: 6px var(--flare-size-spacing-sm) 6px 5px;
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-card);
  color: var(--flare-color-text-primary);
  background: var(--flare-color-bg-primary);
}
.main {
  display: flex;
  flex: 1;
  align-items: center;
  gap: 11px;
  min-width: 0;
  padding: var(--flare-size-spacing-sm);
  border: 0;
  border-radius: var(--flare-size-radius-md);
  color: inherit;
  font: inherit;
  text-align: start;
  background: none;
  cursor: default;
}
button.main { cursor: pointer; }
button.main:hover { background: var(--flare-color-bg-tertiary); }
button.main:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
/* A 35x44 page (prototype .vf-file): a folded corner, two short text lines, the extension at its foot. */
.ic {
  position: relative;
  display: grid;
  flex: 0 0 35px;
  place-items: end center;
  height: var(--flare-size-layout-avatar-size);
  padding-bottom: var(--flare-size-spacing-sm);
  box-sizing: border-box;
  border-radius: var(--flare-size-radius-sm);
  font-size: var(--flare-size-font-size-xs);
  font-weight: 700;
  line-height: 1;
}
.ic--page::before {
  content: "";
  position: absolute;
  top: 0;
  inset-inline-end: 0;
  width: var(--flare-size-spacing-2sm);
  height: var(--flare-size-spacing-2sm);
  border-end-start-radius: var(--flare-size-radius-xs);
  background: currentColor;
  opacity: 0.22;
}
/* The two lines: one bar and its shadow 4 below. */
.ic--page::after {
  content: "";
  position: absolute;
  top: 15px;
  inset-inline: 9px;
  height: 2px;
  border-radius: 1px;
  background: currentColor;
  box-shadow: 0 4px 0 currentColor;
  opacity: 0.38;
}
.ic--red { color: var(--flare-color-tile-red-foreground); background: var(--flare-color-tile-red-background); }
/* Tile red on its tint is 4.46:1. Keep the badge artwork in tile red and
   give only the small extension lettering the contrast it needs. */
.ic--red .extension { color: color-mix(in srgb, currentColor 97%, var(--flare-color-text-primary)); }
.ic--green { color: var(--flare-color-tile-green-foreground); background: var(--flare-color-tile-green-background); }
.ic--amber { color: var(--flare-color-tile-amber-foreground); background: var(--flare-color-tile-amber-background); }
.meta { display: flex; flex: 1; flex-direction: column; min-width: 0; }
.meta b {
  display: -webkit-box;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  font-size: var(--flare-text-message-font-size);
  font-weight: var(--flare-size-font-weight-semibold);
  line-height: 1.38;
  overflow-wrap: anywhere;
}
.meta .file-storage-status { white-space: normal; overflow-wrap: anywhere; }
.meta small {
  margin-top: var(--flare-size-spacing-xs);
  overflow: hidden;
  color: var(--flare-color-message-meta-foreground);
  font-size: var(--flare-text-caption-font-size);
  line-height: 1.45;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.dl {
  display: grid;
  flex: none;
  place-items: center;
  width: var(--flare-size-layout-touch-target-min);
  height: var(--flare-size-layout-touch-target-min);
  padding: 0;
  border: 0;
  border-radius: var(--flare-size-radius-full);
  color: var(--flare-color-primary-text);
  background: var(--flare-color-bg-tertiary);
  cursor: pointer;
  transition: background-color var(--flare-component-motion-fast), color var(--flare-component-motion-fast);
}
.dl:hover:not(:disabled) { background: var(--flare-color-message-selected-background); }
.dl:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.dl:disabled { cursor: default; }
.fm-file--unavailable .dl { color: var(--flare-color-message-status-failed); background: none; cursor: default; }
.fm-file--unavailable .meta { opacity: 0.72; }
/* A saved file's key is the folder, in the quiet tone: it goes somewhere else rather than fetching. */
.fm-file--saved .dl { color: var(--flare-color-message-meta-foreground); }
.spin {
  width: var(--flare-size-icon-size-sm);
  height: var(--flare-size-icon-size-sm);
  border: 2px solid color-mix(in srgb, currentColor 26%, transparent);
  border-top-color: currentColor;
  border-radius: 50%;
  animation: fm-file-spin var(--flare-transition-refresh-loop) infinite;
  animation-play-state: var(--flare-loop-state, paused);
}
@keyframes fm-file-spin { to { transform: rotate(360deg); } }
.bar {
  flex: 1 0 100%;
  height: 3px;
  margin-top: -4px;
  overflow: hidden;
  border-radius: var(--flare-size-radius-full);
  background: color-mix(in srgb, currentColor 16%, transparent);
}
.bar > span {
  display: block;
  width: 38%;
  height: 100%;
  border-radius: inherit;
  background: currentColor;
  animation: fm-file-progress var(--flare-transition-refresh-loop) infinite;
  animation-play-state: var(--flare-loop-state, paused);
}
@keyframes fm-file-progress {
  0% { transform: translateX(-110%); }
  50% { transform: translateX(85%); }
  100% { transform: translateX(240%); }
}
@media (prefers-reduced-motion: reduce) {
  .bar > span { width: 100%; opacity: 0.5; animation: none; }
  .spin { animation: none; }
}
</style>
