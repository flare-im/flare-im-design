<script setup lang="ts">
import { computed, getCurrentInstance, ref } from "vue";
import type {
  MessageEphemeralState,
  MessageLifecycle,
  MessageStatusState,
} from "../../shared/contracts/message-lifecycle";
import { lifecycleToMessageStatus } from "../../shared/contracts/message-lifecycle";
import type { FlareMessageMetaPlacement } from "../../shared/contracts/message-surface";
import {
  flareListSeparator,
  flareMessageReadRingLabel,
  flareMessageReceiptPresentation,
  type FlareMessageReadSummary,
} from "../../shared/contracts/message-receipt";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import MessageStatus from "./MessageStatus.vue";
import { NIcon } from "naive-ui";
import { flareIcons } from "../../shared/icons";

// The time, edited / ephemeral labels and the receipt mark of one message (spec/message-meta-placement-vectors.json,
// spec/message-receipt-vectors.json marks). `placement` says where the row sits; the bubble lays it out. A failure is
// drawn beside the time as a retry badge. A valid group read summary turns
// the mark into the 17 read ring (P5-4), a button opening the receipt list when the host listens for readReceiptOpen.
const props = withDefaults(defineProps<{
  timestamp?: string;
  edited?: boolean;
  pinned?: boolean;
  status?: MessageStatusState;
  lifecycle?: MessageLifecycle;
  ephemeral?: MessageEphemeralState;
  density?: "compact" | "normal";
  tone?: "default" | "onOutgoing";
  placement?: FlareMessageMetaPlacement;
  readSummary?: FlareMessageReadSummary;
  retryUnavailableReason?: string;
}>(), {
  timestamp: "",
  edited: false,
  pinned: false,
  ephemeral: "none",
  density: "compact",
  tone: "default",
  placement: "bubbleFooter",
  readSummary: undefined,
});

const emit = defineEmits<{ (event: "readReceiptOpen"): void; (event: "resend"): void }>();
const { t, locale } = useFlareI18n();
const instance = getCurrentInstance();
const toneClass = computed(() => props.tone === "onOutgoing" ? "on-outgoing" : "default");
const resolvedEphemeral = computed(() => props.lifecycle?.ephemeral ?? props.ephemeral);
const ephemeralLabel = computed(() => {
  if (resolvedEphemeral.value === "readOnce") return t("messageReadOnce");
  if (resolvedEphemeral.value === "burnAfterRead") return t("messageBurnAfterRead");
  if (resolvedEphemeral.value === "expired") return t("message.expired");
  return "";
});
const hasReceipt = computed(() => props.status !== undefined || Boolean(props.lifecycle));
const effectiveStatus = computed<MessageStatusState>(() =>
  props.lifecycle ? lifecycleToMessageStatus(props.lifecycle) : props.status ?? "sent",
);
// The summary only reaches the meta of the viewer's own group messages (the bubble decides), so a summary means a
// group: without a valid one the mark falls back to the send status.
const receipt = computed(() => flareMessageReceiptPresentation({
  conversationKind: props.readSummary ? "group" : undefined,
  self: true,
  status: effectiveStatus.value,
  readSummary: props.readSummary,
}));
const ring = computed(() => (hasReceipt.value && effectiveStatus.value !== "failed" ? receipt.value.ring : null));
const ringLabel = computed(() => (ring.value ? flareMessageReadRingLabel(ring.value, t) : ""));
const hovered = ref(false);
const focused = ref(false);
const ringButtonLabel = computed(() => `${ringLabel.value}${flareListSeparator(locale.value)}${t("message.readRingOpen")}`);
const ringTappable = computed(() => Boolean(instance?.vnode.props?.onReadReceiptOpen));
/** The sector of a partly read ring: from 12 o'clock clockwise by the read fraction, in a 0..16 box. */
const ringSector = computed(() => {
  const fraction = ring.value?.fraction ?? 0;
  const angle = fraction * 2 * Math.PI;
  const x = 8 + 6 * Math.sin(angle);
  const y = 8 - 6 * Math.cos(angle);
  return `M8 8 L8 2 A6 6 0 ${fraction > 0.5 ? 1 : 0} 1 ${x.toFixed(3)} ${y.toFixed(3)} Z`;
});
// The mark: a group message without a ring shows one check, never a double check.
const markStatus = computed<MessageStatusState>(() => (receipt.value.mark === "check" ? "sent" : effectiveStatus.value));
const showMark = computed(() => hasReceipt.value && !ring.value && effectiveStatus.value !== "failed");
</script>

