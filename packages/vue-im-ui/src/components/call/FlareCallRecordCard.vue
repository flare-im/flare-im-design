<script setup lang="ts">
import { computed, ref, watch } from "vue";
import FlareButton from "../general/FlareButton.vue";
import FlareModal from "../general/FlareModal.vue";
import FlareIcon from "../general/FlareIcon.vue";
import {
  flareCallDurationLabel,
  flareCallRecordAction,
  flareCallRecordStatus,
  flareCallRecordTone,
  type FlareCallEndReason,
  type FlareCallMode,
  type FlareCallRecordScope,
  type FlareCallRecordState,
  type FlareCallRecordStatus,
} from "../../shared/contracts/call";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

// The call record in the chat timeline (spec/call-record-vectors.json): the media icon, one viewer-relative status
// line, the media name and at most one action — join a group call in progress, or call back after a 1:1 call.
// Presentational only: the host maps the call plugin's record and the viewer's own facts onto these props and owns
// what join and callBack do. The card is the message's card surface; the timeline draws no bubble around it.
const props = withDefaults(
  defineProps<{
    media: FlareCallMode;
    scope: FlareCallRecordScope;
    state: FlareCallRecordState;
    /** Why an ended call ended; a missing reason reads completed. */
    endReason?: FlareCallEndReason;
    /** Talk time of a completed call, in seconds. */
    durationSeconds?: number;
    /** People in a group call in progress. */
    joinedCount?: number;
    /** The viewer started this call. */
    viewerIsInitiator: boolean;
    /** The host's visible conversation title and timeline time for direct call details. */
    peer?: string;
    timeLabel?: string;
    initiatorName?: string;
    /** Host-decided: a group call in progress the viewer is not in. */
    canJoin: boolean;
    /** Host-decided: calls are available for this conversation. */
    canCallBack: boolean;
    /** The call plugin is unavailable: the record stays, the action goes. */
    disabled?: boolean;
    /** The action the viewer took is in flight: it shows progress and does not take another tap. */
    busy?: boolean;
  }>(),
  { endReason: undefined, durationSeconds: undefined, joinedCount: undefined, disabled: false, busy: false },
);
const emit = defineEmits<{ (e: "join"): void; (e: "callBack"): void }>();

const { t } = useFlareI18n();
const STATUS_KEYS: Record<FlareCallRecordStatus, string> = {
  waitingAnswer: "callRecord.waitingAnswer",
  incoming: "callRecord.incoming",
  groupRinging: "callRecord.groupRinging",
  inCall: "callRecord.inCall",
  groupOngoing: "callRecordGroupOngoing",
  groupInProgress: "callRecord.groupInProgress",
  duration: "callRecord.duration",
  groupEndedDuration: "callRecordGroupEndedDuration",
  groupEnded: "callRecord.groupEnded",
  cancelledByYou: "callRecord.cancelledByYou",
  cancelledByCaller: "callRecord.cancelledByCaller",
  declinedByPeer: "callRecord.declinedByPeer",
  declinedByYou: "callRecord.declinedByYou",
  noAnswer: "callRecord.noAnswer",
  missed: "callRecord.missed",
  peerBusy: "callRecord.peerBusy",
  missedBusy: "callRecord.missedBusy",
  unavailable: "callRecord.unavailable",
  failed: "callRecord.failed",
};

const status = computed(() => flareCallRecordStatus(props));
const tone = computed(() => flareCallRecordTone(status.value));
const action = computed(() => flareCallRecordAction(props));
const statusText = computed(() =>
  t(STATUS_KEYS[status.value], {
    n: props.joinedCount ?? 0,
    duration: flareCallDurationLabel(props.durationSeconds ?? 0),
  }),
);
const mediaText = computed(() => (props.media === "video" ? t("callRecord.video") : t("callRecord.voice")));
const actionLabel = computed(() => (action.value === "join" ? t("callRecord.join") : t("callRecord.callBack")));
const mediaLabel = computed(() => {
  const detail = props.scope === "single"
    ? t(props.viewerIsInitiator ? "callRecordDirectionOutgoing" : "callRecordDirectionIncoming")
    : props.initiatorName && t("callRecordStartedBy", { name: props.initiatorName });
  return detail ? `${mediaText.value} · ${detail}` : mediaText.value;
});
// The group is named by what the card says; the button inside names itself.
const accessibleName = computed(() => t("callRecord.label", { media: mediaLabel.value, status: statusText.value }));

const inspectOnly = computed(() => props.scope === "group" && props.state === "ended" && !props.disabled);
const details = ref(false);
const confirming = ref(false);
watch([action, inspectOnly, () => props.busy, () => props.media], () => {
  details.value = false;
  confirming.value = false;
});
function confirmCallBack() {
  confirming.value = false;
  if (!props.busy && action.value === "callBack") emit("callBack");
}
function onCardAction() {
  if ((action.value === "callBack" || inspectOnly.value) && !props.busy) details.value = true;
}
function onAction() {
  if (props.busy || !action.value) return;
  if (!details.value) return;
  details.value = false;
  if (action.value === "join") emit("join");
  else confirming.value = true;
}
</script>

