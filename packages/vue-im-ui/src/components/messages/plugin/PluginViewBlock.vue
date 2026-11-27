<script setup lang="ts">
// One block of a FlarePluginView body, drawn from the view's context (usePluginView).
import { toRefs } from "vue";
import FlareAdminSection from "../../data/FlareAdminSection.vue";
import FlareButton from "../../general/FlareButton.vue";
import PluginChoicesBlock from "./PluginChoicesBlock.vue";
import PluginEntriesBlock from "./PluginEntriesBlock.vue";
import PluginPeopleBlock from "./PluginPeopleBlock.vue";
import PluginProtectedMediaBlock from "./PluginProtectedMediaBlock.vue";
import PluginRowsBlock from "./PluginRowsBlock.vue";
import PluginSimpleBlock from "./PluginSimpleBlock.vue";
import PluginTextBlock from "./PluginTextBlock.vue";
import PluginTimeBlock from "./PluginTimeBlock.vue";
import PluginBannerBlock from "./blocks/PluginBannerBlock.vue";
import PluginChartBlock from "./blocks/PluginChartBlock.vue";
import PluginHeroBlock from "./blocks/PluginHeroBlock.vue";
import PluginImageBlock from "./blocks/PluginImageBlock.vue";
import PluginQrBlock from "./blocks/PluginQrBlock.vue";
import PluginSectionBlock from "./blocks/PluginSectionBlock.vue";
import PluginStatsBlock from "./blocks/PluginStatsBlock.vue";
import PluginStepsBlock from "./blocks/PluginStepsBlock.vue";
import PluginTimelineBlock from "./blocks/PluginTimelineBlock.vue";
import { flarePluginDateTime } from "../../../shared/contracts/plugin-ui";
import type {
  FlarePluginBlock,
  FlarePluginChoicesBlock,
  FlarePluginProtectedItem,
  FlarePluginProtectedMediaBlock,
  FlarePluginRow,
  FlarePluginRowsBlock,
} from "../../../shared/contracts/plugin-ui";
import { usePluginViewContext } from "./usePluginView";

defineProps<{ block: FlarePluginBlock; index: number }>();
const ctx = usePluginViewContext();
const {
  actionsInRows,
  adminClamp,
  adminLayout,
  canRefreshQr,
  cappedOptions,
  choicesInteractive,
  createAction,
  drafts,
  emit,
  firstRowsIndex,
  footerActions,
  formatContext,
  instance,
  loadRowsMore,
  locked,
  openRow,
  pick,
  readProtected,
  refreshQr,
  rowAction,
  rowInFlight,
  run,
  runOwned,
  runPageAction,
  sectionCollapsed,
  shownBlock,
  shownRows,
  shownSelection,
  strings,
  submitChoices,
  submitEnabled,
  toggleSection,
  userOf,
} = ctx;
const {
  viewerId,
  busyActionId,
  notePresentation,
  presentation,
  rowsLayout,
  formatTime,
  labelRows,
  protectedMedia,
  resolveImage,
} = toRefs(ctx.props);
</script>

