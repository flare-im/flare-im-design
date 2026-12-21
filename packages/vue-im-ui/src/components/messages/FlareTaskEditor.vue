<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, shallowRef, watch } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import type { FlarePluginInput, FlarePluginMember } from "../../shared/contracts/plugin-ui";
import FlareScreen from "../layout/FlareScreen.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareInput from "../general/FlareInput.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareDatePicker from "../form/FlareDatePicker.vue";
import FlareContactPicker from "../composer/FlareContactPicker.vue";
import FlareDangerConfirm from "../scenes/FlareDangerConfirm.vue";
import TaskRecipients from "./TaskRecipients.vue";
import TaskFiles from "./TaskFiles.vue";
import { extractClipboardFiles, isEditorPasteTarget } from "./task-clipboard";
import type { FlareTaskAttachment, FlareTaskDraft, FlareTaskReader, FlareTaskRecipient, FlareTaskRow } from "./task-page";

const props = defineProps<{
  group: string;
  avatarUrl?: string;
  viewerId: string;
  members: FlarePluginMember[];
  inputs?: FlarePluginInput[];
  task?: FlareTaskRow;
  scope?: { recipients: FlareTaskRecipient[]; removesDone: boolean };
  offline?: boolean;
  writing?: boolean;
  error?: string;
  upload: (file: File) => Promise<FlareTaskAttachment>;
  read?: FlareTaskReader;
}>();
const emit = defineEmits<{ close: []; plan: [assignees: string[]]; submit: [draft: FlareTaskDraft] }>();
const { t } = useFlareI18n();
const field = (id: string) => props.inputs?.find(input => input.id === id);
const title = ref(props.task?.title ?? "");
const description = ref(props.task?.description ?? "");
const deadline = ref(props.task?.deadlineMs ?? null);
const initialFiles = props.task?.attachments ?? [];
const files = shallowRef(initialFiles);
const blocked = ref(false), picking = ref(false);
const confirm = ref<"removeDone" | "discard">();
const body = ref<HTMLElement>();
const taskFiles = ref<InstanceType<typeof TaskFiles>>();
const ids = ref([...(props.task?.assigneeIds ?? [])]);
const offlineOrBusy = computed(() => props.offline || props.writing);
const entries = computed(() => {
  const map = new Map(props.members.map(person => [person.userId, person]));
  for (const id of props.task?.assigneeIds ?? []) if (!map.has(id)) map.set(id, { userId: id, name: id });
  return [...map.values()].map(item => ({ ...item, isSelf: item.userId === props.viewerId }));
});
const membersById = computed(() => new Map(entries.value.map(person => [person.userId, person])));
const selected = computed(() => ids.value.flatMap(id => membersById.value.get(id) ?? []));
const people = computed(() => new Map(entries.value.map(person => [person.userId, { name: person.name, avatar: person.avatarUrl }])));
const draft = computed<FlareTaskDraft>(() => ({
  title: title.value.trim(), description: description.value.trim() || undefined, deadlineMs: deadline.value ?? undefined,
  assigneeIds: ids.value, attachments: files.value,
}));
const initial = JSON.stringify(draft.value);
const dirty = computed(() => blocked.value || initial !== JSON.stringify(draft.value));
const disabled = computed(() => offlineOrBusy.value || blocked.value || !draft.value.title || !ids.value.length ||
  (props.task && (!dirty.value || !props.scope)));
function plan() { if (props.task && !props.offline) emit("plan", ids.value); }
watch([ids, () => props.offline], plan, { immediate: true });
function save(confirmed = false) {
  if (disabled.value) return;
  if (props.scope?.removesDone && !confirmed) confirm.value = "removeDone";
  else emit("submit", draft.value);
}
function close() {
  if (props.writing) return;
  if (dirty.value) confirm.value = "discard";
  else emit("close");
}
function confirmed() {
  if (confirm.value === "discard") emit("close");
  else save(true);
  confirm.value = undefined;
}
function onPaste(event: ClipboardEvent) {
  if (offlineOrBusy.value || picking.value || confirm.value || taskFiles.value?.previewing) return;
  const root = body.value?.closest<HTMLElement>(".flare-screen") ?? body.value ?? null;
  if (!isEditorPasteTarget(event.target, root)) return;
  const pasted = extractClipboardFiles(event.clipboardData);
  if (!pasted.length) return;
  event.preventDefault();
  event.stopPropagation();
  taskFiles.value?.add(pasted);
}
onMounted(() => document.addEventListener("paste", onPaste, true));
onBeforeUnmount(() => document.removeEventListener("paste", onPaste, true));
defineExpose({ close });
</script>

