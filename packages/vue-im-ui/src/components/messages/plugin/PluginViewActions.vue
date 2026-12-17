<script setup lang="ts">
// FlarePluginView's inline form, page places and footers, drawn from the view's context (usePluginView).
import { computed, toRefs } from "vue";
import FlareButton from "../../general/FlareButton.vue";
import FlareIcon from "../../general/FlareIcon.vue";
import FlarePluginForm from "../../form/FlarePluginForm.vue";
import FlareSettingsRow from "../../profile/FlareSettingsRow.vue";
import { flarePluginActionRole } from "../../../shared/contracts/plugin-experience";
import type { FlarePluginReferenceRequest } from "../../../shared/contracts/plugin-ui";
import { usePluginViewContext } from "./usePluginView";

const ctx = usePluginViewContext();
const {
  actionsInRows,
  adminFlow,
  detailKey,
  detailLocked,
  emit,
  footerActionGroups,
  footerActions,
  footerVariant,
  forwardFileAction,
  forwardLocationAction,
  hasInlineFormHeading,
  inlineAttempted,
  inlineForm,
  inlineFormAction,
  inlineInitialValues,
  inlineInputs,
  inlinePending,
  inlineRevision,
  instance,
  locked,
  offlineCaption,
  phone,
  placed,
  places,
  result,
  rolesLayout,
  run,
  submitInlineForm,
  t,
  variantOf,
  whyId,
  whyOf,
} = ctx;
const {
  busyActionId,
  error,
  errorPresentation,
  actionsPlacement,
  overviewPart,
  inlineFormTitle,
  inlineFormDescription,
  members,
  membersLoading,
  membersRevision,
  membersError,
  onMemberSearch,
  onMembersRetry,
  formErrors,
  fileStates,
  locationStates,
  formSubmitLabel,
  validateField,
  formSelections,
  formChangeActions,
  selectionLabels,
} = toRefs(ctx.props);
// R2.2 list cards in order: the role groups (常用 / 记录 titled, the rest untitled), then 更多操作.
const listGroups = computed(() => {
  const p = places.value;
  if (!p) return [];
  return [
    ...p.list.map((item) => ({ key: item.group ?? "list", title: item.group === "common" ? t("pluginView.groupCommon") : item.group === "records" ? t("pluginView.groupRecords") : "", actions: placed(item.actions) })),
    { key: "more", title: t("pluginView.moreActions"), actions: placed(p.more) },
  ].filter((item) => item.actions.length);
});
// The lead row joins the first card only when that card has no title of its own; otherwise it is a card before it.
const leadsFirstList = computed(() => listGroups.value.length > 0 && !listGroups.value[0].title);
</script>

