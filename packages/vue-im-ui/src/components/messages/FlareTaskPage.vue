<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref, watch } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import { formatMessageTime, formatRecordTime } from "../../shared/timeline-label";
import { flareServerNowMs } from "../../shared/server-clock";
import { flareLayout } from "../../design-system/theme/layout-tokens";
import FlareScreen from "../layout/FlareScreen.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareSegmentedControl from "../general/FlareSegmentedControl.vue";
import FlareProgressBar from "../general/FlareProgressBar.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareCheckbox from "../form/FlareCheckbox.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";

import TaskFiles from "./TaskFiles.vue";
import TaskHistory from "./TaskHistory.vue";
import {
  FLARE_TASK_SPLIT_MIN_HEIGHT,
  FLARE_TASK_SPLIT_MIN_WIDTH,
  canFlareTaskSplit,
  resolveFlareTaskLayout,
  type FlareTaskAttachment,
  type FlareTaskLayoutState,
  type FlareTaskRow as Row,
  type FlareTaskUpdate,
} from "./task-page";
const props = withDefaults(defineProps<{
  title: string;
  avatarUrl?: string;
  taskId?: string;
  viewerId: string;
  status: string;
  focused?: Row;
  readAttachment?: (taskId: string, file: FlareTaskAttachment) => Promise<Blob>;
  list?: { updates: FlareTaskUpdate[]; items: readonly Row[]; total: number; outstanding: number; overdue: number; available: boolean };
  people?: ReadonlyMap<string, { name: string; avatar?: string }>;
  loading?: boolean;
  writing?: boolean;
  error?: string;
  offline?: boolean;
  canCreate?: boolean;
  drawer?: boolean;
}>(), {
  drawer: false,
});
const emit = defineEmits<{
  filter: [value: string];
  command: [taskId: string, action: "complete" | "reopen" | "cancel"];
  back: [];
  retry: [];
  create: [];
  select: [id: string | undefined];
  edit: [id: string];
  layoutChange: [layout: FlareTaskLayoutState];
}>();
const { t, locale } = useFlareI18n();
const states = ["all", "open", "overdue", "done", "cancelled"];
const labels = computed(() => states.map(value => t("app.task." + value)));
const selected = ref(props.taskId);
const history = ref(false);
function readViewportSize(): { width: number; height: number } {
  if (typeof window === "undefined") {
    return { width: FLARE_TASK_SPLIT_MIN_WIDTH + flareLayout.touchTarget, height: FLARE_TASK_SPLIT_MIN_HEIGHT };
  }
  return {
    width: window.innerWidth || document.documentElement?.clientWidth || 0,
    height: window.innerHeight || document.documentElement?.clientHeight || 0,
  };
}
const viewport = reactive(readViewportSize());
function syncViewport() {
  const next = readViewportSize();
  viewport.width = next.width;
  viewport.height = next.height;
}
onMounted(() => {
  syncViewport();
  window.addEventListener("resize", syncViewport, { passive: true });
  window.addEventListener("orientationchange", syncViewport);
});
onBeforeUnmount(() => {
  window.removeEventListener("resize", syncViewport);
  window.removeEventListener("orientationchange", syncViewport);
});
const isDrawer = computed(() => props.drawer);
const canSplit = computed(() => canFlareTaskSplit(viewport.width, viewport.height));
const layout = computed<FlareTaskLayoutState>(() => resolveFlareTaskLayout({
  taskId: props.taskId,
  selectedTaskId: selected.value,
  canSplit: isDrawer.value ? canSplit.value : true,
}));
watch(layout, value => emit("layoutChange", value), { immediate: true, flush: "sync" });
const showRail = computed(() => Boolean(props.list) && (!isDrawer.value || !props.taskId));
const showUpdates = computed(() => !isDrawer.value && Boolean(props.list?.updates.length));
const showPlaceholder = computed(() => !isDrawer.value || Boolean(selected.value));
const detail = computed(() => props.focused?.taskId === selected.value && props.focused
  ? props.focused : props.list?.items.find(row => row.taskId === selected.value));
