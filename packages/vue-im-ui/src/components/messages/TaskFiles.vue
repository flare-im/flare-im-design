<script setup lang="ts">
import { computed, onBeforeUnmount, reactive, ref, shallowRef, watch } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import { useFileDropTarget } from "../../shared/useFileDropTarget";
import { formatBytes } from "../../shared/contracts/storage-usage";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareButton from "../general/FlareButton.vue";
import type { FlareTaskAttachment, FlareTaskReader } from "./task-page";

interface Entry {
  name: string;
  size: number;
  local?: File;
  remote?: FlareTaskAttachment;
  uploading?: boolean;
}
const props = defineProps<{
  files: FlareTaskAttachment[];
  upload?: (file: File) => Promise<FlareTaskAttachment>;
  read?: FlareTaskReader;
  disabled?: boolean;
}>();
const emit = defineEmits<{ change: [files: FlareTaskAttachment[], blocked: boolean] }>();
const { t, locale } = useFlareI18n();
const input = ref<HTMLInputElement>();
const rows = ref<Entry[]>([]);
watch(() => props.files, files => {
  rows.value = files.map(remote => ({ remote, name: remote.name, size: remote.sizeBytes }));
}, { immediate: true });
const canAdd = computed(() => !props.disabled && Boolean(props.upload) && rows.value.length < 5);
const invalid = ref(false);
function changed() {
  const uploaded = rows.value.flatMap(row => row.remote ? [row.remote] : []);
  emit("change", uploaded, uploaded.length !== rows.value.length);
}
async function send(row: Entry) {
  if (!props.upload || props.disabled || !row.local || row.uploading) return;
  row.uploading = true;
  try { row.remote = await props.upload(row.local); }
  catch { row.remote = undefined; }
  finally {
    row.uploading = false;
    if (rows.value.includes(row)) changed();
  }
}
function add(files: File[]) {
  if (!canAdd.value) return;
  invalid.value = files.length + rows.value.length > 5 || files.some(file => !file.size || file.size > 5 * 1024 * 1024);
  if (invalid.value) return;
  for (const local of files) {
    const row = reactive<Entry>({ local, name: local.name, size: local.size });
    rows.value.push(row);
    void send(row);
  }
  changed();
}
function picked() {
  add(Array.from(input.value?.files ?? []));
  if (input.value) input.value.value = "";
}
const { dragging, enter, over, leave, dropped } = useFileDropTarget(() => canAdd.value, add);
const preview = shallowRef<Entry>();
const url = ref(""), text = ref(""), image = ref(false), failed = ref(false);
function close() {
  if (url.value) URL.revokeObjectURL(url.value);
  preview.value = undefined;
  url.value = text.value = "";
  failed.value = image.value = false;
}
onBeforeUnmount(close);
async function open(row: Entry) {
  close();
  preview.value = row;
  try {
    const blob = row.local ?? (row.remote && await props.read?.(row.remote));
    if (!blob) throw new Error();
    const content = blob.type === "text/plain" ? await blob.slice(0, 65536).text() : "";
    if (preview.value !== row) return;
    text.value = content;
    image.value = /^image\/(jpeg|png|webp|gif)$/.test(blob.type);
    // Never navigate the webview to user-supplied active content.
    url.value = URL.createObjectURL(image.value ? blob : blob.slice(0, blob.size, "application/octet-stream"));
  } catch {
    if (preview.value === row) failed.value = true;
  }
}
</script>

<template>
  <section v-if="upload || rows.length" :class="{ dragging }" @dragenter="enter" @dragover="over" @dragleave="leave" @drop="dropped">
    <header>{{ t("app.task.attachments") }}<span v-if="rows.length"> · {{ rows.length }}</span>
      <template v-if="upload">
        <input ref="input" hidden type="file" multiple @change="picked" />
        <FlareButton data-task-add-file appearance="text" :disabled="!canAdd" @click="input?.click()">
          <FlareIcon name="add" size="sm" /> {{ t("app.task.addFile") }}
        </FlareButton>
      </template>
    </header>
    <div class="files">
      <div v-for="(row, index) in rows" :key="index" class="file">
        <button class="preview" type="button" :disabled="!row.local && (disabled || !read)" @click="open(row)">
          <FlareIcon name="file" size="md" />
          <span><strong>{{ row.name }}</strong>
            <small>{{ row.uploading ? t("app.task.uploading") : formatBytes(row.size, locale) }}</small>
          </span>
          <FlareIcon v-if="!upload" name="chevron-right" size="sm" />
        </button>
        <FlareButton v-if="!row.remote && !row.uploading" appearance="text" :disabled="disabled" :label="t('app.task.fileRetry')" @click="send(row)" />
        <FlareButton v-if="upload" data-task-remove-file :aria-label="t('app.task.removeFile')" appearance="text" :disabled="disabled"
          @click="rows.splice(index, 1); changed()"><FlareIcon name="close" size="sm" /></FlareButton>
      </div>
    </div>
    <small v-if="upload" :class="{ problem: invalid }">{{ t("app.task.fileHint") }}</small>
    <small v-if="rows.some(row => !row.remote && !row.uploading)" class="problem">{{ t("app.task.uploadFailed") }}</small>
    <FlareBottomSheet v-if="preview" open :title="preview.name" show-close @close="close">
      <div class="content">
        <template v-if="failed">
          {{ t("app.task.previewFailed") }}
          <FlareButton :label="t('common.retry')" @click="open(preview)" />
        </template>
        <template v-else-if="url">
          <img v-if="image" :src="url" :alt="preview.name" @error="failed = true" />
          <pre v-if="text">{{ text }}</pre>
          <a :href="url" :download="preview.name"><FlareIcon name="download" size="sm" /> {{ preview.name }} · {{ formatBytes(preview.size, locale) }}</a>
        </template>
        <template v-else>{{ t("app.task.reading") }}</template>
      </div>
    </FlareBottomSheet>
  </section>
</template>

<style scoped>
section { margin-top: var(--flare-size-spacing-lg); }
.dragging { outline: 2px dashed var(--flare-color-border-selected); }
header, .file, .preview { display: flex; align-items: center; }
header, small { font-size: var(--flare-size-font-size-md); color: var(--flare-color-text-secondary); }
header { font-weight: var(--flare-size-font-weight-semibold); padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-xs); }
header :last-child { margin-inline-start: auto; }
.files { border-radius: var(--flare-size-radius-2xl); background: var(--flare-color-bg-primary); padding-inline: var(--flare-size-spacing-lg); }
.file + .file { border-top: 1px solid var(--flare-color-border-secondary); }
.preview { font: inherit; text-align: start; border: none; color: inherit; background: none; gap: var(--flare-size-spacing-md); min-height: 64px; padding: 0; flex: 1; min-width: 0; cursor: pointer; }
.preview span { flex: 1; overflow-wrap: anywhere; }
.preview :first-child:not(strong), a { color: var(--flare-color-primary-text); }
small { display: block; margin-top: var(--flare-size-spacing-xs); }
.problem { color: var(--flare-color-error-text); }
.content { padding: var(--flare-size-spacing-lg); overflow-wrap: anywhere; }
img { display: block; max-width: 100%; max-height: 55vh; margin: auto; }
pre { white-space: pre-wrap; max-height: 50vh; overflow: auto; }
</style>
