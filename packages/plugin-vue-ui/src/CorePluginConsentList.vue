<script setup lang="ts">
/**
 * The plugin capabilities the viewer allowed "always" on this device (`capability.plugin_capability_consents`), under
 * the page's standing note and an 已允许 heading, as kit settings rows: the capability's tile, the plugin, what it may
 * use under it and 收回 at the end. Selecting a row asks to take it back (the kit's confirm); once confirmed the consent
 * is revoked (`capability.plugin_capability_consent_revoke`) and the plugin asks again next time.
 */
import { formatRecordTime } from "@flareim/design-vue/utils";
import { computed, onBeforeUnmount, ref, shallowRef, watch } from "vue";
import {
  FlareEmptyState,
  FlareSettingsList,
  FlareSettingsNotice,
  FlareStatusBanner,
  flareCapabilityIcon,
  flareCapabilityLabelKey,
  useFlareConfirm,
  useFlareI18n,
  type FlareSettingsItem,
  type FlareSettingsSection,
} from "@flareim/design-vue";

/** The consent calls of the IM SDK's `plugins`. */
export interface CorePluginConsentPort {
  capabilityConsents(request?: { pluginId?: string }): Promise<Record<string, unknown>>;
  revokeCapabilityConsent(request: { pluginId: string; capability?: string }): Promise<Record<string, unknown>>;
}
interface Consent { pluginId: string; capability: string; level?: number; grantedAtMs?: number }

const props = defineProps<{
  port: CorePluginConsentPort | null;
  /** The plugin's name as the host knows it; the plugin id otherwise. */
  pluginName?: (pluginId: string) => string | undefined;
  /**
   * The host's copy: `notice` heads the page, `allowed` the rows, `empty` / `emptyHint` say there are none.
   * `revokeShort` is a row's trailing word (撤销); `revoke` confirms it.
   */
  texts: {
    grantedAt: (time: string) => string;
    locationCoarse: string; locationFine: string; locationUnknown: string;
    callAudio: string; callScreen: string; callUnknown: string;
    notice: string; allowed: string; empty: string; emptyHint: string;
    revokeTitle: string; revokeDescription: string; revoke: string; revokeShort: string; failed: string; revokeFailed?: string;
  };
}>();

const { t, locale } = useFlareI18n();
const confirm = useFlareConfirm();
const consents = shallowRef<Consent[]>([]);
const loaded = ref(false);
const error = ref("");
const loading = ref(true);
let generation = 0;
let disposed = false;
onBeforeUnmount(() => { disposed = true; generation += 1; });

function read(value: unknown): Consent[] {
  const list = (value as { consents?: unknown } | null)?.consents;
  return Array.isArray(list) ? list.flatMap((entry) => {
    const c = entry as { pluginId?: unknown; capability?: unknown; level?: unknown; grantedAtMs?: unknown } | null;
    return typeof c?.pluginId === "string" && c.pluginId && typeof c.capability === "string" && c.capability
      ? [{ pluginId: c.pluginId, capability: c.capability, level: typeof c.level === "number" ? c.level : undefined,
        grantedAtMs: typeof c.grantedAtMs === "number" ? c.grantedAtMs : undefined }] : [];
  }) : [];
}
async function load(): Promise<void> {
  const mine = ++generation;
  const port = props.port;
  error.value = "";
  loading.value = true;
  if (!port) return;
  try {
    const result = await port.capabilityConsents({});
    if (!disposed && mine === generation) consents.value = read(result);
  } catch {
    if (!disposed && mine === generation) error.value = props.texts.failed;
  } finally {
    if (!disposed && mine === generation) { loaded.value = true; loading.value = false; }
  }
}
watch(() => props.port, () => { consents.value = []; loaded.value = false; void load(); }, { immediate: true });

const key = (c: Consent) => `${c.pluginId}\u0000${c.capability}`;
/** What it may use: the kit's capability key (a level-1 location is the fine one). */
function labelKey(c: Consent) {
  return flareCapabilityLabelKey(c.capability, c.capability === "locationOnce" ? { precision: c.level === 1 ? "fine" : "coarse" } : null);
}
function capabilityText(c: Consent) {
  const labels = props.texts;
  if (c.capability === "locationOnce") return c.level === 0 ? labels.locationCoarse : c.level === 1 ? labels.locationFine : labels.locationUnknown;
  if (c.capability === "rtcSession" && c.level !== 1)
    return c.level === 0 ? labels.callAudio : c.level === 2 ? labels.callScreen : labels.callUnknown;
  return t(`capability.label.${labelKey(c)}`);
}
const sections = computed<FlareSettingsSection[]>(() => consents.value.map((c, i) => {
  const time = formatRecordTime(c.grantedAtMs, locale.value);
  return {
    title: i === 0 ? props.texts.allowed : undefined, separated: false,
    items: [{
      key: key(c), label: props.pluginName?.(c.pluginId) ?? c.pluginId, sub: capabilityText(c), icon: flareCapabilityIcon(labelKey(c)), tile: true,
      detail: props.texts.revokeShort, kind: "navigation", disabled: loading.value,
    }],
    footer: time ? props.texts.grantedAt(time) : undefined,
  };
}));
async function select(item: FlareSettingsItem): Promise<void> {
  const consent = consents.value.find((c) => key(c) === item.key);
  const port = props.port;
  if (!consent || !port || loading.value) return;
  await confirm({
    title: props.texts.revokeTitle,
    description: props.texts.revokeDescription,
    target: `${props.pluginName?.(consent.pluginId) ?? consent.pluginId} · ${capabilityText(consent)}`,
    confirmText: props.texts.revoke,
    action: async () => {
      if (disposed || port !== props.port) throw new Error(props.texts.revokeFailed ?? props.texts.failed);
      try {
        await port.revokeCapabilityConsent({ pluginId: consent.pluginId, capability: consent.capability });
      } catch {
        // The shared confirmation keeps a rejected action open, with retry/cancel.
        // Do not refresh away the error or disclose the transport diagnostic.
        throw new Error(props.texts.revokeFailed ?? props.texts.failed);
      }
      if (disposed || port !== props.port) return;
      consents.value = consents.value.filter(entry => key(entry) !== key(consent));
      await load();
    },
  });
}
</script>

<template>
  <div class="core-plugin-consents" :aria-busy="loading">
    <FlareStatusBanner v-if="error" :text="error" tone="danger" :action-text="t('common.retry')" @action="load" />
    <FlareSettingsNotice v-if="consents.length || (loaded && !error)" :text="texts.notice" />
    <FlareEmptyState v-if="loading && !consents.length" loading :title="t('common.loading')" />
    <FlareEmptyState v-else-if="loaded && !consents.length && !error" class="core-plugin-consents__empty" icon="admin" :title="texts.empty" :description="texts.emptyHint" />
    <FlareSettingsList v-else-if="consents.length" :sections="sections" @select="select" />
  </div>
</template>

<style scoped>
.core-plugin-consents { display: flex; flex-direction: column; min-height: 100%; }
.core-plugin-consents__empty { flex: 1; }
</style>
