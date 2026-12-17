<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import { formatMessageTime, formatRecordTime } from "../../shared/timeline-label";
import { flareServerNowMs } from "../../shared/server-clock";
import FlareScreen from "../layout/FlareScreen.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareSegmentedControl from "../general/FlareSegmentedControl.vue";
import FlareProgressBar from "../general/FlareProgressBar.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareCheckbox from "../form/FlareCheckbox.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";

interface Row {
  taskId: string;
  title: string;
  status: string;
  description?: string | null;
  creatorId: string;
  deadlineMs?: number | null;
  cancelledBy?: string | null;
  assigneeIds: readonly string[];
  assigneeCount: number;
  doneCount: number;
  done: readonly { userId: string }[];
  pending: readonly { userId: string }[];
  viewerAction: string;
  canManage: boolean;
}
const props = defineProps<{
  title: string;
  avatarUrl?: string;
  taskId?: string;
  viewerId: string;
  status: string;
  list?: { items: readonly Row[]; total: number; outstanding: number; overdue: number; available: boolean };
  people?: ReadonlyMap<string, { name: string; avatar?: string }>;
  loading?: boolean;
  writing?: boolean;
  error?: string;
  offline?: boolean;
  canCreate?: boolean;
}>();
const emit = defineEmits<{
  filter: [value: string];
  command: [taskId: string, action: "complete" | "reopen" | "cancel"];
  back: [];
  retry: [];
  create: [];
}>();
const { t, locale } = useFlareI18n();
const states = ["all", "open", "overdue", "done", "cancelled"];
const labels = computed(() => states.map(value => t("app.task." + value)));
const selected = ref<string>();
const detail = computed(() => props.list?.items.find(row => row.taskId === (props.taskId || selected.value)));
watch(() => [props.taskId, props.viewerId, props.status], () => { selected.value = undefined; });
const locked = computed(() => props.offline || props.writing || props.loading);
const name = (id: string) => props.people?.get(id)?.name || id;
const progress = (row: Row) => t("app.task.progress", { done: row.doneCount, total: row.assigneeCount });
function deadline(row: Row) {
  const ms = row.deadlineMs;
  if (!ms) return t("app.task.noDeadline");
  const today = new Date(flareServerNowMs());
  const date = new Date(ms);
  const day = (d: Date) => Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
  const offset = (day(date) - day(today)) / 86400000;
  if (Math.abs(offset) > 1) return formatRecordTime(ms, locale.value);
  return new Intl.RelativeTimeFormat(locale.value, { numeric: "auto" }).format(offset, "day") + " " + formatMessageTime(ms, locale.value);
}
function subtitle(row: Row) {
  if (row.cancelledBy) return t("app.task.cancelledBy", { name: name(row.cancelledBy) });
  return row.status === "done" ? t("app.task.finished") : deadline(row);
}
function toggle(row: Row) {
  if (!locked.value && (row.viewerAction === "complete" || row.viewerAction === "reopen")) emit("command", row.taskId, row.viewerAction);
}
function back() {
  if (selected.value) selected.value = undefined;
  else emit("back");
}
</script>

