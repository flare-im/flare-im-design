<script setup lang="ts">
import { computed, getCurrentInstance, ref } from "vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import {
  lifecycleToMessageStatus,
  type MessageLifecycle,
  type MessageStatusState,
} from "../../shared/contracts/message-lifecycle";
import { flareListSeparator } from "../../shared/contracts/message-receipt";
import MessageDoubleCheckIcon from "./MessageDoubleCheckIcon.vue";
import { flareIcons } from "../../shared/icons";

// The mark of the viewer's own message (spec/message-receipt-vectors.json markRules.mark): pending three dots,
// sending a static clock, sent one check (已发送), read a double check (对方已读), failed a red round exclamation badge
// that retries when the host listens for resend — and, offline, stays but says why instead (`retryUnavailableReason`).
const props = withDefaults(
  defineProps<{
    status: MessageStatusState;
    lifecycle?: MessageLifecycle;
    /** The one compact glyph row (the old over-media pill is gone: nothing is drawn over content). */
    variant?: "inline";
    tone?: "default" | "onOutgoing";
    /** Failed while retry cannot run (offline): the badge stays, retry is disabled and this reason is shown. */
    retryUnavailableReason?: string;
  }>(),
  { variant: "inline", tone: "default", lifecycle: undefined, retryUnavailableReason: undefined },
);

const emit = defineEmits<{
  (event: "resend"): void;
}>();

const { t, locale } = useFlareI18n();
const instance = getCurrentInstance();

const effectiveStatus = computed<MessageStatusState>(() => {
  if (props.lifecycle) return lifecycleToMessageStatus(props.lifecycle);
  return props.status;
});
const STATE_KEYS: Record<MessageStatusState, string> = {
  pending: "message.pending",
  sending: "message.sending",
  sent: "message.sent",
  read: "message.peerRead",
  failed: "message.sendFailedRetry",
};
const canResend = computed(() => Boolean(instance?.vnode.props?.onResend));
const stateLabel = computed(() => {
  if (effectiveStatus.value !== "failed" || (canResend.value && !props.retryUnavailableReason)) {
    return t(STATE_KEYS[effectiveStatus.value]);
  }
  return [t("message.failed"), props.retryUnavailableReason].filter(Boolean).join(flareListSeparator(locale.value));
});
const toneClass = computed(() => props.tone === "onOutgoing" ? "on-outgoing" : "default");
/** Tapped while retry cannot run: the reason shows beside the badge until the pointer or focus leaves. */
const reasonShown = ref(false);

function onFailedClick(): void {
  if (props.retryUnavailableReason) {
    reasonShown.value = true;
    return;
  }
  emit("resend");
}
</script>

<template>
  <span
    class="message-status"
    :class="[`message-status--${effectiveStatus}`, `message-status--${toneClass}`]"
    :role="effectiveStatus === 'failed' && canResend ? undefined : 'status'"
    :aria-label="effectiveStatus === 'failed' && canResend ? undefined : stateLabel"
  >
    <span v-if="effectiveStatus === 'pending'" class="status-pending" :title="stateLabel" aria-hidden="true">
      <svg class="status-icon" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">
        <circle cx="3.5" cy="8" r="1.5" />
        <circle cx="8" cy="8" r="1.5" />
        <circle cx="12.5" cy="8" r="1.5" />
      </svg>
    </span>

    <span v-else-if="effectiveStatus === 'sending'" class="status-progress" :title="stateLabel" aria-hidden="true">
      <component :is="flareIcons.clock" class="status-icon" />
    </span>

    <span v-else-if="effectiveStatus === 'sent'" class="status-sent" :title="stateLabel" aria-hidden="true">
      <component :is="flareIcons.check" class="status-icon status-one-check" />
    </span>

    <span v-else-if="effectiveStatus === 'read'" class="status-read" :title="stateLabel" aria-hidden="true">
      <MessageDoubleCheckIcon class="status-icon" />
    </span>

    <template v-else-if="effectiveStatus === 'failed' && canResend">
      <button
        type="button"
        class="status-failed"
        :title="retryUnavailableReason || stateLabel"
        :aria-label="stateLabel"
        :aria-disabled="retryUnavailableReason ? 'true' : undefined"
        @click.stop="onFailedClick"
        @mouseleave="reasonShown = false"
        @blur="reasonShown = false"
      >
        <svg class="status-badge" viewBox="0 0 16 16" aria-hidden="true">
          <circle cx="8" cy="8" r="8" class="status-badge__disc" />
          <rect x="7" y="3.5" width="2" height="6" rx="1" class="status-badge__mark" />
          <circle cx="8" cy="12" r="1.1" class="status-badge__mark" />
        </svg>
      </button>
      <span v-if="reasonShown && retryUnavailableReason" class="status-failed__reason" role="status">{{ retryUnavailableReason }}</span>
    </template>

    <span v-else-if="effectiveStatus === 'failed'" class="status-failed" :title="stateLabel" aria-hidden="true">
      <svg class="status-badge" viewBox="0 0 16 16" aria-hidden="true">
        <circle cx="8" cy="8" r="8" class="status-badge__disc" />
        <rect x="7" y="3.5" width="2" height="6" rx="1" class="status-badge__mark" />
        <circle cx="8" cy="12" r="1.1" class="status-badge__mark" />
      </svg>
    </span>
  </span>
</template>

<style scoped>
.message-status {
  display: flex;
  align-items: center;
  flex-shrink: 0;
}

.status-icon {
  width: var(--flare-size-icon-size-sm);
  height: var(--flare-size-icon-size-sm);
  display: block;
}

.status-failed {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  padding: 0;
  border: 0;
  background: transparent;
  color: var(--flare-color-message-status-failed);
  cursor: pointer;
  position: relative;
}

button.status-failed::before {
  content: "";
  position: absolute;
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
}

button.status-failed[aria-disabled="true"] { cursor: not-allowed; }

button.status-failed:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: 2px;
  border-radius: var(--flare-size-radius-full);
}

.status-badge {
  display: block;
  width: var(--flare-size-component-read-receipt-ring-size);
  height: var(--flare-size-component-read-receipt-ring-size);
}

.status-badge__disc { fill: currentColor; }
.status-badge__mark { fill: var(--flare-color-bg-primary); }

.status-failed__reason {
  margin-inline-start: var(--flare-size-spacing-xs);
  font-size: var(--flare-size-font-size-xs);
  line-height: var(--flare-size-line-height-tight);
  color: var(--flare-color-message-status-failed);
  white-space: nowrap;
}

.message-status--pending .status-icon,
.message-status--sending .status-icon {
  opacity: 0.72;
  color: var(--flare-color-message-status-pending);
}

.status-sent .status-icon {
  color: var(--flare-color-message-status-sent);
  opacity: 0.92;
}

.status-read .status-icon {
  color: var(--flare-color-message-status-read);
}

.message-status--on-outgoing .status-icon {
  color: var(--flare-color-message-status-on-outgoing);
}


.message-status--on-outgoing .status-failed {
  color: var(--flare-color-message-status-failed);
}
</style>