<template>
  <PluginTextBlock
    v-if="block.kind === 'text'"
    :block="block"
    data-block="text"
  />
  <PluginChoicesBlock
    v-else-if="block.kind === 'choices'"
    :block="block"
    :selected="shownSelection(block, index)"
    :interactive="choicesInteractive(block, index)"
    :submit-enabled="submitEnabled(block, index)"
    :submit-loading="
      Boolean(block.action) && busyActionId === block.action?.id
    "
    :capped="cappedOptions(block, index)"
    data-block="choices"
    @pick="(option: number) => pick(block as FlarePluginChoicesBlock, index, option)"
    @submit="submitChoices(block as FlarePluginChoicesBlock, index, drafts.get(index) ?? [])"
  />
  <PluginEntriesBlock
    v-else-if="block.kind === 'entries'"
    :block="block"
    :user-of="userOf"
    :viewer-id="viewerId"
    :show-all="Boolean(instance?.vnode.props?.onOpenDetail)"
    :time-text="formatTime ?? ((ms: number) => flarePluginDateTime(ms, formatContext.nowMs, strings))"
    data-block="entries"
    @see-all="emit('openDetail')"
  />
  <PluginPeopleBlock
    v-else-if="block.kind === 'people'"
    :block="block"
    :user-of="userOf"
    data-block="people"
  />
  <PluginTimeBlock
    v-else-if="block.kind === 'time'"
    :block="block"
    :strings="strings"
    :format-time="formatTime"
    data-block="time"
  />
  <!-- Host business presenters keep the same form, confirmation and action pipeline. -->
  <div v-else-if="block.kind === 'rows'" class="flare-plugin-view__rows">
    <slot
      name="rows"
      :block="block"
      :shown-block="shownRows(block)"
      :strings="strings"
      :format-time="formatTime"
      :busy="locked"
      :busy-action-id="busyActionId"
      :busy-row="rowInFlight"
      :run="rowAction"
      :actions="
        actionsInRows && index === firstRowsIndex ? footerActions : []
      "
      :run-action="runPageAction"
      :help="adminLayout.help"
      :notices="adminLayout.notices"
      :open-row="openRow"
      :load-more="(cursor: string) => loadRowsMore(cursor, block as FlarePluginRowsBlock)"
    >
      <PluginRowsBlock
        :block="shownRows(block)"
        :label-rows="labelRows"
        :strings="strings"
        :format-time="formatTime"
        :busy="locked"
        :busy-action-id="busyActionId"
        :busy-row="rowInFlight"
        :layout="rowsLayout"
        data-block="rows"
        @row-action="rowAction"
        @open-row="
          (row: FlarePluginRow) =>
            emit('openDetail', { key: row.key, input: row.detailInput })
        "
        @load-more="
          (cursor: string) => emit('loadMore', cursor, (block as FlarePluginRowsBlock).source)
        "
      />
    </slot>
    <!-- R8: an empty data block offers the page's create action under its empty state. -->
    <FlareButton
      v-if="createAction && !block.rows.length && rowsLayout === 'list'"
      class="flare-plugin-view__create"
      :label="createAction.label"
      :loading="busyActionId === createAction.id"
      :disabled="locked"
      :data-empty-action="createAction.id"
      @click="run(createAction, {})"
    />
  </div>
  <PluginProtectedMediaBlock
    v-else-if="block.kind === 'protected-media'"
    :block="block"
    :states="protectedMedia"
    :busy="locked"
    data-block="protected-media"
    @read="
      (item: FlarePluginProtectedItem, reason: string) =>
        readProtected(block as FlarePluginProtectedMediaBlock, item, reason)
    "
  />
  <PluginSectionBlock
    v-else-if="block.kind === 'section'"
    :block="block"
    :collapsed="sectionCollapsed(index)"
    data-block="section"
    @toggle="toggleSection(index)"
  />
  <PluginStatsBlock
    v-else-if="block.kind === 'stats'"
    :block="shownBlock(block)"
    data-block="stats"
  />
  <PluginChartBlock
    v-else-if="block.kind === 'chart'"
    :block="block"
    data-block="chart"
  />
  <PluginImageBlock
    v-else-if="block.kind === 'image'"
    :block="block"
    :resolve="resolveImage"
    data-block="image"
  />
  <PluginQrBlock
    v-else-if="block.kind === 'qr'"
    :block="block"
    :can-refresh="canRefreshQr()"
    :busy="locked"
    data-block="qr"
    @refresh="refreshQr(block)"
  />
  <PluginHeroBlock
    v-else-if="block.kind === 'hero'"
    :block="shownBlock(block)"
    :busy="locked"
    :busy-action-id="busyActionId"
    data-block="hero"
    @action="runOwned"
  />
  <PluginStepsBlock
    v-else-if="block.kind === 'steps'"
    :block="block"
    data-block="steps"
  />
  <PluginBannerBlock
    v-else-if="block.kind === 'banner'"
    :block="block"
    :busy="locked"
    data-block="banner"
    @action="runOwned"
  />
  <PluginTimelineBlock
    v-else-if="block.kind === 'timeline'"
    :block="block"
    :strings="strings"
    :format-time="formatTime"
    data-block="timeline"
  />
  <FlareAdminSection
    v-else-if="block.kind === 'fields' && adminLayout.sections.has(index)"
    :title="adminLayout.sections.get(index) ?? ''"
  >
    <PluginSimpleBlock :block="shownBlock(block)" data-block="fields" />
  </FlareAdminSection>
  <PluginSimpleBlock
    v-else-if="
      block.kind === 'fields' ||
      block.kind === 'status' ||
      block.kind === 'progress' ||
      block.kind === 'divider' ||
      block.kind === 'note'
    "
    :block="shownBlock(block)"
    :note-presentation="presentation === 'admin' ? 'tinted' : notePresentation"
    :clamp="adminClamp(block)"
    :data-block="block.kind"
  />
</template>

<style scoped>
.flare-plugin-view__create { justify-self: start; }
</style>