<template>
  <FlareScreen :title="t(detail || taskId ? 'app.task.detail' : 'app.task.mine')" back padded surface="canvas" @back="back">
    <template v-if="canCreate && !taskId && !detail" #actions>
      <FlareButton data-task-create appearance="text" :disabled="locked" @click="emit('create')">
        <FlareIcon name="add" size="sm" />{{ t("app.task.create") }}
      </FlareButton>
    </template>
    <FlareStatusBanner v-if="offline" :text="t('app.task.offline')" tone="warning" :action-text="t('connection.retry')" @action="emit('retry')" />
    <FlareStatusBanner v-if="error" :text="error" tone="danger" :action-text="t('common.retry')" @action="emit('retry')" />
    <FlareEmptyState v-if="!list?.available || (taskId && !detail)" :loading="loading || (!list && !error)"
      :title="offline ? t('state.offline') : t('pluginRuntime.unavailable')" />
    <section v-else-if="!detail" class="tasks">
      <div class="group">
        <FlareAvatar :avatar-url="avatarUrl" :name="title" :size="44" group />
        <div><strong>{{ title }}</strong>
          <p class="muted">{{ list.outstanding ? t("app.task.todo", {count: list.outstanding}) : t("app.task.noTodo") }}
            <template v-if="list.overdue"> · {{ t("app.task.late", {count: list.overdue}) }}</template>
          </p>
        </div>
      </div>
      <div class="tabs">
        <FlareSegmentedControl :options="labels" :model-value="states.indexOf(status)" :aria-label="t('app.task.status')"
          @change="index => emit('filter', states[index])" />
      </div>
      <h3>{{ t("app.task.result", { status: status === "all" ? t("app.task.assigned") : t("app.task." + status), count: list.items.length }) }}</h3>
      <div class="card">
        <div v-for="row in list.items" :key="row.taskId" class="row">
          <FlareIcon v-if="row.status === 'cancelled'" name="block" size="md" class="muted" />
          <FlareCheckbox v-else round :aria-label="row.title" :model-value="row.viewerAction === 'reopen'"
            :disabled="locked || row.viewerAction === 'readOnly'" @change="toggle(row)" />
          <button type="button" class="open" :data-task-open="row.taskId" @click="selected = row.taskId">
            <span class="line"><strong>{{ row.title }}</strong><span class="state" :data-status="row.status">{{ t("app.task." + row.status) }}</span></span>
            <span class="muted">{{ subtitle(row) }}</span>
            <span class="muted line">
              <span class="faces" aria-hidden="true">
                <FlareAvatar v-for="id in row.assigneeIds.slice(0, 3)" :key="id" :size="20" :name="name(id)" :avatar-url="people?.get(id)?.avatar" />
              </span>
              {{ progress(row) }}
              <span v-if="row.viewerAction === 'reopen' && row.status !== 'done'">{{ t("app.task.myDone") }}</span>
              <FlareIcon class="end" name="chevron-right" size="sm" />
            </span>
          </button>
        </div>
      </div>
      <FlareEmptyState v-if="!list.items.length" :title="status === 'all' ? t('app.task.noItems') : t('app.task.empty', {status: t('app.task.' + status)})"
        :action-text="status === 'all' ? undefined : t('app.task.showAll')" @action="emit('filter', 'all')" />
    </section>
    <section v-else class="tasks">
      <div class="card summary">
        <div class="line muted">
          <FlareAvatar :avatar-url="avatarUrl" :name="title" :size="28" group />{{ title }}
          <span class="state" :data-status="detail.status">{{ t("app.task." + detail.status) }}</span>
        </div>
        <h2>{{ detail.title }}</h2>
        <p v-if="detail.description" class="note">{{ detail.description }}</p>
        <div class="line muted">
          <span class="line" :data-status="detail.status === 'overdue' ? detail.status : undefined">
            <FlareIcon name="clock" size="sm" />{{ detail.deadlineMs ? t("app.task.deadline", { time: deadline(detail) ?? "" }) : deadline(detail) }}
          </span>
          <span class="end">{{ t("app.task.creator", { name: name(detail.creatorId) }) }}</span>
        </div>
      </div>
      <h3 class="line">{{ t("app.task.assignees") }}<span class="end">{{ progress(detail) }}</span></h3>
      <div class="card team">
        <FlareProgressBar :value="detail.doneCount / detail.assigneeCount" :label="progress(detail)" />
        <div v-for="person in [...detail.pending, ...detail.done]" :key="person.userId" class="line person">
          <FlareAvatar :size="30" :name="name(person.userId)" :avatar-url="people?.get(person.userId)?.avatar" />
          {{ person.userId === viewerId ? t("app.task.me", { name: name(person.userId) }) : name(person.userId) }}
          <span v-if="detail.done.includes(person)" class="end muted line" data-status="done"><FlareIcon name="success" size="sm" />{{ t("app.task.done") }}</span>
          <span v-else class="end muted">{{ t("app.task.pending") }}</span>
        </div>
      </div>
      <p v-if="detail.status === 'cancelled'" class="muted">{{ t("app.task.closed") }}</p>
      <p v-else-if="detail.viewerAction === 'reopen'" class="muted">{{ t(detail.status === "done" ? "app.task.finishedAll" : "app.task.waiting") }}</p>
      <FlareButton v-if="detail.canManage" variant="danger" appearance="text" block :label="t('app.task.cancel')" :disabled="locked"
        @click="emit('command', detail.taskId, 'cancel')" />
    </section>
    <template v-if="detail && (detail.viewerAction === 'complete' || detail.viewerAction === 'reopen')" #footer>
      <div class="action">
        <FlareButton data-task-command size="lg" block :loading="writing" :disabled="locked" :label="t('app.task.' + detail.viewerAction)" @click="toggle(detail)" />
      </div>
    </template>
  </FlareScreen>
