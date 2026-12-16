<script setup lang="ts">
// The connection label (L1) for a title slot: the conversation list header beside its title, the chat header in
// place of its second line. The core SDK's connection status in; once an outage or a catch-up has lasted 2 s it
// says 连接中… / 等待网络… / 收取中… with a 14px turning ring, and keeps it at least 1 s (the tracker's call:
// utils/connectionNotice.ts, spec/connection-notice-vectors.json). While quiet it draws the default slot, the
// slot's own content (presence, typing, a member count), so swapping the two never changes the slot's height.
import { computed } from "vue";
import { useConnectionNotice } from "../../composables/useConnectionNotice";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import type { FlareConnectionLabelText, FlareConnectionStatus } from "../../utils/connectionNotice";

const props = withDefaults(
  defineProps<{
    /** The latest `connection://status`; null before the SDK has reported one. */
    status?: FlareConnectionStatus | null;
  }>(),
  { status: null },
);
const { t } = useFlareI18nOptional();
const model = useConnectionNotice(() => props.status);
const KEYS: Record<FlareConnectionLabelText, string> = {
  connecting: "connection.connecting",
  waitingForNetwork: "connection.waiting",
  syncing: "connection.syncing",
};
const words = computed(() => (model.value.label ? t(KEYS[model.value.label]) : ""));
</script>

<template>
  <span class="flare-connection-label" :data-flare-connection-label="model.label ?? undefined">
    <span class="flare-connection-label__spoken" role="status">{{ words }}</span>
    <span v-if="model.label" class="flare-connection-label__shown" aria-hidden="true">
      <i class="flare-connection-label__ring" />{{ words }}
    </span>
    <slot v-else />
  </span>
</template>

<style scoped>
.flare-connection-label {
  display: inline-flex;
  min-width: 0;
  align-items: center;
}
.flare-connection-label__shown {
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-md);
  line-height: 20px;
  white-space: nowrap;
}
.flare-connection-label__ring {
  flex: none;
  width: 14px;
  height: 14px;
  box-sizing: border-box;
  border: 2px solid var(--flare-color-bg-selected);
  border-top-color: var(--flare-color-primary);
  border-radius: 50%;
  animation: flare-connection-label-turn var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-connection-label-turn { to { transform: rotate(1turn); } }
@media (prefers-reduced-motion: reduce) {
  .flare-connection-label__ring { animation: none; border-color: var(--flare-color-primary); background: var(--flare-color-bg-selected); }
}
.flare-connection-label__spoken {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
  white-space: nowrap;
}
</style>
