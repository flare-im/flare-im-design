<script setup lang="ts">
// FlarePluginView's danger confirmation and action form sheet, drawn from the view's context (usePluginView).
import { toRefs } from "vue";
import FlareBottomSheet from "../../general/FlareBottomSheet.vue";
import FlareDrawer from "../../general/FlareDrawer.vue";
import FlareScreen from "../../layout/FlareScreen.vue";
import FlareDangerConfirm from "../../scenes/FlareDangerConfirm.vue";
import FlarePluginForm from "../../form/FlarePluginForm.vue";
import PluginSimpleBlock from "./PluginSimpleBlock.vue";
import type { FlarePluginReferenceRequest } from "../../../shared/contracts/plugin-ui";
import { usePluginViewContext } from "./usePluginView";

const ctx = usePluginViewContext();
const {
  closeForm,
  confirmed,
  confirming,
  emit,
  formAction,
  formBaselineValues,
  formBusy,
  formInputs,
  formPlacement,
  formRowContext,
  formSelectPresentation,
  formSubmitted,
  formValues,
  forwardFileAction,
  forwardLocationAction,
  instance,
  locked,
  offline,
  sheetForm,
  submitForm,
  t,
} = ctx;
const {
  error,
  errorPresentation,
  formSections,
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
  formSelections,
  formChangeActions,
  selectionLabels,
} = toRefs(ctx.props);
</script>

<template>
  <FlareDangerConfirm
    v-if="confirming"
    :open="Boolean(confirming)"
    :title="confirming?.action.label ?? ''"
    :description="confirming?.action.confirm ?? ''"
    :disabled="locked"
    :error="offline ? t('pluginView.availableOnline') : undefined"
    target=""
    :confirm-text="confirming?.action.label"
    @confirm="confirmed"
    @cancel="confirming = null"
  />
  <component
    :is="formPlacement === 'page' ? FlareDrawer : FlareBottomSheet"
    v-if="formAction"
    :open="Boolean(formAction)"
    :title="formAction?.label"
    :dismissible="!formBusy"
    v-bind="formPlacement === 'page' ? { titleHidden: true, showClose: false, contentPadding: 'none', ...(formSections?.(formAction.id)?.length ? { width: 'calc(var(--flare-size-component-form-column-width) + 4 * var(--flare-size-spacing-lg))' } : {}) } : { dialogWidth: 'var(--flare-size-component-sheet-dialog-width)' }"
    @close="closeForm"
  >
    <component :is="formPlacement === 'page' ? FlareScreen : 'div'" v-bind="formPlacement === 'page' ? { title: formAction.label, back: true, scroll: false, surface: 'surface' } : {}" @back="closeForm">
    <div :class="{ 'flare-plugin-view__page-form': formPlacement === 'page' }">
    <PluginSimpleBlock
      v-if="formRowContext"
      data-row-form-context="true"
      :block="formRowContext"
    />
    <FlarePluginForm
        ref="sheetForm"
        :file-states="fileStates"
        :onFileAction="instance?.vnode.props?.onFileAction ? forwardFileAction : undefined"
        :location-states="locationStates"
        :onLocationAction="instance?.vnode.props?.onLocationAction ? forwardLocationAction : undefined"
      :inputs="formInputs"
      :sections="formSections?.(formAction.id)"
      :columns="formPlacement === 'page' ? 2 : 1"
      :layout="formPlacement === 'page' ? 'page' : 'content'"
      :autofocus="formPlacement === 'page'"
      :submit-label="formSubmitLabel?.(formAction.id) ?? formAction.label"
      :select-presentation="formSelectPresentation"
      :values="formValues"
      :baseline-values="formBaselineValues"
      :require-change="
        formAction ? formChangeActions?.includes(formAction.id) : false
      "
      :selections="formSelections"
      :selection-labels="selectionLabels"
      @selection-search="
        (id: string, query: string) => emit('selectionSearch', id, query)
      "
      @selection-retry="(id: string) => emit('selectionRetry', id)"
      @selection-more="(id: string) => emit('selectionMore', id)"
      @reference-load="
        (request: FlarePluginReferenceRequest) =>
          emit('referenceLoad', request)
      "
      :errors="formSubmitted ? formErrors : []"
      :busy="formBusy"
      :offline="offline"
      :error="
        formSubmitted && errorPresentation === 'inline' ? error : undefined
      "
      :members="members" :members-loading="membersLoading" :members-revision="membersRevision" :members-error="membersError" :on-member-search="onMemberSearch" :on-members-retry="onMembersRetry"
      @submit="submitForm"
      @cancel="closeForm"
    />
    </div>
    </component>
  </component>
</template>

<style scoped>
.flare-plugin-view__page-form { display: flex; flex-direction: column; height: 100%; min-height: 0; }
</style>