<template>
  <FlareScreen :title="t(task ? 'app.task.editTask' : 'app.task.createTask')" back padded surface="canvas" :content-max-width="620" @back="close">
    <FlareStatusBanner v-if="offline" :text="t('app.task.offline')" tone="warning" />
    <FlareStatusBanner v-if="error" :text="error" tone="danger" :action-text="task && !scope ? t('common.retry') : undefined" @action="plan" />
    <section ref="body">
      <div class="group"><FlareAvatar :name="group" :size="28" :avatar-url="avatarUrl" group /> {{ group }}</div>
      <div class="card fields">
        <label>{{ t("app.task.title") }}
          <FlareInput v-model="title" required :disabled="offlineOrBusy" :max-length="field('title')?.maxLength ?? 100" count-by="codepoint"
            :show-count="false" :placeholder="field('title')?.placeholder ?? t('app.task.title')" />
        </label>
        <label>{{ t("app.task.description") }}
          <FlareInput v-model="description" multiline :autosize="{ minRows: 3, maxRows: 8 }" :disabled="offlineOrBusy"
            :max-length="field('description')?.maxLength ?? 1000" count-by="codepoint" :show-count="false"
            :placeholder="field('description')?.placeholder ?? t('app.task.description')" />
        </label>
      </div>
      <div class="card">
        <button type="button" class="row" :disabled="offlineOrBusy" @click="picking = true">
          <FlareIcon name="people" size="sm" /> {{ t("app.task.assignees") }}
          <span class="selected">{{ selected.map(item => item.name).join(", ") || t("app.task.unspecified") }}</span>
          <FlareIcon name="chevron-right" size="sm" />
        </button>
        <div class="row">
          <FlareIcon name="calendar" size="sm" /> {{ t("app.task.due") }}
          <div class="date">
            <FlareDatePicker :model-value="deadline" mode="datetime" value-type="timestamp" :disabled="offlineOrBusy"
              :placeholder="t('app.task.noDeadline')" clearable @update:model-value="value => deadline = typeof value === 'number' ? value : null" />
          </div>
        </div>
      </div>
      <TaskFiles ref="taskFiles" :files="initialFiles" :disabled="offlineOrBusy" :upload="upload" :read="read"
        @change="(ready, pending) => { files = ready; blocked = pending; }" />
      <div v-if="task && scope" class="card">
        <TaskRecipients editing :people="people" :recipients="scope.recipients" />
        <small v-if="scope.recipients.length">{{ t("app.task.saveHint") }}</small>
      </div>
    </section>
    <template #footer>
      <div class="submit"><FlareButton data-task-save block size="lg" :disabled="disabled" :loading="writing"
        :label="t(task ? 'app.task.save' : 'app.task.sendGroup')" @click="save()" /></div>
    </template>
    <FlareBottomSheet v-if="picking" open fill :title="t('app.task.assignees')" @close="picking = false">
      <FlareContactPicker :groups="[{ id: 'groupMembers', entries }]" multiple :title="t('app.task.assignees')"
        :initial-selected="selected" :max-selected="field('assigneeIds')?.max ?? 50" :sending="offlineOrBusy"
        @select="items => { ids = items.map(item => item.userId); picking = false; }" @cancel="picking = false" />
    </FlareBottomSheet>
    <FlareDangerConfirm v-if="confirm" open :target="title" :title="t('app.task.' + confirm)" :description="t('app.task.' + confirm + 'Hint')"
      :confirm-text="t(confirm === 'discard' ? 'app.task.discard' : 'app.task.save')" @cancel="confirm = undefined" @confirm="confirmed" />
  </FlareScreen>
</template>

<style scoped>
section { font-size: var(--flare-size-font-size-xl); overflow-wrap: anywhere; }
.group, .row { display: flex; gap: var(--flare-size-spacing-sm); align-items: center; }
.group { padding: var(--flare-size-spacing-xs); }
.card { border-radius: var(--flare-size-radius-2xl); background: var(--flare-color-bg-primary); padding-inline: var(--flare-size-spacing-lg); margin-top: var(--flare-size-spacing-md); }
.fields { padding-block: var(--flare-size-spacing-md); }
label, small { display: grid; gap: var(--flare-size-spacing-xs); font-size: var(--flare-size-font-size-md); color: var(--flare-color-text-secondary); }
label + label { margin-top: var(--flare-size-spacing-sm); }
small { padding-bottom: var(--flare-size-spacing-md); }
.row { min-height: 54px; width: 100%; text-align: start; color: inherit; background: none; border: 0; padding: 0; font: inherit; }
button { cursor: pointer; }
.row + .row { border-top: 1px solid var(--flare-color-border-secondary); }
.date, .selected { margin-inline-start: auto; min-width: 0; max-width: 62%; }
.selected { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; color: var(--flare-color-text-secondary); }
.submit { padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-lg); }
</style>
