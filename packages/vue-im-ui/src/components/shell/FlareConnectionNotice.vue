<script setup lang="ts">
// The connection strip (L2, L3) an app places once, at the top of the conversation list: the core SDK's
// connection status in (the `connection://status` event, as it arrives), the kit's words, tone and way back out.
// What shows when is the tracker's call (utils/connectionNotice.ts, spec/connection-notice-vectors.json); the
// title slot's label (L1) is FlareConnectionLabel. An action is drawn only while the host listens for it.
//
// The strip is one line of fixed height whatever its words and action, and it opens and closes with a height
// transition (no motion under reduced motion), so it moves the list once per outage and never jumps.
import { computed, getCurrentInstance } from "vue";
import { vFlareMotion } from "../../composables/motion";
import { useStripMotion } from "../../composables/strip-motion";
import { useConnectionNotice } from "../../composables/useConnectionNotice";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import type { FlareConnectionNoticeAction, FlareConnectionStatus } from "../../utils/connectionNotice";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareTag from "../general/FlareTag.vue";

const props = withDefaults(
  defineProps<{
    /** The latest `connection://status`; null before the SDK has reported one. */
    status?: FlareConnectionStatus | null;
    /** Hang the strip over the content (FlareStatusBanner `floating`). */
    floating?: boolean;
  }>(),
  { status: null, floating: false },
);
const emit = defineEmits<{
  (e: "retry"): void;
  (e: "signIn"): void;
  (e: "update"): void;
  (e: "diagnose"): void;
}>();
const instance = getCurrentInstance();
const { t } = useFlareI18nOptional();
const model = useConnectionNotice(() => props.status);
const slot = useStripMotion(computed(() => (model.value.visible ? "open" : "")), () => undefined);

const ACTIONS: Record<FlareConnectionNoticeAction, { key: string; listener: string }> = {
  retry: { key: "connection.retry", listener: "onRetry" },
  signIn: { key: "connection.signIn", listener: "onSignIn" },
  update: { key: "connection.update", listener: "onUpdate" },
  diagnose: { key: "connection.diagnose", listener: "onDiagnose" },
};

const message = computed(() => (model.value.text ? t(`connection.${model.value.text}`) : ""));
const action = computed(() => {
  const offered = model.value.action;
  return offered && instance?.vnode.props?.[ACTIONS[offered].listener] ? offered : null;
});
const actionText = computed(() => (action.value ? t(ACTIONS[action.value].key) : undefined));

function perform() {
  switch (action.value) {
    case "retry": emit("retry"); break;
    case "signIn": emit("signIn"); break;
    case "update": emit("update"); break;
    case "diagnose": emit("diagnose"); break;
  }
}
</script>

<template>
  <div class="flare-connection-notice" :data-flare-connection-phase="status?.phase ?? 'idle'">
    <span class="flare-connection-notice__spoken" role="status">{{ model.visible ? message : "" }}</span>
    <FlareTag
      v-if="model.badge"
      class="flare-connection-notice__badge"
      :label="t('connection.developmentMode')"
      tone="warning"
    />
    <div ref="slot" class="flare-connection-notice__slot">
      <FlareStatusBanner
        v-if="model.visible"
        v-flare-motion="{ key: model.text ?? '', kind: 'peer' }"
        :text="message"
        :tone="model.tone ?? 'neutral'"
        :pulse="model.tone === 'neutral'"
        :action-text="actionText"
        :floating="floating"
        :strip="!floating"
        :announce="false"
        @action="perform"
      />
    </div>
  </div>
</template>

<style scoped>
.flare-connection-notice {
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-xs);
}
.flare-connection-notice__badge {
  align-self: flex-end;
}
.flare-connection-notice__slot {
  overflow: hidden;
}
/* One line whatever the words and action: the height of the strip's action key, the words cut short. */
.flare-connection-notice__slot :deep(.flare-status-banner.is-strip) {
  box-sizing: border-box;
  min-height: calc(var(--flare-size-layout-control-height-md) + 2 * var(--flare-size-spacing-sm));
  padding-block: 0;
}
.flare-connection-notice__slot :deep(.flare-status-banner.is-strip.is-phone) {
  min-height: calc(var(--flare-size-layout-touch-target-min) + 2 * var(--flare-size-spacing-sm));
}
.flare-connection-notice__slot :deep(.is-strip .flare-status-banner__text) {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-connection-notice__spoken {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
  white-space: nowrap;
}
</style>