watch([() => props.taskId, () => props.viewerId], () => { selected.value = props.taskId; history.value = false; });
watch(() => props.status, () => { if (!props.taskId) select(undefined); });
function select(id: string | undefined, changes = false) {
  selected.value = id;
  history.value = changes;
  emit("select", id);
}
const locked = computed(() => props.offline || props.writing || props.loading);
const name = (id: string) => props.people?.get(id)?.name || id;
function updateText(kind: string) {
  switch (kind) {
    case "remove": return t("app.task.updateRemove");
    case "add": return t("app.task.updateAdd");
    case "dueSoon": return t("app.task.updateDueSoon");
    default: return t("app.task.updateKeep");
  }
}
function opensRevision(notice: FlareTaskUpdate) {
  return notice.kind === "keep" || (notice.kind === "add" && notice.version > 1);
}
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
  if (history.value) history.value = false;
  else if (selected.value && selected.value !== props.taskId) select(undefined);
  else emit("back");
}
</script>

<template>
  <FlareScreen
    class="task-page"
    :data-task-layout="layout"
    :data-task-mode="isDrawer ? 'drawer' : 'page'"
    :title="t(history ? 'app.task.history' : selected ? 'app.task.detail' : 'app.task.mine')"
    back
    padded
    surface="canvas"
    @back="back"
  >
    <template v-if="!history" #actions>
      <FlareButton v-if="detail?.canManage" data-task-edit appearance="text" :disabled="locked" :label="t('app.task.edit')" @click="emit('edit', detail.taskId)" />
      <FlareButton v-if="canCreate && !detail" data-task-create appearance="text" :disabled="locked" @click="emit('create')">
        <FlareIcon name="add" size="sm" />{{ t("app.task.create") }}
      </FlareButton>
    </template>
    <FlareStatusBanner v-if="offline" :text="t('app.task.offline')" tone="warning" :action-text="t('connection.retry')" @action="emit('retry')" />
    <FlareStatusBanner v-if="error" :text="error" tone="danger" :action-text="t('common.retry')" @action="emit('retry')" />
    <FlareEmptyState v-if="!list?.available && !detail" :loading="loading || (!list && !error)"
      :title="offline ? t('state.offline') : t('pluginRuntime.unavailable')" />
    <TaskHistory v-else-if="!isDrawer && history && detail" :title="title" :detail="detail" :people="people" />
    <div v-else class="columns" :class="{ selected: Boolean(selected), 'is-split': isDrawer && layout === 'split' }">
      <section v-if="showRail && list" class="tasks rail">
        <div class="group">
          <FlareAvatar :avatar-url="avatarUrl" :name="title" :size="44" group />
          <div><strong>{{ title }}</strong>
            <p class="muted">{{ list.outstanding ? t("app.task.todo", {count: list.outstanding}) : t("app.task.noTodo") }}
              <template v-if="list.overdue"> · {{ t("app.task.late", {count: list.overdue}) }}</template>
            </p>
          </div>
        </div>
        <template v-if="showUpdates">
          <h3>{{ t("app.task.recentUpdates") }}</h3>
          <FlareStatusBanner v-for="notice in list.updates" :key="notice.taskId + '/' + notice.version + '/' + notice.kind"
            :text="updateText(notice.kind)"
            :action-text="notice.kind === 'remove' ? undefined : t(opensRevision(notice) ? 'app.task.readUpdate' : 'app.task.detail')"
            @action="select(notice.taskId, opensRevision(notice))" />
        </template>
        <div class="tabs">
          <FlareSegmentedControl :options="labels" :model-value="states.indexOf(status)" :aria-label="t('app.task.status')"
            @change="index => emit('filter', states[index])" />
        </div>
        <h3>{{ t("app.task.result", { status: status === "all" ? t("app.task.assigned") : t("app.task." + status), count: list.items.length }) }}</h3>
        <div v-if="list.items.length" class="card">
          <div v-for="row in list.items" :key="row.taskId" class="row" :class="{ active: row.taskId === selected }">
            <FlareIcon v-if="row.status === 'cancelled'" name="block" size="md" class="muted" />
            <FlareCheckbox v-else round :aria-label="row.title" :model-value="row.viewerAction === 'reopen'"
              :disabled="locked || row.viewerAction === 'readOnly'" @change="toggle(row)" />
            <button type="button" class="open" :data-task-open="row.taskId" :aria-current="row.taskId === selected ? 'true' : undefined" @click="select(row.taskId)">
              <span class="line"><strong>{{ row.title }}</strong><span class="state" :data-status="row.status">{{ t("app.task." + row.status) }}</span></span>
              <span class="muted line">{{ subtitle(row) }}<template v-if="row.attachments.length">
                <FlareIcon name="attachment" size="sm" /> {{ row.attachments.length }}</template></span>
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
        <FlareEmptyState v-else :title="status === 'all' ? t('app.task.noItems') : t('app.task.empty', {status: t('app.task.' + status)})"
          :action-text="status === 'all' ? undefined : t('app.task.showAll')" @action="emit('filter', 'all')" />
      </section>
      <section v-if="isDrawer && history && detail" :key="`history:${detail.taskId}`" class="tasks selected-detail">
        <TaskHistory :title="title" :detail="detail" :people="people" />
      </section>
      <section v-else-if="detail" :key="detail.taskId" class="tasks selected-detail">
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
          <button type="button" class="history line" data-task-history @click="history = true">
            <FlareIcon name="clock" size="sm" /> {{ t("app.task.history") }}
            <span class="end muted">{{ detail.historyCount ? t("app.task.historyCount", { count: detail.historyCount }) : t("app.task.historyNone") }}</span>
            <FlareIcon name="chevron-right" size="sm" />
          </button>
        </div>
        <TaskFiles :files="detail.attachments" :read="readAttachment && (file => readAttachment!(detail!.taskId, file))" :disabled="offline" />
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
      <FlareEmptyState v-else-if="showPlaceholder" class="placeholder" :loading="loading"
        :title="selected ? t('pluginRuntime.unavailable') : t('app.task.emptyDetail')" />
    </div>
    <template v-if="!history && detail && (detail.viewerAction === 'complete' || detail.viewerAction === 'reopen')" #footer>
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
.card { border-radius: var(--flare-size-radius-2xl); background: var(--flare-color-bg-primary); padding-inline: var(--flare-size-spacing-lg); overflow: hidden; }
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
.faces > * { margin-inline-start: calc(-1 * var(--flare-size-spacing-xs)); box-shadow: 0 0 0 1px var(--flare-color-bg-primary); }
.summary { padding-block: var(--flare-size-spacing-lg); }
.summary .note { white-space: pre-wrap; line-height: 1.65; }
.summary > .line:not(:first-child) { margin-top: var(--flare-size-spacing-lg); }
.team { padding-top: var(--flare-size-spacing-2md); }
.person { min-height: 54px; }
.action { padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-lg); }
.task-page { container-type: inline-size; }
.history { width: 100%; border: 0; background: none; font: inherit; color: inherit; padding: var(--flare-size-spacing-md) 0 0; cursor: pointer; border-top: 1px solid var(--flare-color-border-secondary); }
.selected .rail, .columns:not(.selected) .placeholder { display: none; }
@container (min-width: 730px) {
  .task-page[data-task-mode="page"] .columns { display: grid; grid-template-columns: minmax(340px, 42%) minmax(0, 1fr); gap: var(--flare-size-spacing-xl); height: 100%; }
  .task-page[data-task-mode="page"] .selected .rail,
  .task-page[data-task-mode="page"] .columns:not(.selected) .placeholder { display: block; }
  .task-page[data-task-mode="page"] .tasks { overflow: auto; }
  .task-page[data-task-mode="page"] .active { background: var(--flare-color-bg-selected); margin-inline: calc(-1 * var(--flare-size-spacing-lg)); padding-inline: var(--flare-size-spacing-lg); }
  .task-page[data-task-mode="page"] .active strong { color: var(--flare-color-primary-text); }
  .task-page[data-task-mode="page"] .action { width: 56%; margin-inline-start: auto; }
}
@container (min-width: 740px) {
  .task-page[data-task-mode="drawer"][data-task-layout="split"] :deep(.flare-screen__body) { display: flex; flex-direction: column; overflow: hidden; }
  .task-page[data-task-mode="drawer"][data-task-layout="split"] :deep(.flare-screen__body) > :not(.columns) { flex: none; }
  .task-page[data-task-mode="drawer"] .columns.is-split { flex: 1; min-height: 0; display: grid; grid-template-columns: minmax(312px, 42%) minmax(0, 1fr); gap: var(--flare-size-spacing-xl); }
  .task-page[data-task-mode="drawer"] .columns.is-split .rail { display: block; }
  .task-page[data-task-mode="drawer"] .columns.is-split .tasks { min-height: 0; overflow-y: auto; }
  .task-page[data-task-mode="drawer"] .columns.is-split .active { background: var(--flare-color-bg-selected); margin-inline: calc(-1 * var(--flare-size-spacing-lg)); padding-inline: var(--flare-size-spacing-lg); border-radius: var(--flare-size-radius-md); }
  .task-page[data-task-mode="drawer"] .columns.is-split .active strong { color: var(--flare-color-primary-text); }
  .task-page[data-task-mode="drawer"][data-task-layout="split"] .action { width: 56%; margin-inline-start: auto; }
}
</style>
