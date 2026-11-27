<script setup lang="ts">
/** FlareAdminList's remote paging keys: Naive pagination for counted lists, previous/next for a cursor. */
import { computed, type HTMLAttributes } from "vue";
import { NButton, NPagination, NSelect, NText, type SelectProps } from "naive-ui";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import type { FlareAdminPagination } from "../admin-list";
import { dataTableIsCursor, dataTablePageCount } from "../data-table";

const props = defineProps<{
  pagination: FlareAdminPagination;
  compact: boolean;
  width: number;
  pagingLocked: boolean;
}>();
const emit = defineEmits<{ "update:pagination": [value: FlareAdminPagination] }>();
const { t } = useFlareI18nOptional();
const pageHandler = computed(() => {
  const snapshot = props.pagination;
  return (page: number) => {
    if (
      !snapshot ||
      props.pagingLocked ||
      snapshot !== props.pagination ||
      !Number.isSafeInteger(page) ||
      page < 1 ||
      (dataTableIsCursor(snapshot)
        ? page !== snapshot.page - 1 &&
          !(snapshot.hasNext && page === snapshot.page + 1)
        : page > dataTablePageCount(snapshot)) ||
      page === snapshot.page
    )
      return;
    emit("update:pagination", { ...snapshot, page });
  };
});
const pageSizeHandler = computed(() => {
  const snapshot = props.pagination;
  return (pageSize: number) => {
    if (
      !snapshot ||
      props.pagingLocked ||
      snapshot !== props.pagination ||
      !(snapshot.pageSizes ?? []).includes(pageSize) ||
      pageSize === snapshot.pageSize
    )
      return;
    emit("update:pagination", { ...snapshot, page: 1, pageSize });
  };
});
const previousPageHandler = computed(() => {
  const snapshot = props.pagination,
    change = pageHandler.value;
  return () => {
    if (snapshot) change(snapshot.page - 1);
  };
});
const nextPageHandler = computed(() => {
  const snapshot = props.pagination,
    change = pageHandler.value;
  return () => {
    if (snapshot) change(snapshot.page + 1);
  };
});
const pageSizeSelectProps = computed<SelectProps & HTMLAttributes>(() => ({
  "aria-label": t("dataTable.pageSize"),
  inputProps: { "aria-label": t("dataTable.pageSize") },
  placement: "top-end",
}));
</script>

<template>
  <NSelect
    v-if="
      pagination &&
      !dataTableIsCursor(pagination) &&
      compact &&
      pagination.pageSizes?.length
    "
    class="flare-admin-list__compact-page-size"
    size="small"
    :aria-label="t('dataTable.pageSize')"
    :input-props="{ 'aria-label': t('dataTable.pageSize') }"
    :value="pagination.pageSize"
    :options="
      pagination.pageSizes.map((value) => ({
        value,
        label: t('dataTable.perPage', { size: value }),
      }))
    "
    :disabled="pagingLocked"
    style="width: 112px"
    @update:value="pageSizeHandler"
  />
  <div
    v-if="pagination && dataTableIsCursor(pagination)"
    class="flare-admin-list__cursor"
    :aria-label="t('dataTable.pagination')"
  >
    <NSelect
      v-if="pagination.pageSizes?.length && !compact"
      size="small"
      :aria-label="t('dataTable.pageSize')"
      :value="pagination.pageSize"
      :options="
        pagination.pageSizes.map((value) => ({
          value,
          label: String(value),
        }))
      "
      :disabled="pagingLocked"
      style="width: 90px"
      @update:value="pageSizeHandler"
    />
    <NButton
      size="small"
      :disabled="pagingLocked || pagination.page <= 1"
      :aria-label="t('dataTable.previous')"
      @click="previousPageHandler"
      >‹</NButton
    >
    <NText aria-live="polite">{{
      t("dataTable.pageOnly", { page: pagination.page })
    }}</NText>
    <NButton
      size="small"
      :disabled="pagingLocked || !pagination.hasNext"
      :aria-label="t('dataTable.next')"
      @click="nextPageHandler"
      >›</NButton
    >
  </div>
  <NPagination
    v-else-if="pagination"
    size="small"
    :page="pagination.page"
    :page-size="pagination.pageSize"
    :page-sizes="
      pagination.pageSizes ? [...pagination.pageSizes] : undefined
    "
    :show-size-picker="!compact && !!pagination.pageSizes?.length"
    :page-slot="width > 1000 ? 7 : 5"
    :simple="compact || dataTableIsCursor(pagination)"
    :page-count="
      dataTableIsCursor(pagination)
        ? pagination.page + (pagination.hasNext ? 1 : 0)
        : undefined
    "
    :item-count="pagination.total"
    :show-quick-jumper="
      !compact &&
      !dataTableIsCursor(pagination) &&
      (pagination.total ?? 0) > pagination.pageSize * 7
    "
    :display-order="['size-picker', 'pages', 'quick-jumper']"
    :disabled="pagingLocked"
    :select-props="pageSizeSelectProps"
    @update:page="pageHandler"
    @update:page-size="pageSizeHandler"
  />
</template>

<style scoped>
.flare-admin-list__cursor {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
}
</style>
