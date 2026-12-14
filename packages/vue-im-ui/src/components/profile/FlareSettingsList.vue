<script setup lang="ts">
import { computed, useId } from "vue";
import { useScreenLayout } from "../../shared/screenLayout";
import FlareSettingsRow from "./FlareSettingsRow.vue";
import FlareSectionTitle from "../layout/FlareSectionTitle.vue";
import type { FlareSettingsSection, FlareSettingsItem } from "../../shared/contracts";

/**
 * A flat list of settings rows: full-bleed rows on `bg.primary`, no divider inside a group, an 8 high `bg.secondary`
 * band before each later group (`separated`, default true) and its title above its rows.
 */
const props = defineProps<{ sections: FlareSettingsSection[] }>();
const id = useId();
const { title: screenTitle } = useScreenLayout();
const repeatedTitle = (section: FlareSettingsSection) => Boolean(screenTitle.value && section.title === screenTitle.value);
const visibleSections = computed(() => props.sections.filter(section => section.items.length > 0 || section.footer?.trim()));
const emit = defineEmits<{
  (e: "toggle", item: FlareSettingsItem, value: boolean): void;
  (e: "select", item: FlareSettingsItem): void;
}>();
</script>

<template>
  <div class="flare-settings">
    <div v-for="(section, si) in visibleSections" :key="si" class="flare-settings__section" :class="{ 'is-separated': si > 0 && section.separated !== false }">
      <FlareSectionTitle v-if="section.title && !repeatedTitle(section)" :id="`${id}-section-${si}`" :title="section.title" />
      <div v-if="section.items.length" class="flare-settings__group" :role="section.title ? 'group' : undefined" :aria-labelledby="section.title && !repeatedTitle(section) ? `${id}-section-${si}` : undefined" :aria-label="repeatedTitle(section) ? section.title : undefined">
        <FlareSettingsRow
          v-for="item in section.items"
          :key="item.key"
          :item="item"
          @toggle="(i: FlareSettingsItem, v: boolean) => emit('toggle', i, v)"
          @select="(i: FlareSettingsItem) => emit('select', i)"
        />
      </div>
      <p v-if="section.footer" class="flare-settings__footer">{{ section.footer }}</p>
    </div>
  </div>
</template>

<style scoped>
.flare-settings { min-width: 0; background: var(--flare-color-bg-primary); }
/* The prototype's `.cut`: a band across the full width, then the group 4 below it. */
.flare-settings__section.is-separated {
  border-top: var(--flare-size-spacing-sm) solid var(--flare-color-bg-secondary);
  padding-block: var(--flare-size-spacing-xs);
}
.flare-settings__footer {
  margin: 0;
  padding: var(--flare-size-spacing-xs) var(--flare-size-layout-control-pad-xmd) var(--flare-size-spacing-md);
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-secondary);
  overflow-wrap: anywhere;
}
</style>