</template>

<style scoped>
.tasks { padding: var(--flare-size-spacing-xs); overflow-wrap: anywhere; font-size: var(--flare-size-font-size-xl); }
.line, .group, .row { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
.group { gap: var(--flare-size-spacing-md); font-size: var(--flare-size-font-size-2xl); margin: var(--flare-size-spacing-xs) var(--flare-size-spacing-xs) var(--flare-size-spacing-lg); }
.tabs { overflow: auto; display: grid; }
.tasks p { margin: var(--flare-size-spacing-xs) 0 0; }
.muted, h3 { color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-md); }
h3 { margin: var(--flare-size-spacing-lg) var(--flare-size-spacing-xs) var(--flare-size-spacing-sm); }
h2 { font-size: var(--flare-size-font-size-4xl); margin: var(--flare-size-spacing-md) 0 var(--flare-size-spacing-sm); }
.card { border-radius: var(--flare-size-radius-2xl); background: var(--flare-color-bg-primary); padding-inline: var(--flare-size-spacing-lg); }
.row { gap: var(--flare-size-spacing-md); align-items: start; padding-top: var(--flare-size-spacing-2md); }
.row + .row, .person + .person { border-top: 1px solid var(--flare-color-border-secondary); }
.open { color: inherit; font: inherit; text-align: start; min-width: 0; flex: 1; display: grid; gap: var(--flare-size-spacing-2xs); border: 0; background: none; padding: 0 0 var(--flare-size-spacing-2md); cursor: pointer; }
.open:focus-visible { outline: 2px solid var(--flare-color-border-selected); }
.open:hover strong { color: var(--flare-color-primary-text); }
.end, .state { margin-inline-start: auto; font-weight: normal; }
.state { font-size: var(--flare-size-font-size-sm); font-weight: var(--flare-size-font-weight-medium); flex: none; color: var(--flare-color-text-secondary); }
.state::before { content: ""; display: inline-block; width: 6px; height: 6px; border-radius: 50%; background: currentColor; vertical-align: middle; margin-inline-end: var(--flare-size-spacing-xs); }
[data-status="overdue"] { color: var(--flare-color-error-text); }
[data-status="open"] { color: var(--flare-color-primary-text); }
[data-status="done"] { color: var(--flare-color-success-text); }
.faces { display: flex; padding-inline-start: var(--flare-size-spacing-xs); }
.faces > * { margin-inline-start: calc(-1 * var(--flare-size-spacing-xs)); outline: 1px solid var(--flare-color-bg-primary); }
.summary { padding-block: var(--flare-size-spacing-lg); }
.summary .note { white-space: pre-wrap; line-height: 1.65; }
.summary > .line:last-child { margin-top: var(--flare-size-spacing-lg); }
.team { padding-top: var(--flare-size-spacing-2md); }
.person { min-height: 54px; }
.action { padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-lg); }
</style>