<template>
  <div
    class="flare-call-record"
    :class="[`is-${tone}`, { 'is-live-group': scope === 'group' && state === 'ongoing', 'has-action': action || inspectOnly, 'has-action-control': action || inspectOnly }]"
    :role="action === 'callBack' || inspectOnly ? 'button' : 'group'"
    :tabindex="(action === 'callBack' || inspectOnly) && !busy ? 0 : undefined"
    :aria-busy="busy || undefined"
    @click="onCardAction"
    @keydown.enter.self.prevent="onCardAction"
    @keydown.space.self.prevent="onCardAction"
    :aria-label="accessibleName"
    :data-status="status"
    :data-tone="tone"
  >
    <span class="flare-call-record__icon" aria-hidden="true">
      <FlareIcon :name="media === 'video' ? 'video' : 'phone'" size="md" />
    </span>
    <span class="flare-call-record__body" aria-hidden="true">
      <span class="flare-call-record__status" data-call-record-status="true">{{ statusText }}</span>
      <span class="flare-call-record__media">{{ mediaLabel }}</span>
    </span>
    <FlareButton
      v-if="action === 'join'"
      class="flare-call-record__action"
      variant="tonal"
      size="sm"
      :label="actionLabel"
      :loading="busy"
      :data-call-record-action="action"
      @click="details = true"
    />
    <FlareIcon v-else-if="action === 'callBack' || inspectOnly" name="chevron-right" size="sm" aria-hidden="true" />
  </div>
  <FlareModal :open="details" :title="`${t('callRecordDetails')} · ${mediaText}`" @close="details = false">
    <p v-if="scope === 'single' && peer">{{ peer }}</p>
    <p v-if="scope === 'single' && timeLabel">{{ timeLabel }}</p>
    <p>{{ statusText }}</p>
    <template #footer>
      <FlareButton variant="secondary" :label="t(inspectOnly ? 'common.close' : 'common.cancel')" @click="details = false" />
      <FlareButton v-if="!inspectOnly" :label="action === 'join' ? t('callRecordJoinCall') : actionLabel" :disabled="busy || !action" @click="onAction" />
    </template>
  </FlareModal>
  <FlareModal :open="confirming" :title="`${actionLabel} · ${mediaText}`" @close="confirming = false">
    <p>{{ t('callRecord.confirmCallBack', { media: mediaText }) }}</p>
    <template #footer>
      <FlareButton variant="secondary" :label="t('common.cancel')" @click="confirming = false" />
      <FlareButton :label="t('common.confirm')" :disabled="busy || action !== 'callBack'" @click="confirmCallBack" />
    </template>
  </FlareModal>
</template>

<style scoped>
/* The kit card shell (spec/message-surface-vectors.json rules.cardShell): content-sized within richCardWidth, the primary
   ground, a hairline and radius lg. Outgoing and incoming records differ by alignment only. */
.flare-call-record {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  width: fit-content;
  max-width: min(100%, var(--flare-size-component-rich-card-width));
  min-width: 0;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
}
.flare-call-record.has-action { cursor: pointer; min-height: var(--flare-size-layout-touch-target-min); }
.flare-call-record:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-call-record.has-action-control { grid-template-columns: auto minmax(0, 1fr) auto; }
.flare-call-record.has-action-control[role="button"] { column-gap: var(--flare-size-spacing-xs); }
@container flare-timeline (max-width: 240px) {
  .flare-call-record.has-action-control[role="button"] {
    padding-inline: var(--flare-size-spacing-xs);
  }
}
/* The media icon on the voice player's disc: a weak tint of the accent, the accent's text colour. */
.flare-call-record__icon {
  display: grid;
  place-items: center;
  width: var(--flare-size-layout-control-height-sm);
  height: var(--flare-size-layout-control-height-sm);
  border-radius: var(--flare-size-radius-full);
  color: var(--flare-color-primary-text);
  background: color-mix(in srgb, var(--flare-color-primary) calc(var(--flare-opacity-tint-weak) * 100%), transparent);
}
.flare-call-record.is-live-group .flare-call-record__icon {
  color: var(--flare-color-success-text);
  background: color-mix(in srgb, var(--flare-color-success) calc(var(--flare-opacity-tint-weak) * 100%), transparent);
}
.flare-call-record.is-danger .flare-call-record__icon {
  color: var(--flare-color-error-text);
  background: color-mix(in srgb, var(--flare-color-error) calc(var(--flare-opacity-tint-weak) * 100%), transparent);
}
.flare-call-record__body {
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-3xs);
  min-width: 0;
}
.flare-call-record__status {
  font-size: var(--flare-size-font-size-xl);
  font-weight: 600;
  line-height: var(--flare-size-line-height-snug);
  overflow-wrap: anywhere;
}
.flare-call-record.is-danger .flare-call-record__status { color: var(--flare-color-error-text); }
.flare-call-record__media {
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-size-line-height-snug);
  color: var(--flare-color-text-tertiary);
}
.flare-call-record__action { flex: none; }
</style>
