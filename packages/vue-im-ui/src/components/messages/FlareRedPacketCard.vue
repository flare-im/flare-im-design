<script setup lang="ts">
import RedPacketGlyph from "./RedPacketGlyph.vue";
import FlareIcon from "../general/FlareIcon.vue";
import { computed, getCurrentInstance } from "vue";
import {
  flareRedPacketCardBadge,
  flareRedPacketCardDimmed,
  flareRedPacketCardStatus,
  type FlareRedPacketCardState,
  type FlareRedPacketKind,
} from "../../shared/contracts/red-packet";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareMessageQuote } from "../../shared/message-renderers";
import MessageCardQuote from "./MessageCardQuote.vue";

// A red packet card (red packet v5, spec/red-packet-vectors.json card / cardBadge): the greeting, the kind badge,
// "For {name}" on exclusive packets and one status line — never an amount, not even the viewer's own. The card is
// the message's card surface; the timeline draws no bubble around it.
const props = withDefaults(
  defineProps<{
    /** Greeting on the packet, e.g. "恭喜发财，大吉大利". */
    blessing: string;
    /** Immutable packet brand snapshot; absent on historical packets. */
    brandName?: string;
    /** Packet kind: lucky and exclusive draw a badge, normal none. */
    kind?: FlareRedPacketKind;
    /** Exclusive packets: the designated member's name ("给 某某"). */
    recipientName?: string;
    /** What the card shows (flareRedPacketCardState of the public and personal layers). */
    state?: FlareRedPacketCardState;
    disabled?: boolean;
    busy?: boolean;
    statusLabel?: string;
  }>(),
  { kind: "normal", recipientName: undefined, state: "unopened", disabled: false, busy: false, statusLabel: undefined },
);
const emit = defineEmits<{ (e: "open"): void }>();

const { t } = useFlareI18nOptional();
const rowQuote = useFlareMessageQuote();
rowQuote?.claim();
const quoteShown = computed(() => rowQuote?.active() ? rowQuote : null);
// Every state but busy and disabled stays tappable: the host routes by the viewer's tapAction.
const blocked = computed(() => props.disabled || props.busy);
const instance = getCurrentInstance();
const dimmed = computed(() => flareRedPacketCardDimmed(props.state));
const badge = computed(() => flareRedPacketCardBadge(props.kind, props.recipientName));
const STATUS_KEYS = {
  busy: "redPacket.busy",
  tapToOpen: "redPacket.tapToOpen",
  view: "redPacket.view",
  claimed: "redPacket.received",
  finished: "redPacket.finished",
  expired: "redPacket.expired",
  refunded: "redPacket.refunded",
  unavailable: "redPacket.unavailable",
} as const;
const status = computed(() => {
  const key = flareRedPacketCardStatus(props);
  return key === "statusLabel" ? props.statusLabel ?? "" : t(STATUS_KEYS[key]);
});
// The button's name: the blessing and the status line, so a screen reader says what the packet is and
// what tapping it does, not just "button" (the glyph is decorative, the brand line is not news).
const accessibleName = computed(() => t("redPacket.cardLabel", { blessing: props.blessing, status: status.value }));
</script>

<template>
  <div
    class="flare-red-packet"
    :class="[`is-${state}`, { 'is-dimmed': dimmed, 'has-quote': $slots.quote || quoteShown }]"
    :data-state="state"
  >
    <div v-if="$slots.quote || quoteShown" class="flare-red-packet__quote">
      <slot name="quote"><MessageCardQuote v-if="quoteShown" :preview="quoteShown.preview()" :locate="quoteShown.locate()" /></slot>
    </div>
    <button
      type="button"
      class="flare-red-packet__open"
      :disabled="blocked"
      :aria-busy="busy"
      :aria-label="accessibleName"
      @click="!blocked && emit('open')"
    >
      <RedPacketGlyph class="flare-red-packet__glyph" />
      <span class="flare-red-packet__body">
        <span class="flare-red-packet__blessing">{{ blessing }}</span>
        <span class="flare-red-packet__status" :aria-live="busy ? 'polite' : 'off'" data-red-packet-status="true">{{ status }}</span>
      </span>
      <span class="flare-red-packet__brand">
        <span v-if="badge.badge" class="flare-red-packet__kind" data-red-packet-badge="true">{{ t(`redPacket.badge.${badge.badge}`) }}</span>
        <span v-if="badge.recipient" class="flare-red-packet__recipient" data-red-packet-recipient="true">{{ t("redPacket.forRecipient", { name: badge.recipient }) }}</span>
        <span class="flare-red-packet__brand-name">{{ brandName?.trim() || t("redPacket.brand") }}</span>
        <span v-if="!blocked && instance?.vnode.props?.onOpen" class="flare-red-packet__details">{{ t("redPacket.cardDetails") }} <FlareIcon name="chevron-right" size="sm" /></span>
      </span>
    </button>
  </div>
</template>

<style scoped>
/* Every colour the card paints goes through these slots, so a spent packet is one block of overrides
   below rather than a second set of rules. */
