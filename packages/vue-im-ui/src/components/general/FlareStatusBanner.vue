<script setup lang="ts">
// A compact status strip (connection / sync / runtime state) with an optional
// pulsing dot and an optional inline action. Replaces the per-app bespoke
// runtime/connection/sync banners.
//
// `floating` is for a banner a host lifts out of the page flow and hangs over the
// content (a global connection notice, say). The inline fill is the tone at 10%:
// right on the page's own surface, but as an overlay the content underneath shows
// straight through it and the two sets of words collide. The floating form puts the
// tint on an opaque surface and adds the elevation that says it is above the page.
//
// `title` and `dismissible` (Vue only) make the same strip carry a notice a person reads once and
// puts away — a console's platform announcement: a bold first line over the text, and a close key
// that reports `dismiss` (the host remembers what was dismissed). Without them nothing changes.
//
// `strip` runs the banner edge to edge across a pane (the connection notice over a list): no frame or
// corners, no dot, the neutral tone on the secondary ground and its action as a link. `busy` draws a
// turning ring in place of the dot (同步中); a busy strip is the quieter, smaller line.
import type { FlareTone } from "../../shared/contracts/tone";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import FlareIcon from "./FlareIcon.vue";
import FlareIconTile from "./FlareIconTile.vue";
import type { FlareIconName } from "../../shared/icons";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { useFlareResultMotion } from "../../composables/useFlareFeedback";

withDefaults(
  defineProps<{
    text: string;
    tone?: FlareTone;
    dot?: boolean;
    pulse?: boolean;
    actionText?: string;
    actionDisabled?: boolean;
    /** Lead a grouped page with a status card. The action sits next to the title. */
    card?: boolean;
    floating?: boolean;
    /** A bold first line over the text (a notice's subject). */
    title?: string;
    /** Draw a close key that reports `dismiss`; the host removes the banner and remembers it. */
    dismissible?: boolean;
    icon?: FlareIconName;
    announce?: boolean;
    strip?: boolean;
    busy?: boolean;
  }>(),
  { tone: "info", dot: true, pulse: false, floating: false, title: undefined, dismissible: false, announce: true, strip: false, busy: false },
);
const emit = defineEmits<{ (e: "action"): void; (e: "dismiss"): void }>();
const { t } = useFlareI18nOptional();
const { isH5 } = useFlareAdaptiveSafe();
const vResultMotion = useFlareResultMotion();
</script>

<template>
  <div
    class="flare-status-banner"
    v-result-motion="tone === 'danger' && actionText && !busy ? { kind: 'peer', key: true, appear: true } : undefined"
    :class="[`flare-status-banner--${tone}`, { 'is-card': card, 'is-floating': floating, 'is-strip': strip, 'is-busy': busy, 'is-phone': isH5 }]"
    :role="announce ? 'status' : undefined"
    :aria-live="announce ? 'polite' : undefined"
  >
    <FlareIconTile v-if="card && icon" :icon="icon" size="quick" />
    <FlareIcon v-else-if="icon" :name="icon" />
    <span v-else-if="busy" aria-hidden="true" class="flare-status-banner__ring" />
    <span
      v-else-if="dot && !strip"
      aria-hidden="true"
      class="flare-status-banner__dot"
      :class="{ 'flare-status-banner__dot--pulse': pulse }"
    />
    <span v-if="title" class="flare-status-banner__body">
      <strong class="flare-status-banner__title">{{ title }}</strong>
      <span class="flare-status-banner__text">{{ text }}</span>
    </span>
    <span v-else class="flare-status-banner__text">{{ text }}</span>
    <button
      v-if="actionText"
      type="button"
      class="flare-status-banner__action"
      :disabled="actionDisabled"
      @click="emit('action')"
    >
      {{ actionText }}
    </button>
    <button
      v-if="dismissible"
      type="button"
      class="flare-status-banner__dismiss"
      :aria-label="t('common.close')"
      @click="emit('dismiss')"
    >
      <FlareIcon name="close" :size="16" />
    </button>
  </div>
</template>

