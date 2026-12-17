<script setup lang="ts">
import { computed } from "vue";
import { CalendarOutline } from "../../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import type { FlareContentElem } from "../../../shared/contracts/message";
import { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import { readString } from "../../../utils/contentData";
import FlareBusinessDetailBlock from "../FlareBusinessDetailBlock.vue";
import {
  businessPayload,
  businessRows,
  businessStatus,
  businessSubtitle,
  businessTitle,
  statusTone,
} from "../../../utils/businessMessage";

const props = defineProps<{
  content: FlareContentElem;
  isSelf: boolean;
}>();

const { t } = useFlareI18n();
const payload = computed(() => businessPayload(props.content, "schedule"));
const title = computed(() => businessTitle(payload.value, t("business.schedule")));
const subtitle = computed(() => readString(payload.value, "timeRange") || businessSubtitle(payload.value));
const status = computed(() => businessStatus(payload.value));
const rows = computed(() =>
  businessRows(payload.value, {
    owner: t("business.owner"),
    dueTime: t("business.dueTime"),
    location: t("business.location"),
    participants: t("business.participants"),
  }),
);
</script>

<template>
  <div class="business-message-view business-message-view--schedule">
    <header class="business-message-view__reference">
      <div class="business-message-view__reference-heading">
        <n-icon size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="CalendarOutline" />
        <span>{{ t("business.schedule") }}</span>
        <small :class="status ? `business-message-view__status--${statusTone(status)}` : undefined">
          {{ status || t("business.voteReadOnly") }}
        </small>
      </div>
      <strong class="business-message-view__title">{{ title }}</strong>
      <p v-if="subtitle" class="business-message-view__reference-body">{{ subtitle }}</p>
    </header>
    <FlareBusinessDetailBlock
      :rows="rows"
      :collapsible="rows.length > 2"
    />
  </div>
</template>
