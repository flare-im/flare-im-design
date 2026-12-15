<script lang="ts">
/** Only a rendered page or text cells enter the view. The host owns decoding and URL lifetime. */
export type FlareDocumentPage = { page: number; pages: number } & (
  | { kind: "image"; url: string }
  | { kind: "table"; sheets: string[]; sheet: number; headings: string[]; offset: number; rows: string[][] }
);
</script>

<script setup lang="ts">
import { computed } from "vue";
import FlareDataTable from "../data/FlareDataTable.vue";
import FlareSelect from "../form/FlareSelect.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareModal from "../general/FlareModal.vue";
import FlareSkeleton from "../general/FlareSkeleton.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

const props = defineProps<{ title: string; content?: FlareDocumentPage; loading: boolean }>();
const emit = defineEmits<{ close: []; navigate: [page: number, sheet: number]; failed: [] }>();
const { t } = useFlareI18n();
const sheet = computed(() => props.content?.kind === "table" ? props.content.sheet : 0);
const table = computed(() => {
  const page = props.content;
  if (page?.kind !== "table") return;
  return {
    label: page.sheets[page.sheet],
    sheets: page.sheets.map((label, index) => ({ label, value: String(index) })),
    columns: [{ key: "id", title: "#" }, ...page.headings.map(key => ({ key, title: key, minWidth: "8em" }))],
    rows: page.rows.map((cells, index) => ({
      id: String(index + page.offset + 1),
      ...Object.fromEntries(page.headings.map((key, col) => [key, cells[col]])),
    })),
  };
});
const counter = computed(() => props.content && t("dataTable.pageOf", { page: props.content.page, pages: props.content.pages }));
</script>

<template>
  <FlareModal :open="loading || !!content" :title="title" show-close width="92vw" max-height="90vh" fill @close="emit('close')">
    <div class="flare-document" :aria-busy="loading">
      <FlareSkeleton v-if="!content" variant="text" :rows="6" />
      <template v-else>
        <div class="flare-document__controls">
          <FlareSelect v-if="table" :options="table.sheets" :model-value="String(sheet)"
            :aria-label="t('documentPreview.sheet')" :disabled="loading"
            @update:model-value="emit('navigate', 1, Number($event))" />
          <FlareButton size="sm" variant="secondary" :label="t('dataTable.previous')"
            :disabled="loading || content.page <= 1" @click="emit('navigate', content.page - 1, sheet)" />
          <span role="status">{{ counter }}</span>
          <FlareButton size="sm" variant="secondary" :label="t('dataTable.next')"
            :disabled="loading || content.page >= content.pages" @click="emit('navigate', content.page + 1, sheet)" />
        </div>
        <img v-if="content.kind === 'image'" :src="content.url" :alt="title + ' ' + counter"
          draggable="false" referrerpolicy="no-referrer" @error="emit('failed')" />
        <FlareDataTable v-else-if="table" :key="sheet + '/' + content.page" :label="table.label" responsive="scroll"
          :columns="table.columns" :rows="table.rows" />
      </template>
    </div>
  </FlareModal>
</template>

<style scoped>
.flare-document { padding: var(--flare-size-spacing-lg); }
.flare-document__controls {
  display: flex; align-items: center; gap: var(--flare-size-spacing-sm); flex-wrap: wrap;
  justify-content: center; padding-bottom: var(--flare-size-spacing-md);
}
.flare-document img { display: block; max-width: 100%; height: auto; margin-inline: auto; }
</style>
