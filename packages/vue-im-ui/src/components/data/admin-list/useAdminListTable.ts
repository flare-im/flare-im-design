import { computed, h, type ComputedRef, type Ref, type Slots } from "vue";
import { NCheckbox, type DataTableColumns, type DataTableRowData, type DataTableRowKey } from "naive-ui";
import { ChevronRight } from "@lucide/vue";
import type { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import FlareIconButton from "../../general/FlareIconButton.vue";
import type { FlareAdminColumn } from "../admin-list";
import FlareAdminActions from "../FlareAdminActions.vue";
import { dataTableRowKey, dataTableSelection, dataTableToggleAll, dataTableToggleRow } from "../data-table";

/** FlareAdminList's Naive table wiring: columns with cell slots, selection, expansion and row activation. */
export function useAdminListTable(
  props: {
    readonly columns: readonly FlareAdminColumn[];
    readonly rows: readonly DataTableRowData[];
    readonly rowKey: string | ((row: DataTableRowData, index: number) => string);
    readonly selectable?: boolean;
    readonly rowSelectable?: (row: DataTableRowData, index: number) => boolean;
    readonly rowActionsWidth: number;
  },
  context: {
    slots: Slots;
    t: ReturnType<typeof useFlareI18nOptional>["t"];
    width: Ref<number>;
    locked: ComputedRef<boolean>;
    selectionLocked: ComputedRef<boolean>;
    checkedRowKeys: Ref<string[]>;
    shownColumns: ComputedRef<readonly FlareAdminColumn[]>;
    rowClickable: () => boolean;
    rowClick: (row: DataTableRowData, index: number) => void;
  },
) {
  const { slots, t, width, locked, selectionLocked, checkedRowKeys, shownColumns, rowClickable, rowClick } = context;
  const tableColumns = computed<DataTableColumns>(() => {
    const base: DataTableColumns = shownColumns.value.map((column) => ({
      ...column,
      fixed: column.key === "actions" ? "right" : column.fixed,
      width: column.key === "actions" ? (column.width ?? column.minWidth ?? props.rowActionsWidth) : column.width,
      ellipsis: column.ellipsis === true ? { tooltip: true } : column.ellipsis,
      align:
        column.align === "start"
          ? "left"
          : column.align === "end"
            ? "right"
            : column.align,
      render: (row, index) => {
        const render = () =>
          slots[column.slot ?? `cell-${column.key}`]?.({
            row,
            index,
            value: row[column.key],
          }) ??
          column.render?.(row, index) ??
          String(row[column.key] ?? "—");
        // `actions` is the shared operational-column convention; an audit column
        // named `action` is ordinary data and must not acquire button semantics.
        return column.key === "actions"
          ? h(
              FlareAdminActions,
              { label: String(column.title ?? t("dataTable.actions")) },
              render,
            )
          : render();
      },
    }));
    let actionKey = "__flare_actions__";
    while (base.some((column) => "key" in column && column.key === actionKey))
      actionKey += "_";
    if (slots["row-actions"])
      base.push({
        key: actionKey,
        title: t("dataTable.actions"),
        width: props.rowActionsWidth,
        fixed: "right",
        render: (row, index) =>
          h(FlareAdminActions, { label: t("dataTable.actions") }, () =>
            slots["row-actions"]?.({ row, index }),
          ),
      });
    if (slots["expanded-row"])
      base.unshift({
        type: "expand",
        width: 68,
        renderExpand: (row, index) =>
          h("div", {
            class: "flare-admin-list__expanded",
            style: {
              width: width.value > 0
                ? `calc(${width.value}px - 2 * var(--flare-size-spacing-md))`
                : "100%",
            },
          }, slots["expanded-row"]?.({ row, index })),
      });
    if (!props.selectable) return base;
    const update = selectionHandler.value;
    const keys = props.rows
      .filter((row, index) => props.rowSelectable?.(row, index) !== false)
      .map((row) => rowIdentity(row));
    const state = dataTableSelection(keys, checkedRowKeys.value);
    let key = "__flare_selection__";
    while (props.columns.some((column) => String(column.key) === key)) key += "_";
    return [
      {
        key,
        fixed: "left",
        width: 44,
        title: () =>
          h(NCheckbox, {
            checked: state === "all",
            indeterminate: state === "some",
            disabled: selectionLocked.value || !keys.length,
            "aria-disabled": selectionLocked.value || !keys.length,
            "aria-label": t("dataTable.selectAll"),
            "onUpdate:checked": () =>
              update(dataTableToggleAll(keys, checkedRowKeys.value)),
          }),
        render: (row, index) =>
          h(NCheckbox, {
            checked: checkedRowKeys.value.includes(rowIdentity(row)),
            disabled:
              selectionLocked.value ||
              props.rowSelectable?.(row, index) === false,
            "aria-disabled":
              selectionLocked.value ||
              props.rowSelectable?.(row, index) === false,
            "aria-label": t("dataTable.selectRow", { index: index + 1 }),
            "onUpdate:checked": (on) =>
              update(
                dataTableToggleRow(rowIdentity(row), checkedRowKeys.value, on),
              ),
          }),
      },
      ...base,
    ];
  });
  const tableRows = computed(() => [...props.rows]);
  function expansionIcon({ expanded }: { expanded: boolean }) {
    return h(FlareIconButton, {
      icon: ChevronRight,
      size: "sm",
      shape: "square",
      ariaLabel: t(expanded ? "plugin.admin.collapse" : "plugin.admin.expand"),
      "aria-expanded": expanded,
      disabled: locked.value,
    });
  }
  const scrollX = computed(() =>
    shownColumns.value.reduce(
      (sum, column) =>
        sum + (Number(column.width) || Number(column.minWidth) || 160),
      (props.selectable ? 44 : 0) +
        (slots["expanded-row"] ? 68 : 0) +
        (slots["row-actions"] ? props.rowActionsWidth : 0),
    ),
  );
  const selectionHandler = computed(() => {
    const snapshot = props.rows;
    return (keys: DataTableRowKey[]) => {
      if (selectionLocked.value || !props.selectable || props.rows !== snapshot)
        return;
      const allowed = new Set(
        props.rows
          .filter((row, index) => props.rowSelectable?.(row, index) !== false)
          .map((row) => rowIdentity(row)),
      );
      const existing = new Set(checkedRowKeys.value);
      if (
        keys.some(
          (key) => !allowed.has(String(key)) && !existing.has(String(key)),
        )
      )
        return;
      checkedRowKeys.value = [...new Set(keys.map(String))];
    };
  });
  function rowIdentity(row: Record<string, unknown>) {
    return dataTableRowKey(row, props.rowKey, props.rows.indexOf(row));
  }
  function rowProps(row: DataTableRowData, index: number) {
    if (!rowClickable()) return {};
    const snapshot = props.rows;
    const activate = () => {
      if (!locked.value && props.rows === snapshot && props.rows.includes(row))
        rowClick(row, index);
    };
    return {
      tabindex: 0,
      onClick: (event: MouseEvent) => {
        if (
          !(event.target as Element)?.closest(
            "button,a,input,select,textarea,[role=button]",
          )
        )
          activate();
      },
      onKeydown: (event: KeyboardEvent) => {
        if (
          event.target === event.currentTarget &&
          (event.key === "Enter" || event.key === " ")
        ) {
          event.preventDefault();
          activate();
        }
      },
    };
  }
  return { tableColumns, tableRows, expansionIcon, scrollX, selectionHandler, rowIdentity, rowProps };
}
