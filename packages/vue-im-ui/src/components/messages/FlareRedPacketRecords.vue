<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, shallowRef, watch } from "vue";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import type { FlarePluginResolveUser, FlarePluginUser } from "../../shared/contracts/plugin-ui";
import { flarePluginMoneyFormatted, flarePluginMoneyText } from "../../shared/contracts/plugin-ui-format";
import type { FlareRedPacketRecordsModel } from "../../shared/contracts/red-packet-records";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareAmount from "../data/FlareAmount.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareSettingsRow from "../profile/FlareSettingsRow.vue";

const props = defineProps<{
  records: FlareRedPacketRecordsModel;
  visible: boolean;
  busy: boolean;
  resolveUser?: FlarePluginResolveUser;
}>();
const emit = defineEmits<{ open: [id: string, row: { key: string; input: unknown }] }>();
const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();
const revealed = ref(false);
function mask() { revealed.value = false; }
watch(() => props.visible, mask);
onMounted(() => {
  window.addEventListener("blur", mask);
  window.addEventListener("pagehide", mask);
});
onUnmounted(() => {
  window.removeEventListener("blur", mask);
  window.removeEventListener("pagehide", mask);
});
const people = shallowRef(new Map<string, FlarePluginUser>());
watch([() => props.records.rows, () => props.resolveUser], async ([rows, resolve], _, onCleanup) => {
  let current = true;
  onCleanup(() => { current = false; });
  const ids = new Set(rows.map(row => row.sender).filter((id): id is string => !!id));
  const found = new Map<string, FlarePluginUser>();
  if (resolve) await Promise.allSettled([...ids].map(async id => {
    const user = await resolve(id);
    if (user) found.set(id, user);
  }));
  if (current) people.value = found;
}, { immediate: true });
const clock = computed(() => new Intl.DateTimeFormat(locale.value, {
  month: "numeric", day: "numeric", hour: "2-digit", minute: "2-digit", hourCycle: "h23",
}));
function amount(value: FlareRedPacketRecordsModel["total"]) {
  if (!revealed.value) return "••••";
  return value ? flarePluginMoneyFormatted(flarePluginMoneyText(value.minor, value.scale ?? 0), value) : "—";
}
function open(row: FlareRedPacketRecordsModel["rows"][number]) {
  if (props.busy || !row.open) return;
  mask();
  emit("open", row.open.id, { key: row.key, input: row.open.input });
}
</script>

<template>
  <section class="packet-records">
    <header>
      <div class="heading">
        <span>{{ records.label }}<template v-if="records.count !== undefined"> · {{ t("redPacket.recordsCount", { count: records.count }) }}</template></span>
        <FlareButton appearance="text" data-packet-reveal :aria-pressed="revealed" @click="revealed = !revealed">
          <FlareIcon :name="revealed ? 'eye' : 'eye-off'" size="sm" />
          {{ t(revealed ? "redPacket.recordsHide" : "redPacket.recordsShow") }}
        </FlareButton>
      </div>
      <FlareAmount size="hero" :value="amount(records.total)" />
      <p v-if="records.sent">{{ t("redPacket.recordsOriginal") }}</p>
    </header>
    <h2>{{ t("redPacket.recordsRecent") }}</h2>
    <div v-if="records.rows.length" class="list">
      <div v-for="row in records.rows" :key="row.key" data-packet-record>
        <FlareSettingsRow :item="{
          key: row.key, label: (row.sender && people.get(row.sender)?.name) || row.title || t('displayName.unknownUser'),
          sub: [row.time == null ? '' : clock.format(row.time), row.status].filter(Boolean).join(' · '),
          kind: row.open ? 'navigation' : 'value', disabled: busy, detail: amount(row.amount),
        }" @select="open(row)">
          <template #icon>
            <FlareAvatar v-if="row.sender" :id="row.sender" :name="people.get(row.sender)?.name || row.title || t('displayName.unknownUser')"
              :avatar-url="people.get(row.sender)?.avatarUrl" :size="35" />
            <FlareIcon v-else class="envelope" name="red-packet" size="lg" />
          </template>
        </FlareSettingsRow>
      </div>
    </div>
    <FlareEmptyState v-else :title="records.emptyText || t('pluginView.empty')" />
  </section>
</template>

<style scoped>
.packet-records { color: var(--flare-color-text-secondary); font-size: var(--flare-text-caption-font-size); }
.packet-records :deep(.flare-amount), .list :deep(.flare-settings__detail) { color: var(--flare-color-text-primary); }
.list :deep(.flare-settings__label), .list :deep(.flare-settings__detail) { font-weight: var(--flare-size-font-weight-semibold); }
.list :deep(.flare-settings__detail) { font-size: var(--flare-size-font-size-lg); font-variant-numeric: tabular-nums; }
.list :deep(.flare-settings__sub) { font-size: var(--flare-text-caption-font-size); }
header, .list { background: var(--flare-color-bg-primary); border-radius: var(--flare-size-radius-xl); overflow: hidden; }
header { padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-lg) var(--flare-size-spacing-lg); }
.heading { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; }
p { margin: var(--flare-size-spacing-xs) 0 0; }
h2 { margin: var(--flare-size-spacing-xl) var(--flare-size-spacing-sm) var(--flare-size-spacing-sm); font: inherit; }
[data-packet-record] + [data-packet-record] { border-top: 1px solid var(--flare-color-border-secondary); }
.envelope { color: var(--flare-color-error-text); }
</style>