<style scoped>
.flare-status-banner {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px var(--flare-size-spacing-2md);
  font-size: 13px;
  line-height: 1.4;
  border-radius: 10px;
  color: var(--flare-tone);
  background: color-mix(in srgb, var(--flare-tone) 10%, transparent);
  border: 1px solid color-mix(in srgb, var(--flare-tone) 24%, transparent);
}

/* Over content the tint alone is see-through; it needs a surface under it. */
.flare-status-banner.is-floating {
  background:
    linear-gradient(color-mix(in srgb, var(--flare-tone) 10%, transparent), color-mix(in srgb, var(--flare-tone) 10%, transparent)),
    var(--flare-color-bg-elevated);
  box-shadow: var(--flare-shadow-md);
}

/* A strip across a pane: edge to edge, no frame; the calm tone sits on the secondary ground. */
.flare-status-banner.is-strip {
  gap: var(--flare-size-spacing-2sm);
  padding: 9px var(--flare-size-spacing-lg);
  border: 0;
  border-radius: 0;
  font-size: var(--flare-size-font-size-lg);
  line-height: 1.55;
}
.flare-status-banner.is-strip.flare-status-banner--neutral { background: var(--flare-color-bg-secondary); }
/* The strip's action is a link-styled key: 48 wide, 36 high (44 on a phone), so the strip is 54 (62) high. */
.flare-status-banner.is-strip .flare-status-banner__action {
  min-width: 48px;
  min-height: var(--flare-size-layout-control-height-md);
  padding: 0 var(--flare-size-spacing-2sm);
  border-radius: var(--flare-size-radius-md);
  color: var(--flare-color-primary-text);
  font-weight: 500;
  text-decoration: none;
}
.flare-status-banner.is-strip.is-phone .flare-status-banner__action { min-height: var(--flare-size-layout-touch-target-min); }
.flare-status-banner.is-strip.is-busy { gap: var(--flare-size-spacing-2xs); padding-block: 6px; font-size: var(--flare-size-font-size-md); }
.flare-status-banner.is-strip.is-busy .flare-status-banner__text { color: var(--flare-color-text-secondary); }
.flare-status-banner__ring {
  flex: none;
  box-sizing: border-box;
  width: 14px;
  height: 14px;
  border: 2px solid var(--flare-color-bg-selected);
  border-top-color: var(--flare-color-primary);
  border-radius: 50%;
  animation: flare-status-turn var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-status-turn { to { transform: rotate(360deg); } }

.flare-status-banner--info {
  --flare-tone: var(--flare-color-info);
}
.flare-status-banner--success {
  --flare-tone: var(--flare-color-success);
}
.flare-status-banner--warning {
  --flare-tone: var(--flare-color-warning);
}
.flare-status-banner--danger {
  --flare-tone: var(--flare-color-error);
}
.flare-status-banner--neutral {
  --flare-tone: var(--flare-color-text-secondary);
}

.flare-status-banner__dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  flex: none;
  background: currentColor;
}

.flare-status-banner__dot--pulse {
  animation: flare-status-pulse var(--flare-transition-refresh-loop) infinite;
}

.flare-status-banner__text {
  flex: 1;
  min-width: 0;
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}

.flare-status-banner__action {
  flex: none;
  font: inherit;
  font-weight: 600;
  cursor: pointer;
  color: var(--flare-color-text-primary);
  background: none;
  border: none;
  min-width: 48px;
  min-height: 48px;
  max-width: 50%;
  overflow-wrap: anywhere;
  padding: 8px;
  text-decoration: underline;
  text-underline-offset: 2px;
}

.flare-status-banner__action:focus-visible { outline: 2px solid currentColor; outline-offset: 2px; }
/* A mouse or trackpad needs a 28 pt key, not a 48 pt touch target that makes a one-line banner twice as tall. */
@media (pointer: fine) {
  .flare-status-banner__action { min-width: 0; min-height: 28px; padding: 4px 8px; }
}

