<script setup lang="ts">
import { computed, useSlots } from "vue";
import FlareAdminList from "../../data/FlareAdminList.vue";
import type { FlareAdminPagination } from "../../data/admin-list";
import { dataTableIsCursor } from "../../data/data-table";
import FlareUserIdentity from "../../data/FlareUserIdentity.vue";
import FlareDataTable from "../../data/FlareDataTable.vue";
import FlareAdminCardGrid from "../../data/FlareAdminCardGrid.vue";
import FlareAdminPolicyCard from "../../data/FlareAdminPolicyCard.vue";
import FlareAdminRowActions, {
  type FlareAdminRowAction,
} from "../../data/FlareAdminRowActions.vue";
import FlareButton from "../../general/FlareButton.vue";
import FlareTag from "../../general/FlareTag.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { flareServerNowMs } from "../../../shared/server-clock";
import { usePluginRowActions } from "./pluginRowActions";
import PluginRowsList from "./PluginRowsList.vue";
import {
  flarePluginBadgeTone,
  flarePluginDateTime,
  flarePluginRowTexts,
  type FlarePluginAction,
  type FlarePluginRow,
  type FlarePluginRowsBlock,
  type FlarePluginRowsLayout,
  type FlarePluginStrings,
} from "../../../shared/contracts/plugin-ui";

// A rows block. `list` (a plugin page, spec rules.pageRows): one item per row — the badge and the first cell, then
// the other cells joined with " · ", then the row's action keys; rows page with the page, so there is no load
// more here. `table` (the console's admin lists, rules.rows): the kit DataTable with the columns, the badge in the
// first cell, each row's actions, a row click for the row's detail and "load more" for the next page. Either way a
// key is drawn once (the first), since rows are identified by it.
const props = withDefaults(
  defineProps<{
    block: FlarePluginRowsBlock;
    strings: FlarePluginStrings;
    busy: boolean;
    busyActionId?: string;
    /** The row whose action is in flight: only its key spins (the others wait through `busy`). */
    busyRow?: string | null;
    layout?: FlarePluginRowsLayout | "admin-list";
    labelRows?: boolean;
    adminLabel?: string;
    detailLabel?: string;
    adminContent?: boolean;
    embedded?: boolean;
    searchText?: string;
    loading?: boolean;
    disabled?: boolean;
    error?: string;
    filtersInvalid?: boolean;
    pagination?: FlareAdminPagination;
    /** Formats a time column's epoch milliseconds; absent keeps the default "M月d日 HH:mm". */
    formatTime?: (ms: number) => string;
  }>(),
  { busyActionId: undefined, busyRow: null, layout: "table", labelRows: false },
);
const emit = defineEmits<{
  (
    e: "rowAction",
    action: FlarePluginAction,
    row: FlarePluginRow,
    input: unknown,
  ): void;
  (e: "openRow", row: FlarePluginRow): void;
  (e: "loadMore", cursor: string): void;
  (e: "search"): void;
  (e: "reset"): void;
  (e: "update:pagination", value: FlareAdminPagination): void;
}>();
const visibleColumnKeys = defineModel<string[] | null>("visibleColumnKeys", {
  default: null,
});
const expandedRowKeys = defineModel<string[] | undefined>("expandedRowKeys");
const slots = useSlots();
const controlSlots = computed(() =>
  [
    "filters",
    "query-actions",
    "actions",
    "tools",
    "error-actions",
    "notice",
    "help",
    "content",
  ].filter((name) => !!slots[name]),
);
const { t } = useFlareI18nOptional();
const tableProps = computed(() =>
  props.layout === "admin-list"
    ? {
        label: props.adminLabel || t("pluginView.detail"),
        rowKey: "id",
        loading: props.loading,
        disabled: props.disabled || props.busy,
        error: props.error,
        errorPresentation: "neutral" as const,
        pagination: props.embedded && props.pagination && !dataTableIsCursor(props.pagination) && props.pagination.total !== undefined && props.pagination.total <= props.pagination.pageSize
          ? undefined : props.pagination,
        filtersInvalid: props.filtersInvalid,
        searchText: props.searchText,
        rowActionsWidth: actionsWidth.value,
        embedded: props.embedded,
        controls: !props.embedded,
        layout:
          props.adminContent ? ("content" as const)
            : props.block.presentation === "cards" ? ("cards" as const)
              : ("table" as const),
      }
    : {
        density: "compact" as const,
        responsive: "scroll" as const,
        stickyHeader: true,
        stickyActions: true,
      },
);

