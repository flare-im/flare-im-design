<script setup lang="ts">
import { ref } from "vue";
import { useFlareI18n } from "../../shared/i18n";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareIcon from "../general/FlareIcon.vue";
import type { FlareTaskPeople, FlareTaskRecipient } from "./task-page";

defineProps<{ recipients: FlareTaskRecipient[]; people?: FlareTaskPeople; editing?: boolean }>();
const { t } = useFlareI18n();
const open = ref(false);
</script>
<template>
  <button type="button" class="scope" :disabled="!recipients.length" @click="open = true">
    <FlareIcon name="notification" size="sm" /> {{ t(editing ? "app.task.notify" : "app.task.recipients") }}
    <span class="count">{{ recipients.length ? t("app.task.people", { count: recipients.length }) : t("app.task.noNotify") }}</span>
    <FlareIcon v-if="recipients.length" name="chevron-right" size="sm" />
  </button>
  <FlareBottomSheet v-if="open" open :title="t('app.task.recipients')" show-close @close="open = false">
    <div class="people">
      <div v-for="person in recipients" :key="person.userId" class="target">
        <FlareAvatar :name="people?.get(person.userId)?.name || person.userId" :avatar-url="people?.get(person.userId)?.avatar" :size="36" />
        <div><strong>{{ people?.get(person.userId)?.name || person.userId }}</strong>
          · {{ t("app.task." + person.kind) }}
          <small>{{ t("app.task." + person.kind + "Hint") }}</small>
        </div>
      </div>
    </div>
  </FlareBottomSheet>
</template>
<style scoped>
.scope, .target { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); padding: var(--flare-size-spacing-md) 0; }
.scope { width: 100%; text-align: start; background: none; font: inherit; color: var(--flare-color-primary-text); border: 0; cursor: pointer; }
.count, small { display: block; color: var(--flare-color-text-secondary); }
.count { margin-inline-start: auto; }
.people { padding-inline: var(--flare-size-spacing-lg); }
.target { overflow-wrap: anywhere; }
.target + .target { border-top: 1px solid var(--flare-color-border-secondary); }
</style>