.flare-red-packet {
  --rp-start: var(--flare-color-red-packet-end);
  --rp-middle: var(--flare-color-red-packet-end);
  --rp-end: var(--flare-color-red-packet-end);
  --rp-gold: var(--flare-color-red-packet-gold);

  --rp-gold-deep: var(--flare-color-red-packet-gold-deep);
  --rp-text: var(--flare-color-red-packet-on-surface);
  --rp-status: var(--flare-color-red-packet-on-surface);
  --rp-soft: var(--flare-color-red-packet-on-surface);
  --rp-rule: color-mix(in srgb, var(--flare-color-red-packet-on-surface) 28%, transparent);
  display: flex;
  flex-direction: column;
  width: var(--flare-size-component-red-packet-card-width);
  max-width: 100%;
  min-height: var(--flare-size-layout-touch-target);
  min-width: 0;
  box-sizing: border-box;
  padding: 0;
  border: none;
  border-radius: var(--flare-size-radius-xl);
  text-align: left;
  color: var(--rp-status);
  background: linear-gradient(135deg, var(--rp-start) 0%, var(--rp-middle) 52%, var(--rp-end) 100%);

  position: relative;
  overflow: hidden;
  transition: transform var(--flare-transition-fast), filter var(--flare-transition-fast);
}
.flare-red-packet__quote { padding: var(--flare-size-spacing-2md) var(--flare-size-spacing-2md) 0; }
.flare-red-packet__open {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  align-items: center;
  gap: var(--flare-size-spacing-md);
  width: 100%;
  min-width: 0;
  min-height: var(--flare-size-layout-touch-target);
  box-sizing: border-box;
  padding: var(--flare-size-spacing-lg) var(--flare-size-spacing-lg) 0;
  border: 0;
  border-radius: inherit;
  background: transparent;
  color: inherit;
  font: inherit;
  text-align: start;
  cursor: pointer;
  transition: transform var(--flare-transition-fast), filter var(--flare-transition-fast);
}
.flare-red-packet.has-quote .flare-red-packet__open { padding-top: var(--flare-size-spacing-sm); }
.flare-red-packet__open:hover:not(:disabled) { filter: brightness(1.03); }
.flare-red-packet__open:active:not(:disabled) { transform: scale(var(--flare-size-component-press-scale)); }
.flare-red-packet__open:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-red-packet__open:disabled { cursor: default; }
/* Opened, emptied or expired: the same envelope, quieter — every colour mixed with fadedMixTarget by the
   shared ratio (redPacketFadedMix, spec/red-packet-vectors.json → faded), the way a spent packet reads in
   every mainstream chat. The target is white in light mode and a deep red in dark mode, so the hue stays
   and a spent packet never glows on a dark page. The words take fadedInk: white on the light face is under
   3:1, the deep ink is 4.75:1 on its darkest stop (the light dark-mode ink at least 5.5:1). It stays a
   button — tapping it shows who got what. Busy and disabled are not spent: they keep this face. */
.flare-red-packet.is-dimmed {
  --rp-mix: calc(var(--flare-size-component-red-packet-faded-mix) * 100%);
  --rp-start: color-mix(in srgb, var(--flare-color-red-packet-start), var(--flare-color-red-packet-faded-mix-target) var(--rp-mix));
  --rp-middle: color-mix(in srgb, var(--flare-color-red-packet-middle), var(--flare-color-red-packet-faded-mix-target) var(--rp-mix));
  --rp-end: color-mix(in srgb, var(--flare-color-red-packet-end), var(--flare-color-red-packet-faded-mix-target) var(--rp-mix));
  --rp-gold: color-mix(in srgb, var(--flare-color-red-packet-gold), var(--flare-color-red-packet-faded-mix-target) var(--rp-mix));

  --rp-gold-deep: color-mix(in srgb, var(--flare-color-red-packet-gold-deep), var(--flare-color-red-packet-faded-mix-target) var(--rp-mix));
  --rp-text: var(--flare-color-red-packet-faded-ink);
  --rp-status: var(--flare-color-red-packet-faded-ink);
  --rp-soft: color-mix(in srgb, var(--flare-color-red-packet-faded-ink) 72%, transparent);
  --rp-rule: color-mix(in srgb, var(--flare-color-red-packet-faded-ink) 18%, transparent);
  box-shadow: none;
}
.flare-red-packet__glyph {
  width: 40px;
  height: 46px;
  outline: 1px solid color-mix(in srgb, var(--rp-gold) 36%, transparent);
  outline-offset: -2px;
  border-radius: var(--flare-size-radius-md);
}
.flare-red-packet__details { display: flex; align-items: center; margin-inline-start: auto; white-space: nowrap; }
.flare-red-packet__body { flex: 1; min-width: 0; z-index: 1; }
.flare-red-packet__blessing {
  display: block;
  font-size: var(--flare-size-font-size-2xl);
  line-height: var(--flare-size-line-height-snug);
  font-weight: var(--flare-size-font-weight-semibold);
  color: var(--rp-text);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-red-packet__status {
  display: block;
  margin-top: var(--flare-size-spacing-xs);
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-size-line-height-snug);
  color: var(--rp-status);
  overflow-wrap: anywhere;
}

.flare-red-packet__brand {
  grid-column: 1 / -1;
  display: flex;
  align-items: baseline;
  gap: var(--flare-size-spacing-sm);
  width: 100%;
  padding-block: var(--flare-size-spacing-sm);
  border-top: 1px solid var(--rp-rule);
  font-size: var(--flare-size-font-size-md);
  font-weight: var(--flare-size-font-weight-medium);
  line-height: var(--flare-size-line-height-snug);
  color: var(--rp-soft);
  z-index: 1;
}
.flare-red-packet__kind {
  flex: none;
}
.flare-red-packet__recipient {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-red-packet__brand-name { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
@media (prefers-reduced-motion: reduce) {
  .flare-red-packet__open { transition: none; }
  .flare-red-packet__open:active:not(:disabled) { transform: none; }
}
</style>