const nowMs = flareServerNowMs();
const { rows, actionOf, spins, rowActions } = usePluginRowActions(props);

// ── admin row actions: the console's rule (spec 5.1), at most three on the
// row and the rest under "more"; the detail key stands apart ───────────────
const ROW_ACTIONS_MAX = 3;
/** `entries` (a row's actions) as the kit's admin row actions; the one in flight spins. */
function adminActions(
  row: FlarePluginRow,
  entries: readonly { action: FlarePluginAction }[],
  disabled: boolean,
): FlareAdminRowAction[] {
  return entries.map(({ action }) => ({
    key: action.id,
    label: action.label,
    danger: action.style === "danger",
    disabled,
    loading: spins(row, action),
  }));
}
/** The row's first cell: names its "more" menu apart from the other rows'. */
const rowName = (row: FlarePluginRow) =>
  flarePluginRowTexts(props.block, row, nowMs, props.strings, undefined, props.formatTime)[0] ?? "";
/** Runs the row action `key` names, as a click on its own key would. */
function selectRowAction(row: FlarePluginRow, key: string): void {
  const entry = rowActions(row).find((candidate) => candidate.action.id === key);
  if (entry) emit("rowAction", entry.action, row, entry.input);
}
/** The action column fits the most keys a row shows: its detail and at most three more. */
const actionsWidth = computed(() => {
  const most = rows.value.reduce(
    (widest, row) =>
      Math.max(
        widest,
        (row.detailInput !== undefined ? 1 : 0) +
          Math.min(rowActions(row).length, ROW_ACTIONS_MAX),
      ),
    0,
  );
  return most <= 2 ? 140 : most === 3 ? 200 : 240;
});


// ── cards: the first cell titles the card, the second describes it,
// the others are its details and the row's keys are its control ──────────
function currentCard(
  block: FlarePluginRowsBlock,
  row: FlarePluginRow,
): boolean {
  return (
    !props.busy &&
    !props.disabled &&
    !props.loading &&
    props.block === block &&
    rows.value.find((current) => current.key === row.key) === row
  );
}
const cards = computed(() =>
  props.block.presentation === "cards"
    ? rows.value.map((row) => {
        const block = props.block;
        const detailInput = row.detailInput;
        const detailSnapshot = JSON.stringify(detailInput);
        const [title = "", description, ...details] = flarePluginRowTexts(
          props.block,
          row,
          nowMs,
          props.strings,
          undefined,
          props.formatTime,
        );
        return {
          row,
          title,
          description,
          source:
            details.filter((text) => text.trim()).join(" · ") || undefined,
          open: () => {
            if (
              currentCard(block, row) &&
              detailInput !== undefined &&
              row.detailInput === detailInput &&
              JSON.stringify(detailInput) === detailSnapshot
            )
              emit("openRow", row);
          },
          actions: rowActions(row).map((entry) => {
            const inputSnapshot = JSON.stringify(entry.input);
            return {
              ...entry,
              run: () => {
                if (
                  !currentCard(block, row) ||
                  actionOf(entry.action.id) !== entry.action ||
                  !row.actions.some(
                    (current) =>
                      current.id === entry.action.id &&
                      current.input === entry.input,
                  ) ||
                  JSON.stringify(entry.input) !== inputSnapshot
                )
                  return;
                emit("rowAction", entry.action, row, entry.input);
              },
            };
          }),
        };
      })
    : null,
);
const cardsByKey = computed(
  () => new Map((cards.value ?? []).map((card) => [card.row.key, card])),
);
function cardFor(record: Record<string, unknown>) {
  const card = cardsByKey.value.get(String(record.id));
  return card ? [card] : [];
}
const loadMore = computed(() => {
  const block = props.block;
  const cursor = block.nextCursor;
  return () => {
    if (
      !cursor ||
      props.layout !== "admin-list" ||
      props.pagination ||
      props.busy ||
      props.disabled ||
      props.loading ||
      props.block !== block ||
      props.block.nextCursor !== cursor
    )
      return;
    emit("loadMore", cursor);
  };
});

