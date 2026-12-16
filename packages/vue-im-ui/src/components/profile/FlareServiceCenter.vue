<script setup lang="ts">
/** The host owns navigation. Search spans the current directory and leaves the selected category intact. */
import { computed, getCurrentInstance, ref, watch } from "vue";
import { vFlareMotion } from "../../composables/motion";
import type { FlareSettingsItem, FlareSettingsSection } from "../../shared/contracts";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { flareMeAppCopy, flareServiceGroupLabel, type FlareMeServices, type FlareServiceGroup } from "../../utils/meMenu";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareFilterTabs from "../general/FlareFilterTabs.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";
import FlareSectionTitle from "../layout/FlareSectionTitle.vue";
import FlareQuickTiles from "./FlareQuickTiles.vue";
import FlareSettingsList from "./FlareSettingsList.vue";
import FlareSettingsRow from "./FlareSettingsRow.vue";

const props = defineProps<{
  services: FlareMeServices | null;
  /** Resolve the host's ordered history against the current visible directory. */
  recentIds?: readonly string[];
  clearingRecent?: boolean;
  recentError?: string;
}>();
const emit = defineEmits<{ open: [item: FlareSettingsItem]; permissions: []; clearRecent: []; retryRecent: [] }>();
const instance = getCurrentInstance();
const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();
const copy = (key: string) => flareMeAppCopy(locale.value, key);
const search = ref("");
const query = computed(() => search.value.trim().toLowerCase());
const category = ref("");
const sheet = ref(false);
const directory = computed(() => props.services?.catalog.map(item => ({ ...item, tile: true })) ?? []);
const recent = computed(() => (props.recentIds ?? []).flatMap(id =>
  directory.value.find(item => item.key === id) ?? []));
const groups = computed(() => {
  const result = new Map<FlareServiceGroup, FlareSettingsItem[]>();
  for (const item of directory.value) {
    const group = props.services?.groups.get(item.key) ?? "other";
    if (!result.has(group)) result.set(group, []);
    result.get(group)!.push(item);
  }
  return result;
});
const tabs = computed(() => [
  { value: "", label: copy("me.serviceAll") },
  ...Array.from(groups.value.keys(), value => ({ value, label: flareServiceGroupLabel(locale.value, value) })),
]);
const selected = computed(() => groups.value.size > 1 && tabs.value.some(tab => tab.value === category.value) ? category.value : "");
const shown = 4;
const overflow = computed(() => tabs.value.slice(shown).find(tab => tab.value === selected.value));
const choices = computed<FlareSettingsSection[]>(() => [{
  items: tabs.value.map(tab => ({ key: tab.value, label: tab.label, kind: "select", value: tab.value === selected.value, current: tab.value === selected.value })),
}]);
const matches = computed<FlareSettingsSection[]>(() => {
  if (query.value) {
    const items = directory.value.filter(item => item.label.toLowerCase().includes(query.value));
    return items.length ? [{ items }] : [];
  }
  const result: FlareSettingsSection[] = [];
  for (const [group, items] of groups.value) {
    if (selected.value && selected.value !== group) continue;
    result.push({ title: flareServiceGroupLabel(locale.value, group), items, separated: false });
  }
  return result;
});
const batch = 20;
const limit = ref(batch);
watch([query, selected], () => { limit.value = batch; });
const page = computed(() => {
  let remaining = limit.value;
  const sections: FlareSettingsSection[] = [];
  for (const section of matches.value) {
    if (remaining > 0) sections.push({ ...section, items: section.items.slice(0, remaining) });
    remaining -= section.items.length;
  }
  return { sections, more: remaining < 0 };
});
const details = ref(new Map<string, string>());
watch(() => props.services?.summaries, () => { details.value = new Map(); }, { flush: "sync" });
watch([page, () => props.services?.summaries], ([current, loaders]) => {
  const cache = details.value;
  for (const { items } of current.sections) for (const { key } of items) {
    const load = loaders?.get(key);
    if (!load || cache.has(key)) continue;
    cache.set(key, "");
    void load().then(text => { if (text?.trim()) cache.set(key, text); }).catch(() => { /* Keep the title. */ });
  }
}, { immediate: true });
const sections = computed(() => page.value.sections.map(section => ({
  ...section, items: section.items.map(item => details.value.get(item.key)
    ? { ...item, detail: details.value.get(item.key), detailBelow: true } : item),
})));
function selectCategory(item: FlareSettingsItem) {
  category.value = item.key;
  sheet.value = false;
}
</script>

