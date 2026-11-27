<script setup lang="ts">
/** FlareDataTable's column chooser: a popover of checkboxes on pointer devices, a sheet on phones. */
import { computed, nextTick, ref, useId } from "vue";
import { NPopover } from "naive-ui";
import FlareCheckbox from "../../form/FlareCheckbox.vue";
import FlareBottomSheet from "../../general/FlareBottomSheet.vue";
import FlareIconButton from "../../general/FlareIconButton.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { flareIcons } from "../../../shared/icons";
import { useFlarePlatformSafe } from "../../../shared/platform/useFlarePlatform";
import { dataTableToggleColumn, dataTableVisibleColumns, type FlareDataTableColumn } from "../data-table";

const props = defineProps<{ columns: readonly FlareDataTableColumn[] }>();
/** Keys of the columns shown; `null` shows every column. */
const visibleColumns = defineModel<string[] | null>("visibleColumns", { default: null });

const { t } = useFlareI18nOptional();
const platform = useFlarePlatformSafe();
const uid = useId();
const shownColumns = computed(() => dataTableVisibleColumns(props.columns, visibleColumns.value));
const chooserOpen = ref(false);
const chooserId = `flare-data-table-columns-${uid}`;
const chooserTrigger = ref<HTMLElement | null>(null);
const chooserPanel = ref<HTMLElement | null>(null);
const chooserAsSheet = computed(() => platform.capabilities.value.bottomSheet);
function openChooser(): void {
  chooserOpen.value = true;
  void nextTick(() => chooserPanel.value?.querySelector<HTMLElement>('[role="checkbox"]:not(:disabled)')?.focus());
}
function closeChooser(restoreFocus: boolean): void {
  if (!chooserOpen.value) return;
  chooserOpen.value = false;
  if (restoreFocus) chooserTrigger.value?.querySelector<HTMLElement>("button")?.focus({ preventScroll: true });
}
function toggleChooser(): void {
  if (chooserOpen.value) closeChooser(true);
  else openChooser();
}
function onChooserClickOutside(event: MouseEvent): void {
  const target = event.target;
  if (target instanceof Node && chooserTrigger.value?.contains(target)) return;
  closeChooser(false);
}
function onChooserKeydown(event: KeyboardEvent): void {
  if (event.key !== "Escape") return;
  event.preventDefault();
  closeChooser(true);
}
function columnShown(key: string): boolean {
  return shownColumns.value.some((column) => column.key === key);
}
function chooserLocked(column: FlareDataTableColumn): boolean {
  return column.hideable === false || (columnShown(column.key) && shownColumns.value.length === 1);
}
function setColumn(key: string, on: boolean): void {
  visibleColumns.value = dataTableToggleColumn(props.columns, visibleColumns.value, key, on);
}
</script>

<template>
  <NPopover
    v-if="!chooserAsSheet"
    :show="chooserOpen"
    trigger="manual"
    raw
    :show-arrow="false"
    placement="bottom-end"
    class="flare-data-table__chooser-popover"
    @clickoutside="onChooserClickOutside"
  >
    <template #trigger>
      <span ref="chooserTrigger" class="flare-data-table__chooser-trigger">
        <FlareIconButton
          :icon="flareIcons.settings"
          :ariaLabel="t('dataTable.columns')"
          size="sm"
          shape="square"
          aria-haspopup="dialog"
          :aria-expanded="chooserOpen"
          :aria-controls="chooserOpen ? chooserId : undefined"
          @click="toggleChooser"
        />
      </span>
    </template>
    <div
      :id="chooserId"
      ref="chooserPanel"
      class="flare-data-table__chooser"
      role="dialog"
      :aria-label="t('dataTable.columns')"
      @keydown="onChooserKeydown"
    >
      <FlareCheckbox
        v-for="column in columns"
        :key="column.key"
        class="flare-data-table__chooser-row"
        :label="column.title"
        :model-value="columnShown(column.key)"
        :disabled="chooserLocked(column)"
        @update:model-value="(on) => setColumn(column.key, on)"
      />
    </div>
  </NPopover>
  <template v-else>
    <span ref="chooserTrigger" class="flare-data-table__chooser-trigger">
      <FlareIconButton
        :icon="flareIcons.settings"
        :ariaLabel="t('dataTable.columns')"
        size="sm"
        shape="square"
        aria-haspopup="dialog"
        :aria-expanded="chooserOpen"
        @click="toggleChooser"
      />
    </span>
    <FlareBottomSheet :open="chooserOpen" presentation="sheet" :title="t('dataTable.columns')" @close="closeChooser(true)">
      <div ref="chooserPanel" class="flare-data-table__chooser flare-data-table__chooser--sheet" role="group" :aria-label="t('dataTable.columns')">
        <FlareCheckbox
          v-for="column in columns"
          :key="column.key"
          class="flare-data-table__chooser-row"
          :label="column.title"
          :model-value="columnShown(column.key)"
          :disabled="chooserLocked(column)"
          @update:model-value="(on) => setColumn(column.key, on)"
        />
      </div>
    </FlareBottomSheet>
  </template>
</template>

<style scoped>
.flare-data-table__chooser-trigger { display: inline-flex; }
.flare-data-table__chooser {
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-3xs);
  min-width: 200px;
  padding: var(--flare-size-spacing-sm);
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-elevated);
  box-shadow: var(--flare-shadow-md);
}
.flare-data-table__chooser--sheet {
  min-width: 0;
  padding: 0 var(--flare-size-spacing-lg) var(--flare-size-spacing-lg);
  border: none;
  border-radius: 0;
  background: transparent;
  box-shadow: none;
}
.flare-data-table__chooser-row {
  min-height: var(--flare-size-layout-control-height-md);
  padding: 0 var(--flare-size-spacing-xs);
  border-radius: var(--flare-size-radius-sm);
}
@media (hover: hover) {
  .flare-data-table__chooser-row:not(.is-disabled):hover { background: var(--flare-color-bg-hover); }
}
</style>