// ── table ────────────────────────────────────────────────────────────────
const columns = computed(() =>
  props.block.columns.map((column, index) => ({
    key: `c${index}`,
    title: column.label,
    minWidth:
      index === 0
        ? 180
        : column.format === "time"
          ? 136
          : rows.value.some((row) => row.cells[index]?.user)
            ? 200
            : 120,
    ellipsis: false,
  })),
);
const tableRows = computed(() =>
  rows.value.map((row) => {
    const record: Record<string, unknown> = { id: row.key };
    props.block.columns.forEach((column, index) => {
      const cell = row.cells[index];
      record[`c${index}`] =
        column.format === "time" && typeof cell?.timeMs === "number"
          ? (props.formatTime?.(cell.timeMs) ??
            flarePluginDateTime(cell.timeMs, nowMs, props.strings))
          : (cell?.text ?? "");
    });
    return record;
  }),
);
const byKey = computed(() => new Map(rows.value.map((row) => [row.key, row])));
const hasActions = computed(() => rows.value.some((row) => row.actions.length));
const opens = computed(() =>
  rows.value.some((row) => row.detailInput !== undefined),
);
// The table is a row-click target only when some row opens a detail (it draws rows as controls then).
const rowListeners = computed(() =>
  opens.value ? { rowClick: onRowClick } : {},
);
function onRowClick(record: Record<string, unknown>): void {
  if (props.busy || props.disabled || props.loading) return;
  const row = byKey.value.get(String(record.id));
  if (row && row.detailInput !== undefined) emit("openRow", row);
}
</script>

