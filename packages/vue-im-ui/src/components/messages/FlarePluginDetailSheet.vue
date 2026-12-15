<script setup lang="ts">
import { computed } from "vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareDrawer from "../general/FlareDrawer.vue";
import FlareScreen from "../layout/FlareScreen.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlarePluginView, { type FlarePluginViewProps } from "./FlarePluginView.vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { usePluginPaging } from "./plugin/pluginPaging";
import {
  type FlarePluginAction,
  type FlarePluginActionPayload,
  type FlarePluginFormError,
  type FlarePluginMember,
  type FlarePluginProtectedMediaRead,
  type FlarePluginProtectedMediaState,
  type FlarePluginResolveUser,
  type FlarePluginViewModel,
} from "../../shared/contracts/plugin-ui";

// "See all" of a plugin card: the kit bottom sheet with the detail view (core SDK plugin_detail) as an
// embedded PluginView, a spinner while it loads, and the host's error with a retry key when it fails.
// Actions run from the detail spin, fail, collect their forms and settle inside the sheet: busyActionId,
// actionError, formErrors, members and settleToken go to the embedded view unchanged. A detail with a next
// page (view.nextCursor) offers load more under the view; the host fetches it and passes back the merged view.
const props = withDefaults(
  defineProps<{
    open: boolean;
    /** Title while there is no view (the card's); the view's title wins. */
    title?: string;
    /** Long record browsing: phone page / desktop full-height drawer. */
    presentation?: "sheet" | "page";
    view?: FlarePluginViewModel;
    formChangeActions?: ReadonlyArray<string>;
    formInitialValues?: FlarePluginViewProps["formInitialValues"];
    loading?: boolean;
    offline?: boolean;
    /** Loading failed: the host's text with a retry key. */
    error?: string;
    resolveUser?: FlarePluginResolveUser;
    /** The viewer's user id: their rows in grouped entries carry the "me" tag. */
    viewerId?: string;
    busyActionId?: string;
    /** The record's own actions, drawn at the bottom of the sheet or drawer; each emits `action` with an empty payload. */
    actions?: readonly FlarePluginAction[];
    /** Failure of an action run from the detail, shown inside the sheet (the view's error), never on the card. */
    actionError?: string;
    /** Keep action failure/settlement state while the host presents its own notification. */
    errorPresentation?: "inline" | "external";
    notePresentation?: "tinted" | "plain";
    /** The host's validation errors for a form opened from the detail. */
    formErrors?: FlarePluginFormError[];
    /** Candidates for members inputs in the detail's action forms. */
    members?: FlarePluginMember[];
    membersLoading?: boolean;
    membersRevision?: number;
    membersError?: string;
    onMemberSearch?: (query: string) => void;
    onMembersRetry?: () => void;
    /** The host's settle signal for actions run from the detail (PluginView settleToken). */
    settleToken?: number;
    /** The host is fetching the next page: the load-more key spins and is disabled. */
    loadingMore?: boolean;
    /** Next-page failure keeps the loaded records and retries that same cursor. */
    paginationError?: string;
    /** Explicit completion, including repeated immediate failures with the same copy. */
    pagingToken?: number;
    /** The scale the host knows for an asset (PluginView assetScale). */
    assetScale?: (assetId: string) => number | undefined;
    /** What the host has for each protected media item of the detail (PluginView protectedMedia). */
    protectedMedia?: Record<string, FlarePluginProtectedMediaState>;
    /** Share the host's display format with the list that opened this detail. */
    formatTime?: (ms: number) => string;
  }>(),
  {
    title: "", view: undefined, loading: false, error: undefined, resolveUser: undefined, viewerId: undefined, busyActionId: undefined,
    presentation: "sheet",
    paginationError: undefined, pagingToken: 0,
    actions: () => [],
    actionError: undefined, errorPresentation: "inline", formErrors: () => [], members: () => [], settleToken: 0, loadingMore: false,
    assetScale: undefined, protectedMedia: undefined,
  },
);
const emit = defineEmits<{
  retry: [];
  close: [];
  action: [actionId: string, payload: FlarePluginActionPayload];
  /** The next page after `cursor` (the view's nextCursor); the host passes back the merged view. */
  loadMore: [cursor: string];
  /** A protected media read of the detail with its reason: the host runs and audits it, then fills `protectedMedia`. */
  protectedMediaRead: [read: FlarePluginProtectedMediaRead];
}>();
const { t } = useFlareI18nOptional();
const heading = computed(() => props.view?.title || props.title);
const state = computed(() => (props.view ? "loaded" : props.loading ? "loading" : props.error ? "error" : "loading"));
const pageMode = computed(() => props.presentation === "page");