<template>
  <footer
    v-if="placement !== 'none'"
    class="message-meta-row"
    :class="[`message-meta-row--${density}`, `message-meta-row--${toneClass}`, `message-meta-row--${placement}`]"
    :data-placement="placement"
  >
    <span v-if="pinned" class="message-meta-row__pin" role="img" :aria-label="t('message.pinnedTitle')" :title="t('message.pinnedTitle')"><n-icon size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="flareIcons.pin" /></span>
    <span v-if="timestamp" class="message-meta-row__text">{{ timestamp }}</span>
    <span v-if="edited" class="message-meta-row__text message-meta-row__edited">{{ t("message.edited") }}</span>
    <span v-if="ephemeralLabel" class="message-meta-row__text">{{ ephemeralLabel }}</span>
    <span v-if="hasReceipt" class="message-meta-row__mark">
      <component
        :is="ringTappable ? 'button' : 'span'"
        v-if="ring"
        :type="ringTappable ? 'button' : undefined"
        class="message-meta-row__ring"
        :class="`message-meta-row__ring--${ring.state}`"
        :role="ringTappable ? undefined : 'img'"
        :aria-label="ringTappable ? ringButtonLabel : ringLabel"
        :title="ringLabel"
        @mouseenter="hovered = true"
        @mouseleave="hovered = false"
        @focus="focused = true"
        @blur="focused = false"
        :data-read-ring="ring.state"
        v-on="ringTappable ? { click: (event: MouseEvent) => { event.stopPropagation(); emit('readReceiptOpen'); } } : {}"
      >
        <span v-if="hovered || focused" class="message-meta-row__tip" role="tooltip">{{ ringLabel }}</span>
        <svg class="message-meta-row__ring-glyph" viewBox="0 0 16 16" aria-hidden="true">
          <template v-if="ring.state === 'all'">
            <circle cx="8" cy="8" r="7.25" class="message-meta-row__ring-fill" />
            <path d="M4.8 8.2 7 10.3 11.2 5.9" class="message-meta-row__ring-check" />
          </template>
          <template v-else>
            <circle cx="8" cy="8" r="7.25" class="message-meta-row__ring-track" />
            <path v-if="ring.state === 'partial'" :d="ringSector" class="message-meta-row__ring-fill" />
          </template>
        </svg>
      </component>
      <MessageStatus
        v-if="showMark"
        :status="markStatus"
        :tone="tone"
        variant="inline"
      />
      <MessageStatus
        v-else-if="effectiveStatus === 'failed'"
        class="message-failed-badge"
        status="failed"
        :retry-unavailable-reason="retryUnavailableReason"
        v-on="instance?.vnode.props?.onResend ? { resend: () => emit('resend') } : {}"
      />
    </span>
  </footer>
</template>

<style scoped>
.message-meta-row__mark {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-component-read-receipt-ring-size);
  height: var(--flare-size-component-read-receipt-ring-size);
}
@media (pointer: coarse) {
  .message-reactions .message-meta-row__mark {
    width: var(--flare-size-layout-touch-target-min);
    height: var(--flare-size-layout-touch-target-min);
  }
}
.message-meta-row__tip {
  position: absolute;
  bottom: 100%;
  right: 0;
  z-index: 1;
  white-space: nowrap;
  pointer-events: none;
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
  border-radius: var(--flare-size-radius-sm);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
}

.message-meta-row {
  display: flex;
  width: fit-content;
  max-width: 100%;
  margin-inline-start: auto;
  align-items: center;
  justify-content: flex-end;
  align-self: flex-end;
  min-height: var(--flare-size-icon-size-sm);
  gap: var(--flare-size-spacing-xs);
  color: var(--flare-color-message-meta-foreground);
  white-space: nowrap;
}

.message-meta-row--normal { gap: var(--flare-size-spacing-2xs); }
.message-meta-row--on-outgoing { color: var(--flare-color-message-status-on-outgoing); }
.message-meta-row__pin { display: inline-flex; align-items: center; flex: none; font-size: var(--flare-size-font-size-xs); color: var(--flare-component-message-pinned-text); }
.message-meta-row--on-outgoing .message-meta-row__pin { color: currentColor; }
/* Under a card or a picture: the timeline's own palette at the trailing edge, never over the content. */
.message-meta-row--below { color: var(--flare-color-message-meta-foreground); }

.message-meta-row__text {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  font-size: var(--flare-text-caption-font-size);
  line-height: var(--flare-text-caption-line-height);
  color: currentColor;
}

.message-meta-row__text + .message-meta-row__text::before {
  content: "·";
  margin-inline-end: var(--flare-size-spacing-xs);
}

/* The read ring (sizes.component.readReceiptRingSize): white inside an outgoing bubble, the brand accent elsewhere. */
.message-meta-row__ring {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex: none;
  padding: 0;
  border: 0;
  background: none;
  color: var(--flare-color-message-status-read);
}

.message-meta-row--on-outgoing .message-meta-row__ring { color: var(--flare-color-message-status-on-outgoing); }

.message-meta-row__ring-glyph {
  display: block;
  width: var(--flare-size-component-read-receipt-ring-size);
  height: var(--flare-size-component-read-receipt-ring-size);
}

.message-meta-row__ring-track { fill: none; stroke: currentColor; stroke-width: 1.5; }
.message-meta-row__ring-fill { fill: currentColor; }
.message-meta-row__ring-check { fill: none; stroke: var(--flare-color-bg-primary); stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }
.message-meta-row--on-outgoing .message-meta-row__ring-check { stroke: var(--flare-color-message-outgoing-background); }

button.message-meta-row__ring { cursor: pointer; }

/* The ring button's hit area is at least layout.touchTarget, drawn outside the 17 glyph so the row does not grow. */
button.message-meta-row__ring::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
  transform: translate(-50%, -50%);
}

button.message-meta-row__ring:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: 2px;
  border-radius: var(--flare-size-radius-full);
}
</style>
