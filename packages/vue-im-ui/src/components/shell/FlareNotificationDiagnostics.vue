<script setup lang="ts">
// The notification check page's body: what the engine's `diagnostics.reach` found in, the kit's words, tones and
// buttons out (utils/notificationDiagnostics.ts, spec/notification-diagnostics-vectors.json), every action back to the
// host. Which checks show, their order and their actions are the engine's. A row offers its action only when the host
// names it in `actions`; copy is drawn only while the host listens for `export`. The component holds no SDK and never
// touches the clipboard: the host writes the result's `report` and feeds back `exportOutcome`.
import { computed, getCurrentInstance } from "vue";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import type { FlareSettingsItem, FlareSettingsSection } from "../../shared/contracts";
import { formatConversationTime } from "../../shared/timeline-label";
import { flareAccessExportFeedback } from "../../utils/accessDiagnostics";
import {
  flareNotificationDiagnostics,
  flareNotificationDiagnosticsTextKey,
  flareReachStatusIcon,
  type FlareReachDiagnosis,
} from "../../utils/notificationDiagnostics";
import FlareSettingsList from "../profile/FlareSettingsList.vue";
import FlareSkeleton from "../general/FlareSkeleton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";

const props = withDefaults(
  defineProps<{
    /** What `diagnostics.reach` returned; null while it is read (a skeleton). */
    diagnosis?: FlareReachDiagnosis | null;
    /** The read failed: a notice with retry instead of the page. */
    failed?: boolean;
    /** The action ids the host handles. */
    actions?: readonly string[];
    /** The host is copying the report. */
    exporting?: boolean;
    /** The host's word on the clipboard: `copied` or `failed`. */
    exportOutcome?: string | null;
  }>(),
  { diagnosis: null, failed: false, actions: () => [], exporting: false, exportOutcome: null },
);
const emit = defineEmits<{
  (e: "action", id: string): void;
  (e: "export"): void;
  (e: "retry"): void;
}>();
const instance = getCurrentInstance();
const listens = (listener: string) => Boolean(instance?.vnode.props?.[listener]);
const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();

const EXPORT_ROW = "export";
const LEVEL_KEYS = {
  push: "notificationDiagnostics.levelPush",
  link: "notificationDiagnostics.levelLink",
  periodic: "notificationDiagnostics.levelPeriodic",
  foreground: "notificationDiagnostics.levelForeground",
} as const;

const model = computed(() => (props.diagnosis ? flareNotificationDiagnostics(props.diagnosis, props.actions) : null));
const exportFeedback = computed(() => {
  const feedback = flareAccessExportFeedback(props.exportOutcome);
  if (!feedback) return null;
  return { text: t(feedback.text === "copied" ? "accessDiagnostics.exportCopied" : "accessDiagnostics.exportFailed"), tone: feedback.tone };
});

const sections = computed<FlareSettingsSection[]>(() => {
  const current = model.value;
  const diagnosis = props.diagnosis;
  if (!current || !diagnosis) return [];
  const lastAlert = diagnosis.lastAlertAtMs;
  const stats: FlareSettingsItem[] = [
    {
      key: "lastAlert",
      label: t("notificationDiagnostics.lastAlert"),
      kind: "value",
      detail: lastAlert ? formatConversationTime(lastAlert, locale.value, t("common.yesterday")) : t("notificationDiagnostics.lastAlertNone"),
    },
    { key: "catchUpAlerts", label: t("notificationDiagnostics.catchUpAlerts"), kind: "value", detail: String(diagnosis.catchUpAlerts ?? 0) },
  ];
  if (listens("onExport")) {
    stats.push({ key: EXPORT_ROW, label: t("notificationDiagnostics.export"), kind: "action", disabled: props.exporting });
  }
  const checks: FlareSettingsItem[] = current.rows.map((row) => ({
    key: row.id,
    label: t(`notificationDiagnostics.${row.id}`),
    icon: flareReachStatusIcon(row.status),
    sub: t(flareNotificationDiagnosticsTextKey(row.text)),
    kind: row.action ? "navigation" : "value",
    detail: row.action ? t(`notificationDiagnostics.${row.action}`) : undefined,
  }));
  return [{ items: checks }, { items: stats }];
});

function select(item: FlareSettingsItem) {
  if (item.key === EXPORT_ROW) {
    emit("export");
    return;
  }
  const action = model.value?.rows.find((row) => row.id === item.key)?.action;
  if (action) emit("action", action);
}
</script>

<template>
  <section class="flare-notification-diagnostics" :aria-label="t('notificationDiagnostics.entry')" :aria-busy="!failed && !model ? 'true' : undefined">
    <div v-if="failed" class="flare-notification-diagnostics__notice">
      <FlareStatusBanner
        :text="t('notificationDiagnostics.readFailed')"
        tone="danger"
        :action-text="listens('onRetry') ? t('common.retry') : undefined"
        @action="emit('retry')"
      />
    </div>
    <FlareSkeleton v-else-if="!model" variant="list" />
    <template v-else>
      <div class="flare-notification-diagnostics__notice">
        <FlareStatusBanner :text="t(LEVEL_KEYS[model.level])" :tone="model.tone" />
      </div>
      <FlareSettingsList :sections="sections" @select="select" />
      <div v-if="exportFeedback" class="flare-notification-diagnostics__notice">
        <FlareStatusBanner :text="exportFeedback.text" :tone="exportFeedback.tone" :dot="false" />
      </div>
    </template>
  </section>
</template>

<style scoped>
.flare-notification-diagnostics { min-width: 0; }
.flare-notification-diagnostics__notice { padding: var(--flare-size-spacing-sm) var(--flare-size-layout-control-pad-xmd); }
</style>