// ── paging ───────────────────────────────────────────────────────────────
const { nextCursor, pageBusy, loadMore } = usePluginPaging({
  view: () => props.view,
  loadingMore: () => props.loadingMore,
  settleToken: () => props.settleToken,
  actionError: () => props.actionError,
  pageError: () => props.error || props.paginationError,
  pagingToken: () => props.pagingToken,
  refreshing: () => props.loading || props.offline || Boolean(props.busyActionId),
  request: (cursor) => emit("loadMore", cursor),
});
</script>

<template>
  <component :is="pageMode ? FlareDrawer : FlareBottomSheet" :open="open" :title="heading"
    v-bind="pageMode ? { titleHidden: true, showClose: false, contentPadding: 'none' } : { showClose: true, maxHeight: '80vh' }" @close="emit('close')">
    <component :is="pageMode ? FlareScreen : 'div'" v-bind="pageMode ? { title: heading, back: true, scroll: false, surface: 'surface' } : {}" @back="emit('close')">
    <div class="flare-plugin-detail" :class="{ 'is-page': pageMode }" :data-state="state" :aria-busy="loading">
      <FlareEmptyState v-if="state === 'loading'" :title="t('pluginView.loading')" loading />
      <div v-else-if="state === 'error'" class="flare-plugin-detail__error">
        <p role="alert">{{ error }}</p>
        <FlareButton size="sm" variant="secondary" :label="t('pluginView.retry')" data-detail-retry="true" @click="emit('retry')" />
      </div>
      <FlareStatusBanner v-if="state === 'loaded' && error" :text="error" tone="danger" :action-text="t('pluginView.retry')" @action="emit('retry')" />
      <FlareStatusBanner v-if="state === 'loaded' && loading" :text="t('pluginView.refreshing')" tone="info" pulse />
      <FlarePluginView
        v-if="state === 'loaded' && view"
        :view="view"
        :form-change-actions="formChangeActions"
        :form-initial-values="formInitialValues"
        embedded
        :form-presentation="pageMode ? 'page' : 'sheet'"
        :resolve-user="resolveUser"
        :viewer-id="viewerId"
        :offline="offline"
        :busy="loading || loadingMore"
        :busy-action-id="busyActionId"
        :error="actionError"
        :error-presentation="errorPresentation"
        :note-presentation="notePresentation"
        :form-errors="formErrors"
        :members="members" :members-loading="membersLoading" :members-revision="membersRevision" :members-error="membersError" :on-member-search="onMemberSearch" :on-members-retry="onMembersRetry"
        :settle-token="settleToken"
        :asset-scale="assetScale"
        :protected-media="protectedMedia"
        :format-time="formatTime"
        @action="(id: string, payload: FlarePluginActionPayload) => emit('action', id, payload)"
        @protected-media-read="(read: FlarePluginProtectedMediaRead) => emit('protectedMediaRead', read)"
      />
      <div v-if="state === 'loaded' && nextCursor" class="flare-plugin-detail__more">
        <FlareStatusBanner v-if="paginationError" :text="paginationError" tone="danger" />
        <FlareButton
          variant="ghost"
          size="sm"
          block
          :label="t(paginationError ? 'pluginView.retry' : 'common.loadMore')"
          :loading="pageBusy"
          :disabled="pageBusy"
          data-detail-load-more="true"
          @click="loadMore"
        />
      </div>
      <footer v-if="state === 'loaded' && !error && !loading && (actions.length || $slots.footer)" class="flare-plugin-detail__footer">
        <div v-if="actions.length" class="flare-plugin-detail__actions" data-detail-actions="true">
          <FlareButton
            v-for="action in actions"
            :key="action.id"
            size="sm"
            :variant="action.style === 'danger' ? 'danger' : action.style === 'primary' ? 'primary' : 'secondary'"
            :label="action.label"
            :loading="busyActionId === action.id"
            :disabled="Boolean(busyActionId) || offline || loadingMore"
            :data-action-id="action.id"
            @click="emit('action', action.id, {})"
          />
        </div>
        <slot name="footer" />
      </footer>
    </div>
    </component>
  </component>
</template>

<style scoped>
.flare-plugin-detail { box-sizing: border-box; width: 100%; min-height: 0; padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) var(--flare-size-spacing-xl); overflow-y: auto; }
.flare-plugin-detail.is-page { height: 100%; }
.flare-plugin-detail__footer { position: sticky; bottom: 0; padding-block: var(--flare-size-spacing-md); background: var(--flare-color-bg-primary); border-top: 1px solid var(--flare-color-border-secondary); }
.flare-plugin-detail__actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: var(--flare-size-spacing-sm); }
.flare-plugin-detail__more { padding-top: var(--flare-size-spacing-md); }
.flare-plugin-detail__error { display: grid; justify-items: center; gap: var(--flare-size-spacing-md); padding: var(--flare-size-spacing-xl) 0; text-align: center; }
.flare-plugin-detail__error p { margin: 0; font-size: var(--flare-size-font-size-lg); color: var(--flare-color-text-secondary); }
</style>
