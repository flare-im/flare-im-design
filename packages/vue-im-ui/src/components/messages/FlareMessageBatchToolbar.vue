<script setup lang="ts">
import { computed, getCurrentInstance, ref, watch } from "vue";
import type { FlareIconName } from "../../shared/icons";
import {
  messageBatchActionIds,
  messageBatchActions,
  messageBatchActionsAvailable,
  messageBatchUnforwardableCount,
  type MessageBatchAction,
  type MessageBatchCapabilities,
} from "../../shared/contracts/message-batch";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlareContextualLayer } from "../../shared/useContextualLayer";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";

const props = withDefaults(defineProps<{
  selectedIds: string[];
  total: number;
  capabilities: MessageBatchCapabilities;
  unforwardableIds?: string[];
  busy?: boolean;
  floating?: boolean;
  /** The conversation header slot. A standalone toolbar keeps both rows together. */
  headerTarget?: HTMLElement | null;
  reviewSummary?: (id: string) => string;
}>(), { unforwardableIds: () => [] });
const emit = defineEmits<{
  action: [value: { action: MessageBatchAction; ids: string[] }];
  selectAll: [];
  clearSelection: [];
  remove: [id: string];
  exit: [];
}>();

const { t } = useFlareI18n();
const instance = getCurrentInstance();
const root = ref<HTMLElement | null>(null);
const header = ref<HTMLElement | null>(null);
const reviewing = ref(false);
const count = computed(() => props.selectedIds.length);
const heading = computed(() => count.value ? t("batch.selected", { count: count.value }) : t("batch.empty"));
const canReview = computed(() => count.value > 0 && !!props.reviewSummary);
const all = computed(() => count.value > 0 && count.value === props.total);
const available = computed(() =>
  messageBatchActionsAvailable(props.selectedIds, props.capabilities, props.busy, props.unforwardableIds),
);
const excluded = computed(() => messageBatchUnforwardableCount(props.selectedIds, props.unforwardableIds));
const visibleActions = computed(() => messageBatchActions.filter(action => props.capabilities?.[action]));
const icons: Record<MessageBatchAction, FlareIconName> = {
  forwardEach: "forward",
  forwardMerged: "merge-forward",
  pin: "pin",
  pinSelf: "pin-self",
  delete: "delete",
};

function actionIds(action: MessageBatchAction) {
  return messageBatchActionIds(action, props.selectedIds, props.unforwardableIds);
}

function description(action: MessageBatchAction) {
  if (props.busy) return t("batch.busy");
  if (available.value.includes(action)) {
    const total = t("forward.totalMessages", { count: actionIds(action).length });
    return action === "delete" ? t("messageMenu.deleteSelf") + " · " + total : total;
  }
  if (action === "forwardMerged") return t("batch.mergeHint");
  if (action === "forwardEach") return t("batch.forwardHint");
  return t("batch.empty");
}

function clear() {
  reviewing.value = false;
  emit("clearSelection");
}

watch(canReview, enabled => { if (!enabled) reviewing.value = false; });
useFlareContextualLayer({
  active: () => Boolean(instance?.vnode.props?.onExit),
  root,
  focusRoot: header,
  dismissible: () => !props.busy,
  onDismiss: () => emit("exit"),
  onSelectAll: () => { if (props.total) emit("selectAll"); },
});
</script>

<template>
  <div ref="root" class="flare-batch-toolbar" :class="{ 'flare-batch-toolbar--floating': floating }">
    <Teleport :to="headerTarget || 'body'" :disabled="!headerTarget">
      <div ref="header" class="flare-batch-header" role="group" :aria-label="t('batch.empty')">
        <FlareButton
          variant="text" :disabled="busy" :aria-label="t('batch.exit')" aria-keyshortcuts="Escape"
          @click="emit('exit')"
        >{{ t("common.cancel") }}</FlareButton>
        <FlareButton
          v-if="canReview" class="flare-batch-toolbar__count" variant="text" wrap
          :disabled="busy" aria-haspopup="dialog" :aria-description="t('batch.review')"
          @click="reviewing = true"
        >
          <span aria-live="polite" aria-atomic="true">{{ heading }}</span>
          <FlareIcon name="chevron-down" :size="15" />
        </FlareButton>
        <span v-else class="flare-batch-toolbar__count" role="status">{{ heading }}</span>
        <FlareButton
          variant="text" :disabled="busy || total === 0" :aria-label="t(all ? 'batch.clear' : 'batch.selectAll')"
          @click="all ? clear() : emit('selectAll')"
        >{{ t(all ? "batch.reset" : "batch.selectAll") }}</FlareButton>
      </div>
    </Teleport>
    <div v-if="excluded" role="status" class="flare-batch-toolbar__hint">
      {{ t("batch.unforwardable", { count: excluded }) }}
    </div>
    <div class="flare-batch-toolbar__actions" role="toolbar" :aria-label="t('batch.title')">
      <FlareButton
        v-for="action in visibleActions" :key="action" variant="text" wrap
        class="flare-batch-btn" :class="{ 'flare-batch-btn--danger': action === 'delete' }"
        :aria-label="t(`batch.${action}`)" :aria-description="description(action)" :title="description(action)"
        :disabled="!available.includes(action)"
        @click="emit('action', { action, ids: actionIds(action) })"
      >
        <span class="flare-batch-btn__content">
          <FlareIcon :name="icons[action]" :size="22" />
          <span>{{ t(`batch.${action}`) }}</span>
        </span>
      </FlareButton>
    </div>
    <FlareBottomSheet v-if="reviewSummary" :open="reviewing" :title="heading" show-close @close="reviewing = false">
      <div class="flare-batch-review">
        <FlareButton
          v-for="id in selectedIds" :key="id" variant="quiet" block wrap
          class="flare-batch-review__row" :disabled="busy"
          :aria-label="t('batch.remove') + ' · ' + reviewSummary(id) + (unforwardableIds.includes(id) ? ' · ' + t('batch.excluded') : '')"
          @click="emit('remove', id)"
        >
          <span>{{ reviewSummary(id) }}<small v-if="unforwardableIds.includes(id)"> · {{ t("batch.excluded") }}</small></span>
          <FlareIcon name="close" :size="18" />
        </FlareButton>
      </div>
      <FlareButton variant="secondary" block :disabled="busy" :aria-label="t('batch.clear')" @click="clear">
        {{ t("batch.clear") }}
      </FlareButton>
    </FlareBottomSheet>
  </div>
