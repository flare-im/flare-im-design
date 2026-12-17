<script setup lang="ts">
import { ref } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import { formatRecordTime } from "../../shared/timeline-label";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import TaskRecipients from "./TaskRecipients.vue";
import type { FlareTaskPeople, FlareTaskRow } from "./task-page";

const props = defineProps<{ detail: FlareTaskRow; title: string; people?: FlareTaskPeople }>();
const { t, locale } = useFlareI18n();
const expanded = ref<number | undefined>(props.detail.history[0]?.version);
const name = (id: string) => props.people?.get(id)?.name || id;
const label = (field: string) => t("app.task." + (field === "deadlineMs" ? "due" : field === "assigneeIds" ? "assignees" : field));
function value(field: string, text?: string | null) {
  if (!text) return t("app.task.unspecified");
  if (field === "assigneeIds") return name(text);
  if (field === "deadlineMs") return formatRecordTime(Number(text), locale.value);
  return text;
}
</script>

<template>
  <section>
    <small>{{ title }} · {{ t("app.task.historyCount", { count: detail.historyCount }) }}</small>
    <h2>{{ detail.title }}</h2>
    <FlareEmptyState v-if="!detail.history.length" :title="t('app.task.historyEmpty')" />
    <article v-for="(revision, index) in detail.history" :key="revision.version">
      <button type="button" :aria-expanded="expanded === revision.version" @click="expanded = expanded === revision.version ? undefined : revision.version">
        <FlareAvatar :size="36" :name="name(revision.actorId)" :avatar-url="people?.get(revision.actorId)?.avatar" />
        <span class="summary">
          <strong>{{ t("app.task.actor", { name: name(revision.actorId) }) }}</strong>
          <small>{{ formatRecordTime(revision.atMs, locale) }}<template v-if="!index"> · {{ t("app.task.latest") }}</template></small>
          <small v-if="expanded !== revision.version">{{ revision.changes.map(change => label(change.field)).join(" · ") }}</small>
        </span>
        <FlareIcon :name="expanded === revision.version ? 'chevron-down' : 'chevron-right'" size="sm" />
      </button>
      <template v-if="expanded === revision.version">
        <div v-for="change in revision.changes" :key="change.field" class="change">
          <strong>{{ label(change.field) }}</strong>
          <template v-if="change.added.length || change.removed.length">
            <p v-for="item in change.added" :key="'+' + item"><b>{{ t("app.task.added") }}</b>{{ value(change.field, item) }}</p>
            <p v-for="item in change.removed" :key="'-' + item" class="old"><b>{{ t("app.task.removed") }}</b>{{ value(change.field, item) }}</p>
          </template>
          <template v-else>
            <p class="old"><b>{{ t("app.task.before") }}</b>{{ value(change.field, change.before) }}</p>
            <p><b>{{ t("app.task.after") }}</b>{{ value(change.field, change.after) }}</p>
          </template>
        </div>
        <TaskRecipients v-if="revision.recipients.length" :recipients="revision.recipients" :people="people" />
      </template>
    </article>
  </section>
</template>
<style scoped>
section { overflow-wrap: anywhere; max-width: 620px; margin: auto; font-size: var(--flare-size-font-size-xl); }
h2 { font-size: var(--flare-size-font-size-4xl); margin: var(--flare-size-spacing-xs) 0 var(--flare-size-spacing-lg); }
small { display: block; margin-top: var(--flare-size-spacing-xs); }
article { background: var(--flare-color-bg-primary); border-radius: var(--flare-size-radius-2xl); padding-inline: var(--flare-size-spacing-lg); margin-bottom: var(--flare-size-spacing-md); }
button { font: inherit; color: inherit; background: none; display: flex; gap: var(--flare-size-spacing-md); align-items: center; width: 100%; text-align: start; border: 0; cursor: pointer; padding: var(--flare-size-spacing-lg) 0; }
.summary { flex: 1; min-width: 0; }
.change, .change + button { border-top: 1px solid var(--flare-color-border-secondary); }
.change { padding-block: var(--flare-size-spacing-md); }
p { display: flex; gap: var(--flare-size-spacing-md); margin: var(--flare-size-spacing-sm) 0 0; white-space: pre-wrap; }
b { min-width: 36px; font-size: var(--flare-size-font-size-md); }
b { color: var(--flare-color-primary-text); }
.old, .old b, small { color: var(--flare-color-text-secondary); }
</style>