<template>
  <section
    v-if="inlineFormAction"
    class="flare-plugin-view__inline-section"
    :class="{ 'has-form-heading': hasInlineFormHeading, 'is-form-column': rolesLayout }"
  >
    <header
      v-if="hasInlineFormHeading"
      class="flare-plugin-view__inline-heading"
      data-inline-form-heading="true"
    >
      <h3 v-if="inlineFormTitle?.trim()">{{ inlineFormTitle }}</h3>
      <p v-if="inlineFormDescription?.trim()">
        {{ inlineFormDescription }}
      </p>
    </header>
    <FlarePluginForm
      ref="inlineForm"
      :file-states="fileStates"
      :onFileAction="instance?.vnode.props?.onFileAction ? forwardFileAction : undefined"
      :location-states="locationStates"
      :onLocationAction="instance?.vnode.props?.onLocationAction ? forwardLocationAction : undefined"
      :key="`${inlineFormAction.id}/${inlineRevision}`"
      class="flare-plugin-view__inline-form"
      data-inline-action-form="true"
      :data-inline-action-id="inlineFormAction.id"
      embedded
      :inputs="inlineInputs"
      :validate-field="validateField"
      :select-presentation="actionsPlacement === 'rows' ? 'dropdown' : undefined"
      :values="inlineInitialValues"
      :require-change="formChangeActions?.includes(inlineFormAction.id)"
      :submit-label="formSubmitLabel?.(inlineFormAction.id) ?? inlineFormAction.label"
      :selections="formSelections"
      :selection-labels="selectionLabels"
      :errors="inlineAttempted ? formErrors : []"
      :busy="locked || inlinePending"
      :error="errorPresentation === 'inline' ? error : undefined"
      :members="members" :members-loading="membersLoading" :members-revision="membersRevision" :members-error="membersError" :on-member-search="onMemberSearch" :on-members-retry="onMembersRetry"
      @submit="submitInlineForm"
      @selection-search="
        (id: string, query: string) => emit('selectionSearch', id, query)
      "
      @selection-retry="(id: string) => emit('selectionRetry', id)"
      @selection-more="(id: string) => emit('selectionMore', id)"
      @reference-load="
        (request: FlarePluginReferenceRequest) =>
          emit('referenceLoad', request)
      "
    />
  </section>
  <!-- R2.2–R2.3 page places: the task bar, the command row, then the list cards and the danger card last. -->
  <template v-if="places && places.archetype !== 'card' && overviewPart !== 'quick'">
    <div
      v-if="placed(places.bar).length || placed(places.barSecondary).length"
      class="flare-plugin-view__bar"
      :class="{ 'is-phone': phone }"
      data-place="bar"
    >
      <div v-if="phone && placed(places.barSecondary).length" class="flare-plugin-view__bar-quiet">
        <FlareButton
          v-for="action in placed(places.barSecondary)"
          :key="action.id"
          variant="quiet"
          appearance="text"
          :label="action.label"
          :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :aria-describedby="whyId(action)"
        :data-action-id="action.id"
        :data-action-variant="variantOf(action)"
        @click="run(action, {})"
        />
      </div>
      <FlareButton
        v-for="action in placed(places.bar)"
        :key="action.id"
        :variant="variantOf(action)"
        :size="phone ? 'lg' : 'md'"
        :block="phone"
        class="flare-plugin-view__bar-primary"
        :label="action.label"
        :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :aria-describedby="whyId(action)"
        :data-action-id="action.id"
        :data-action-variant="variantOf(action)"
        @click="run(action, {})"
      />
      <template v-if="!phone">
        <FlareButton
          v-for="action in placed(places.barSecondary)"
          :key="action.id"
          variant="secondary"
          class="flare-plugin-view__bar-primary"
          :label="action.label"
          :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :aria-describedby="whyId(action)"
        :data-action-id="action.id"
        :data-action-variant="variantOf(action)"
        @click="run(action, {})"
        />
      </template>
      <p v-for="action in whyOf([...placed(places.bar), ...placed(places.barSecondary)])" :id="whyId(action)" :key="`why-${action.id}`" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
      <p v-if="offlineCaption === 'bar'" class="flare-plugin-view__offline" data-offline-caption="true">{{ t("pluginView.availableOnline") }}</p>
    </div>
    <div v-if="placed(places.commands).length" class="flare-plugin-view__commands" data-place="commands">
      <FlareButton
        v-for="action in placed(places.commands)"
        :key="action.id"
        variant="secondary"
        :label="action.label"
        :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :aria-describedby="whyId(action)"
        :data-action-id="action.id"
        :data-action-variant="variantOf(action)"
        @click="run(action, {})"
      />
      <p v-for="action in whyOf(placed(places.commands))" :id="whyId(action)" :key="`why-${action.id}`" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
      <p v-if="offlineCaption === 'commands'" class="flare-plugin-view__offline" data-offline-caption="true">{{ t("pluginView.availableOnline") }}</p>
    </div>
    <!-- The host's own lead row (FlareAccountView's 账户信息) opens the first untitled list card: one group, one card. -->
    <div v-if="$slots.listLead && !leadsFirstList" class="flare-plugin-view__list-card" role="group"><slot name="listLead" /></div>
    <section
      v-for="(group, index) in listGroups"
      :key="group.key"
      class="flare-plugin-view__list"
      :data-place="group.key === 'more' ? 'more' : 'list'"
      :data-group="group.key"
    >
      <h2 v-if="group.title" class="flare-plugin-view__list-title">{{ group.title }}</h2>
      <div class="flare-plugin-view__list-card" role="group" :aria-label="group.title || undefined">
        <slot v-if="index === 0 && leadsFirstList" name="listLead" />
        <FlareSettingsRow
          v-for="action in group.actions"
          :key="action.id"
          :item="{ key: action.id, label: action.label, icon: action.icon, kind: flarePluginActionRole(action) === 'destination' ? 'navigation' : 'action', detail: action.disabledReason, detailBelow: true, disabled: locked || Boolean(action.disabledReason) }"
          :loading="busyActionId === action.id"
          :data-action-id="action.id"
          :data-action-variant="variantOf(action)"
          :data-chevron="flarePluginActionRole(action) === 'destination' ? 'true' : undefined"
          @select="run(action, {})"
        />
      </div>
    </section>
    <div v-if="places.danger.length" class="flare-plugin-view__list-card is-danger" role="group" data-place="danger">
      <FlareSettingsRow
        v-for="action in places.danger"
        :key="action.id"
        :item="{ key: action.id, label: action.label, kind: 'action', danger: true, detail: action.disabledReason, detailBelow: true, disabled: locked || Boolean(action.disabledReason) }"
        :loading="busyActionId === action.id"
        :data-action-id="action.id"
        data-action-variant="danger"
        @select="run(action, {})"
      />
    </div>
  </template>
  <!-- R2.4 message card: primary solid first, three keys at most, the rest in the ⋯ menu. -->
  <footer v-if="places?.archetype === 'card' && places.footer.length" class="flare-plugin-view__footer is-card" data-place="footer">
    <div class="flare-plugin-view__actions">
      <FlareButton
        v-for="action in places.footer"
        :key="action.id"
        size="sm"
        :variant="variantOf(action)"
        :label="action.label"
        :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :aria-describedby="whyId(action)"
        :data-action-id="action.id"
        :data-action-variant="variantOf(action)"
        @click="run(action, {})"
      />
    </div>
    <FlareButton
      v-if="detailKey()"
      class="flare-plugin-view__detail"
      variant="quiet"
      size="sm"
      appearance="text"
      :disabled="detailLocked"
      data-detail-key="true"
      @click="emit('openDetail')"
    >
      <span>{{ t("pluginView.detail") }}</span>
      <FlareIcon name="chevron-right" size="sm" aria-hidden="true" />
    </FlareButton>
    <p v-for="action in whyOf(places.footer)" :id="whyId(action)" :key="`why-${action.id}`" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
    <p v-if="offlineCaption === 'footer'" class="flare-plugin-view__offline" data-offline-caption="true">{{ t("pluginView.availableOnline") }}</p>
  </footer>
  <footer
    v-if="footerActions.length && !actionsInRows && !places && !result"
    class="flare-plugin-view__footer"
  >
    <div v-for="(group, index) in footerActionGroups" :key="index" class="flare-plugin-view__actions" :class="{ 'is-service-group': group.service }">
      <FlareButton
        v-for="action in group.actions"
        :key="action.id"
        :label="action.label"
        :variant="footerVariant(action)"
        size="sm"
        :appearance="!adminFlow && group.service ? 'text' : 'default'"
        :loading="busyActionId === action.id"
        :disabled="locked || Boolean(action.disabledReason)"
        :title="action.disabledReason"
        :data-action-id="action.id"
        @click="run(action, {})"
      >
        <span
          v-if="group.service"
          class="flare-plugin-view__service-label"
          >{{ action.label
          }}<FlareIcon name="chevron-right" size="sm" aria-hidden="true"
        /></span>
        <template v-else>{{ action.label }}</template>
      </FlareButton>
    </div>
    <FlareButton
      v-if="detailKey()"
      class="flare-plugin-view__detail"
      variant="quiet"
      size="sm"
      appearance="text"
      :disabled="detailLocked"
      data-detail-key="true"
      @click="emit('openDetail')"
    >
      <span>{{ t("pluginView.detail") }}</span>
      <FlareIcon name="chevron-right" size="sm" aria-hidden="true" />
    </FlareButton>
  </footer>