.flare-status-banner__body {
  display: flex;
  flex: 1;
  flex-direction: column;
  gap: var(--flare-size-spacing-3xs);
  min-width: 0;
}
.flare-status-banner__title {
  color: var(--flare-color-text-primary);
  font-weight: var(--flare-size-font-weight-semibold);
  overflow-wrap: anywhere;
}
.flare-status-banner__action:disabled { cursor: default; opacity: var(--flare-opacity-disabled); }

/* Keep the full second line for the explanation, even with a trailing action. */
.flare-status-banner.is-card {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) fit-content(38%) auto;
  align-items: start;
  gap: 0;
  padding: var(--flare-size-spacing-xl);
  border: none;
  border-radius: var(--flare-size-radius-2xl);
  background: var(--flare-color-bg-primary);
  font-size: var(--flare-size-font-size-lg);
  line-height: var(--flare-size-line-height-normal);
}
.is-card > :is(.flare-icon-tile, .flare-status-banner__dot, .flare-status-banner__ring) {
  grid-area: 1 / 1 / 3 / 2;
  margin-inline-end: var(--flare-size-spacing-2md);
}
.is-card .flare-status-banner__body { display: contents; }
.is-card .flare-status-banner__title { grid-area: 1 / 2; font-size: var(--flare-size-font-size-3xl); }
.is-card .flare-status-banner__text { grid-area: 1 / 2; color: var(--flare-color-text-secondary); }
.is-card .flare-status-banner__body .flare-status-banner__text {
  grid-area: 2 / 2 / 3 / 4;
  margin-top: var(--flare-size-spacing-xs);
}
.is-card .flare-status-banner__action {
  grid-area: 1 / 3;
  min-width: var(--flare-size-layout-touch-target-min);
  min-height: var(--flare-size-layout-touch-target-min);
  max-width: none;
  margin-block: calc(-1 * var(--flare-size-spacing-sm));
  padding: 0;
  margin-inline-start: var(--flare-size-spacing-sm);
  text-decoration: none;
  color: var(--flare-color-primary-text);
}
.is-card .flare-status-banner__dismiss { grid-area: 1 / 4; }
@media (max-width: 360px) {
  .flare-status-banner.is-card { padding: var(--flare-size-spacing-2md); }
}
/* The close key keeps the touch target the action key has, and sits at the top of a two-line notice. */
.flare-status-banner__dismiss {
  display: inline-flex;
  flex: none;
  align-self: flex-start;
  align-items: center;
  justify-content: center;
  min-width: var(--flare-size-layout-touch-target);
  min-height: var(--flare-size-layout-touch-target);
  margin: calc(var(--flare-size-spacing-sm) * -1) calc(var(--flare-size-spacing-2md) * -1) calc(var(--flare-size-spacing-sm) * -1) 0;
  padding: 0;
  border: none;
  border-radius: var(--flare-size-radius-md);
  color: var(--flare-color-text-secondary);
  background: none;
  cursor: pointer;
}
.flare-status-banner__dismiss:focus-visible { outline: 2px solid currentColor; outline-offset: -4px; }
@media (hover: hover) {
  .flare-status-banner__dismiss:hover { color: var(--flare-color-text-primary); }
}

@keyframes flare-status-pulse {
  0%,
  100% {
    opacity: 1;
  }
  50% {
    opacity: 0.35;
  }
}

@media (prefers-reduced-motion: reduce) {
  .flare-status-banner__dot--pulse,
  .flare-status-banner__ring {
    animation: none;
  }
}
.flare-auth-shell .flare-status-banner:not(.is-floating) {
  margin-top: 18px;
  padding: 0;
  border: none;
  background: transparent;
  font-size: .95rem;
  line-height: 1.5;
  gap: 7px;
  align-items: flex-start;
}
.flare-auth-shell .flare-status-banner--success { color: var(--flare-color-auth-success); }
.flare-auth-shell .flare-status-banner--danger { color: var(--flare-color-error-text); }
.flare-auth-shell .flare-status-banner > .flare-icon { margin-top: .13em; flex: none; }
.flare-auth-shell .flare-status-banner__text { color: inherit; white-space: normal; overflow-wrap: anywhere; }
.flare-auth-shell .flare-status-banner__action { min-height: var(--flare-size-layout-touch-target); }
</style>