<template>
  <PluginRowsList
    v-if="layout === 'list'"
    :block="block"
    :strings="strings"
    :busy="busy"
    :busy-action-id="busyActionId"
    :busy-row="busyRow"
    :label-rows="labelRows"
    :format-time="formatTime"
    @row-action="(action: FlarePluginAction, row: FlarePluginRow, input: unknown) => emit('rowAction', action, row, input)"
  />
  <div
    v-else-if="layout === 'table' && cards"
    class="flare-plugin-rows flare-plugin-rows--cards"
  >
    <FlareAdminCardGrid v-if="cards.length" density="compact">
      <FlareAdminPolicyCard
        v-for="card in cards"
        :key="card.row.key"
        :title="card.title"
        :description="card.description"
        :source="card.source"
        :data-row-key="card.row.key"
      >
        <template
          v-if="card.actions.length || card.row.detailInput !== undefined"
          #control
        >
          <FlareButton
            v-if="card.row.detailInput !== undefined"
            size="sm"
            appearance="text"
            variant="secondary"
            :label="detailLabel ?? t('pluginView.detail')"
            :disabled="busy"
            data-row-detail="true"
            @click="emit('openRow', card.row)"
          />
          <FlareAdminRowActions
            v-if="card.actions.length"
            :actions="adminActions(card.row, card.actions, busy)"
            :max="ROW_ACTIONS_MAX"
            :label="card.title"
            @select="(key: string) => selectRowAction(card.row, key)"
          />
        </template>
      </FlareAdminPolicyCard>
    </FlareAdminCardGrid>
    <p v-else class="flare-plugin-rows__empty" data-rows-empty="true">
      {{ block.emptyText || t("pluginView.empty") }}
    </p>
    <FlareButton
      v-if="block.nextCursor"
      class="flare-plugin-rows__more"
      size="sm"
      variant="secondary"
      :label="t('common.loadMore')"
      :disabled="busy"
      data-rows-load-more="true"
      @click="emit('loadMore', block.nextCursor)"
    />
  </div>
  <div
    v-else
    class="flare-plugin-rows"
    :class="{ 'flare-plugin-rows--admin-list': layout === 'admin-list', 'flare-plugin-rows--embedded': embedded }"
  >
    <component
      :is="layout === 'admin-list' ? FlareAdminList : FlareDataTable"
      v-bind="tableProps"
      :columns="columns"
      :rows="tableRows"
      :empty-text="block.emptyText"
      v-model:visible-column-keys="visibleColumnKeys"
      v-model:expanded-row-keys="expandedRowKeys"
      v-on="rowListeners"
      @search="emit('search')"
      @reset="emit('reset')"
      @update:pagination="emit('update:pagination', $event)"
    >
      <template v-for="name in controlSlots" :key="name" #[name]
        ><slot :name="name"
      /></template>
      <template v-if="layout === 'admin-list' && slots['expanded-row']" #expanded-row="{ row }">
        <slot name="expanded-row" :row="byKey.get(String(row.id))!" />
      </template>
      <template v-if="layout === 'admin-list' && cards" #item="item">
        <FlareAdminPolicyCard
          v-for="card in cardFor(item.row)"
          :key="card.row.key"
          :title="card.title"
          :description="card.description"
          :source="card.source"
          :data-row-key="card.row.key"
        >
          <template
            v-if="card.actions.length || card.row.detailInput !== undefined"
            #control
          >
            <FlareButton
              v-if="card.row.detailInput !== undefined"
              size="sm"
              appearance="text"
              variant="secondary"
              :label="detailLabel ?? t('pluginView.detail')"
              :disabled="'disabled' in item ? item.disabled : true"
              data-row-detail="true"
              @click="card.open"
            />
            <FlareAdminRowActions
              v-if="card.actions.length"
              :actions="
                adminActions(
                  card.row,
                  card.actions,
                  'disabled' in item ? !!item.disabled : true,
                )
              "
              :max="ROW_ACTIONS_MAX"
              :label="card.title"
              @select="
                (key: string) =>
                  card.actions.find((entry) => entry.action.id === key)?.run()
              "
            />
          </template>
        </FlareAdminPolicyCard>
      </template>
      <template v-if="layout === 'admin-list' && !adminContent && !pagination && !embedded" #footer-summary>
        {{ t("dataTable.loadedItems", { count: rows.length }) }}
      </template>
      <template
        v-if="layout === 'admin-list' && !adminContent && !pagination && block.nextCursor"
        #footer-extra
      >
        <FlareButton
          size="sm"
          variant="secondary"
          :label="t('common.loadMore')"
          :disabled="busy || disabled || loading"
          data-rows-load-more="true"
          @click="loadMore"
        />
      </template>
      <template
        v-for="(_column, index) in block.columns"
        :key="index"
        #[`cell-c${index}`]="{ row, value }"
      >
        <span class="flare-plugin-rows__cell">
          <FlareTag
            v-if="index === 0 && byKey.get(String(row.id))?.badge"
            :label="byKey.get(String(row.id))!.badge!.text"
            :tone="flarePluginBadgeTone(byKey.get(String(row.id))!.badge!.tone)"
            data-row-badge="true"
          />
          <FlareUserIdentity
            v-if="byKey.get(String(row.id))?.cells[index]?.user"
            :user="byKey.get(String(row.id))!.cells[index]!.user!"
          />
          <span v-else>{{ value }}</span>
        </span>
      </template>
      <template v-if="hasActions || opens" #row-actions="{ row }">
        <FlareButton
          v-if="byKey.get(String(row.id))?.detailInput !== undefined"
          size="sm"
          appearance="text"
          variant="secondary"
          :label="detailLabel ?? t('pluginView.detail')"
          :disabled="busy"
          data-row-detail="true"
          @click="onRowClick(row)"
        />
        <FlareAdminRowActions
          v-if="rowActions(byKey.get(String(row.id))!).length"
          :actions="
            adminActions(
              byKey.get(String(row.id))!,
              rowActions(byKey.get(String(row.id))!),
              busy,
            )
          "
          :max="ROW_ACTIONS_MAX"
          :label="rowName(byKey.get(String(row.id))!)"
          @select="
            (key: string) => selectRowAction(byKey.get(String(row.id))!, key)
          "
        />
      </template>
    </component>
    <FlareButton
      v-if="block.nextCursor && layout !== 'admin-list'"
      class="flare-plugin-rows__more"
      size="sm"
      variant="secondary"
      :label="t('common.loadMore')"
      :disabled="busy"
      data-rows-load-more="true"
      @click="emit('loadMore', block.nextCursor)"
    />
  </div>
</template>

<style scoped>
.flare-plugin-rows {
  display: grid;
  gap: var(--flare-size-spacing-md);
  justify-items: center;
  min-width: 0;
}
.flare-plugin-rows > :first-child {
  width: 100%;
}
.flare-plugin-rows--admin-list {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-height: 0;
  align-items: stretch;
}
.flare-plugin-rows--admin-list > .flare-admin-list:not(.flare-admin-list--embedded) {
  flex: 1;
  min-height: 0;
}
.flare-plugin-rows--admin-list.flare-plugin-rows--embedded {
  flex: none;
}
.flare-plugin-rows__cell {
  display: inline-flex;
  flex-wrap: wrap;
  overflow-wrap: anywhere;
  white-space: normal;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  min-width: 0;
}
.flare-plugin-rows__empty {
  margin: 0;
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-text-tertiary);
}
</style>