</template>

<style scoped>
.flare-plugin-view__footer {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  column-gap: var(--flare-size-spacing-sm);
  row-gap: var(--flare-size-spacing-2sm);
  min-width: 0;
  padding-block-start: var(--flare-size-spacing-2xs);
  border-top: 1px solid var(--flare-color-border-secondary);
}
.flare-plugin-view__inline-section {
  display: grid;
  gap: var(--flare-size-spacing-md);
  width: 100%;
  min-width: 0;
  margin-top: var(--flare-size-spacing-lg);
  padding-top: var(--flare-size-spacing-lg);
  border-top: 1px solid var(--flare-color-border-secondary);
}
.flare-plugin-view__inline-section.has-form-heading {
  max-width: var(--flare-size-layout-primary-pane-max-width);
}
.flare-plugin-view__inline-heading {
  display: grid;
  gap: var(--flare-size-spacing-xs);
  min-width: 0;
}
.flare-plugin-view__inline-heading h3 {
  margin: 0;
  font-size: var(--flare-size-font-size-lg);
  font-weight: var(--flare-size-font-weight-semibold);
  overflow-wrap: anywhere;
}
.flare-plugin-view__inline-heading p {
  margin: 0;
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-size-line-height-relaxed);
  overflow-wrap: anywhere;
}
.flare-plugin-view__inline-form {
  min-width: 0;
}
.flare-plugin-view__inline-section:first-child {
  margin-block-start: 0;
  padding-block-start: 0;
  border-block-start: 0;
}
.flare-plugin-view__actions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--flare-size-spacing-md);
  min-width: 0;
}
.flare-plugin-view__actions > * {
  flex: 0 1 auto;
  max-width: 100%;
  white-space: normal;
  height: auto;
}
.flare-plugin-view.has-actions-compact .flare-plugin-view__actions {
  gap: var(--flare-size-spacing-sm);
}
.flare-plugin-view.has-actions-compact .flare-plugin-view__actions > * {
  min-height: var(--flare-size-layout-control-height-sm);
}
.flare-plugin-view.has-actions-list .flare-plugin-view__footer,
.flare-plugin-view__actions.is-service-group {
  display: grid;
  width: 100%;
  gap: 0;
}
.flare-plugin-view.has-actions-list .flare-plugin-view__footer {
  gap: var(--flare-size-spacing-md);
}
.flare-plugin-view__actions.is-service-group > * {
  width: 100%;
  min-height: var(--flare-size-layout-touch-target);
  padding: var(--flare-size-spacing-md) 0;
  justify-content: flex-start;
  border-radius: 0;
  text-align: start;
}
.flare-plugin-view__actions.is-service-group > * + * {
  border-top: 1px solid var(--flare-color-border-secondary);
}
.flare-plugin-view__actions.is-service-group
  :deep(.flare-button__label) {
  width: 100%;
}
.flare-plugin-view__service-label {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--flare-size-spacing-md);
  width: 100%;
  font-size: var(--flare-size-font-size-md);
}
.flare-plugin-view__service-label > .flare-icon {
  flex: none;
  color: var(--flare-color-text-tertiary);
}
.flare-plugin-view__detail {
  flex: none;
  margin-inline-start: auto;
  padding-inline: var(--flare-size-spacing-2xs);
  font-size: var(--flare-size-font-size-md);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-plugin-view__detail :deep(.flare-button__label) {
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-3xs);
}
.flare-plugin-view.is-embedded .flare-plugin-view__footer {
  border-top: 0;
  padding-block-start: 0;
}
@media (pointer: coarse) {
  .flare-plugin-view__footer {
    row-gap: var(--flare-size-spacing-md);
  }
}
/* ── R2 page places (actionLayout roles) ── */
.flare-plugin-view__quick,
.flare-plugin-view__commands,
.flare-plugin-view__bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
}
.flare-plugin-view__quick > *,
.flare-plugin-view__bar > .flare-plugin-view__bar-primary,
.flare-plugin-view__commands > .flare-button { min-width: var(--flare-size-component-action-min-width); }
.flare-plugin-view__bar { margin-top: var(--flare-size-spacing-2xl); }
/* Phone: the primary is pinned over the safe area at the bottom of the page's scroller. */
.flare-plugin-view__bar.is-phone {
  position: sticky;
  bottom: 0;
  z-index: var(--flare-z-index-sticky);
  display: grid;
  gap: var(--flare-size-spacing-sm);
  margin-inline: calc(var(--flare-size-spacing-lg) * -1);
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) calc(var(--flare-size-spacing-md) + env(safe-area-inset-bottom, 0px));
  border-top: 1px solid var(--flare-color-border-secondary);
  background: var(--flare-color-bg-primary);
}
.flare-plugin-view__bar-quiet { display: flex; justify-content: center; gap: var(--flare-size-spacing-sm); }
.flare-plugin-view__bar-quiet .flare-button { color: var(--flare-color-text-secondary); }
.flare-plugin-view__commands { margin-top: var(--flare-size-spacing-lg); }
.flare-plugin-view__offline {
  flex-basis: 100%;
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__list { display: grid; gap: var(--flare-size-spacing-sm); margin-top: var(--flare-size-spacing-2xl); }
.flare-plugin-view__list-title {
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  font-weight: var(--flare-size-font-weight-medium);
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__list-card {
  overflow: hidden;
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
}
.flare-plugin-view__list-card.is-danger { margin-top: var(--flare-size-spacing-2xl); }
.flare-plugin-view__list-card.is-danger :deep(.flare-settings__label) { text-align: center; color: var(--flare-color-error-text); }
.flare-plugin-view__inline-section.is-form-column { max-width: var(--flare-size-component-form-column-width); }
.flare-plugin-view__why {
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-secondary);
}
</style>