<template>
  <div class="flare-service-center">
    <div class="flare-service-center__search">
      <FlareSearchBar v-model="search" :placeholder="copy('me.searchServices')" :debounce="0" />
    </div>
    <template v-if="!query">
      <template v-if="!selected && services?.items.length">
        <FlareSectionTitle :title="copy('me.frequentServices')" />
        <FlareQuickTiles :items="services.items" @select="emit('open', $event)" />
      </template>
      <template v-if="!selected && recent.length">
        <FlareSectionTitle :title="copy('me.recentServices')">
          <FlareButton variant="text" :label="t('common.clear')" :disabled="clearingRecent" @click="emit('clearRecent')" />
        </FlareSectionTitle>
        <FlareSettingsList :sections="[{ items: recent, separated: false }]" @select="emit('open', $event)" />
      </template>
      <FlareSectionTitle v-if="!selected && recentError" :title="recentError">
        <FlareButton variant="text" :label="t('common.retry')" @click="emit('retryRecent')" />
      </FlareSectionTitle>
      <FlareFilterTabs
        v-if="groups.size > 1" class="flare-service-center__tabs"
        :ariaLabel="copy('me.serviceCategories')" :options="tabs.slice(0, shown)"
        :model-value="selected" @change="category = $event"
      >
        <template v-if="tabs.length > shown" #trailing>
          <FlareButton
            variant="text" appearance="text" :aria-label="copy('me.serviceAllCategories')"
            aria-haspopup="dialog" :aria-expanded="sheet" @click="sheet = true"
          >
            {{ overflow?.label ?? t("common.more") }} <FlareIcon name="chevron-down" size="sm" />
          </FlareButton>
        </template>
      </FlareFilterTabs>
    </template>
    <FlareSettingsList v-if="sections.length" v-flare-motion="{ key: category, kind: 'peer' }" :sections="sections" @select="emit('open', $event)" />
    <FlareEmptyState
      v-else icon="search" :title="copy(query ? 'me.servicesNoMatch' : 'me.servicesEmpty')"
      :description="copy('me.servicesNoMatchHint')"
    />
    <FlareButton v-if="page.more" variant="text" :label="t('common.loadMore')" @click="limit += batch" />
    <div v-if="instance?.vnode.props?.onPermissions" class="flare-service-center__permissions">
      <FlareSettingsRow
        :item="{ key: 'pluginConsents', icon: 'key', tile: true, label: copy('settings.servicePermissions'), detail: copy('settings.servicePermissionsScope') }"
        @select="emit('permissions')"
      />
    </div>
    <FlareBottomSheet :open="sheet" :title="copy('me.serviceCategories')" @close="sheet = false">
      <FlareSettingsList :sections="choices" @select="selectCategory" />
    </FlareBottomSheet>
  </div>
</template>

<style scoped>
.flare-service-center__search { padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) var(--flare-size-spacing-sm); }
.flare-service-center__tabs { padding-inline: var(--flare-size-spacing-lg); }
.flare-service-center__tabs :deep(.flare-filter-tab) {
  min-width: var(--flare-size-layout-touch-target-min);
  min-height: var(--flare-size-layout-touch-target-min);
}
.flare-service-center__tabs :deep(.flare-filter-tabs__trailing) { max-width: 33%; }
.flare-service-center__tabs :deep(.flare-button) { max-width: 100%; min-height: var(--flare-size-layout-touch-target-min); }
.flare-service-center__tabs :deep(.flare-button__label) { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-service-center__permissions { border-top: var(--flare-size-spacing-sm) solid var(--flare-color-bg-secondary); }
</style>