</template>

<style scoped>
.flare-batch-header, .flare-batch-toolbar {
  flex: none;
  color: var(--flare-batch-label);
  background: var(--flare-batch-surface);
  font-variant-numeric: tabular-nums;
  box-sizing: border-box;
}
.flare-batch-header {
  display: grid;
  grid-template-columns: 1fr minmax(0, auto) 1fr;
  align-items: center;
  min-height: 55px;
  padding: 3px 10px;
  border-bottom: 1px solid var(--flare-color-border-primary);
}
.flare-batch-header .flare-button {
  min-width: 48px;
  min-height: 48px;
  height: auto;
  padding: 0 8px;
  color: inherit;
  font-size: 1rem;
  font-weight: 400;
}
.flare-batch-header > :first-child { justify-self: start; }
.flare-batch-header > :last-child { justify-self: end; color: var(--flare-batch-focus); }
.flare-batch-header .flare-batch-toolbar__count {
  justify-self: center;
  text-align: center;
  font-size: 1.0625rem;
  font-weight: 600;
  line-height: 1.3;
}
.flare-batch-toolbar__count .flare-icon { margin-inline-start: 4px; color: var(--flare-batch-off); }
.flare-batch-toolbar {
  container: batch / inline-size;
  border-top: 1px solid var(--flare-color-border-primary);
  padding-bottom: env(safe-area-inset-bottom, 0px);
}
.flare-batch-toolbar--floating { position: absolute; inset: auto 16px 16px; z-index: 6; box-shadow: var(--flare-shadow-md); }
.flare-batch-toolbar__actions {
  display: grid;
  grid-auto-flow: column;
  grid-auto-columns: minmax(0, 1fr);
  max-width: 620px;
  box-sizing: border-box;
  margin-inline: auto;
  padding: 3px 8px;
}
.flare-batch-toolbar .flare-batch-btn {
  min-height: 56px;
  padding: 5px 2px;
  border-radius: 10px;
  font-size: .875rem;
  font-weight: 500;
  color: var(--flare-batch-label);
}
.flare-batch-btn__content { display: flex; align-items: center; flex-direction: column; gap: 3px; line-height: 1.28; }
.flare-batch-btn .flare-icon { color: var(--flare-batch-focus); }
.flare-batch-toolbar .flare-batch-btn--danger, .flare-batch-btn--danger .flare-icon { color: var(--flare-batch-danger); }
.flare-batch-toolbar .flare-batch-btn:disabled { color: var(--flare-batch-off); opacity: 1; font-weight: 400; }
.flare-batch-btn:disabled .flare-icon { color: inherit; opacity: .58; }
.flare-batch-toolbar__hint { text-align: center; color: var(--flare-batch-off); font-size: .8125rem; padding: 6px 12px 0; }
.flare-batch-review { max-height: 42dvh; overflow: auto; margin-block-end: 10px; }
.flare-batch-review .flare-batch-review__row { min-height: 48px; text-align: start; color: var(--flare-batch-label); }
.flare-batch-review__row :deep(.flare-button__label) { display: flex; align-items: center; justify-content: space-between; width: 100%; gap: 8px; }
.flare-batch-review__row small { color: var(--flare-batch-off); }
@container batch (min-width: 38rem) {
  .flare-batch-toolbar__actions { padding-block: 4px; }
  .flare-batch-toolbar .flare-batch-btn { min-height: 48px; font-size: .9375rem; }
  .flare-batch-btn__content { flex-direction: row; gap: 8px; }
}
</style>
