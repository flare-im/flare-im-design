<script setup lang="ts">
// 通用插件入口:「+」面板里没有原生处理器的插件项。Kit 底部面板里画这个 composer-action 贡献
// (标题、字段、块、动作都来自贡献的文档),动作经 Core 带会话 ID 调用。贡献带输入时,收集表单的
// 那个动作(创建)直接在面板里用 Kit PluginForm 收集,不再弹第二层面板;Core 校验不过时把
// formErrors 交回表单。卡片由平台以用户名义代发:结果带 data.posted 时把它交给宿主定位,卡片本身
// 随会话推送进时间线,这里从不发消息。
import { computed, inject, onBeforeUnmount, ref, shallowRef, watch } from "vue";
import {
  FlareBottomSheet, FlareButton, FlareDangerConfirm, FlareDrawer, FlareEmptyState, FlareScreen, FlarePluginForm, FlarePluginView, useFlareI18n,
  useFlareContentOffline,
  type FlarePluginAction, type FlarePluginActionPayload, type FlarePluginFormError, type FlarePluginInput,
  type FlarePluginMember, type FlarePluginResolveUser, type FlarePluginViewModel,
  type FlarePluginBundleNavigation,
} from "@flareim/design-vue";
import type { PluginMessageEnvelope } from "@flareim/core-sdk/plugin-ui";
import { pluginUiDirectoryKey, pluginUiErrorTextKey, pluginUiHostKey, pluginUiOpenPageKey, pluginUiSessionKey } from "./context";
import CorePluginBundle from "./CorePluginBundle.vue";
import { corePluginBundleResultData } from "./pluginBundle";
import { openPollDraft } from "./pollDraft";
import { composerDirectPage, type ComposerPluginItem, type PluginPostedCard } from "./composerMenu";
import { pluginPagePostedCard } from "./pluginPage";

const props = defineProps<{
  /** The tapped plugin item; the sheet is open while there is one. */
  item: ComposerPluginItem | null;
  conversationId: string;
  /** Overrides the provided directory's conversation members (members inputs). */
  members?: FlarePluginMember[];
  /** Overrides the provided directory's resolver. */
  resolveUser?: FlarePluginResolveUser;
  /** The conversation's type for a web bundle form's hello (`single`, `group`, ...). */
  conversationType?: string;
  conversationName?: string;
  memberCount?: number;
  /** Web task editors can opt into a full page; compact sheet remains the default. */
  presentation?: "sheet" | "page";
  /**
   * Trusted entry contract hint: this composer item is expected to resolve to a direct page
   * (`composerDirectPage`), so keep the sheet closed while initial `present()` / `invoke()` run
   * instead of flashing a temporary drawer. If resolution fails or returns a non-direct view,
   * the sheet opens normally to render the retry, unavailable, or form view.
   */
  deferOpen?: boolean;
}>();
const emit = defineEmits<{
  close: [];
  /** The action created something whose card Core posted; the card arrives with the conversation's next push. */
  posted: [card: PluginPostedCard];
}>();

const { t } = useFlareI18n();
const offline = useFlareContentOffline();
const session = inject(pluginUiSessionKey, ref(null));
const directory = inject(pluginUiDirectoryKey, {});
const errorText = inject(pluginUiErrorTextKey, () => undefined);
const members = computed(() => props.members ?? directory.members?.() ?? []);
const pluginHost = inject(pluginUiHostKey, {});
const openPage = inject(pluginUiOpenPageKey, undefined);
function prepareBundleNavigation(target: FlarePluginBundleNavigation): (() => void) | undefined {
  if (!openPage || !("page" in target)) return;
  const mine = generation;
  return () => {
    if (mine !== generation) return;
    openPage({ pluginId: target.pluginId, page: target.page, title: "", args: target.arguments, conversationId: props.conversationId });
    emit("close");
  };
}
/**
 * A "+" form whose bundle variant Core selected (design 8.9) runs in the kit's bundle host when the host provides
 * bundles: the bundle closes with `ui.close({operationResult})` and the card Core posted is located as for the
 * declarative form. Only a form the engine marks (`bundle` on its presented view) tries one, so every other plugin
 * draws its document at once; the items the bundle could not show draw that document instead.
 */
const declarative = ref<ReadonlySet<string>>(new Set());
const itemKey = (item: ComposerPluginItem) => `${item.pluginId}\u0000${item.contributionId}`;
const bundleOffered = ref(false);
const isPoll = computed(() => props.item?.pluginId === "plugin.poll" && props.item.contributionId === "plugin.poll.compose");
const canBeAnonymous = computed(() => props.conversationType === "group" && (props.memberCount ?? 0) >= 3);
const disabledToggles = computed(() => isPoll.value && !canBeAnonymous.value
  ? { anonymous: t("app.plugin.pollAnonymousLimit") } : undefined);
let draft: ReturnType<typeof openPollDraft> | undefined;
const pollFields = shallowRef<{
  values?: Record<string, unknown>;
  onDraftChange(values: Record<string, unknown>): void;
}>();
const bundleShown = computed(() => Boolean(!isPoll.value && pluginHost.bundles && props.item && bundleOffered.value
  && !declarative.value.has(itemKey(props.item))));
const bundleTitle = ref("");
function bundleFallback(): void {
  if (props.item) declarative.value = new Set([...declarative.value, itemKey(props.item)]);
}
function bundleClosed(result: unknown): void {
  const posted = result === undefined ? null : pluginPagePostedCard(corePluginBundleResultData(result), props.conversationId);
  if (posted) emit("posted", posted);
  emit("close");
}
const resolver = computed(() => props.resolveUser ?? directory.resolveUser);
const view = shallowRef<FlarePluginViewModel>({ available: false, title: "", fields: [], actions: [] });
const busyActionId = ref<string>();
const error = ref("");
const formErrors = shallowRef<FlarePluginFormError[]>([]);
/** Moved once per finished action, after its error and formErrors are set (kit settleToken). */
const settleToken = ref(0);
const confirming = shallowRef<{ action: FlarePluginAction; payload: FlarePluginActionPayload } | null>(null);
const loading = ref(false);
/** Opening the page an entry is only a way into: never open the temporary sheet while redirecting. */
const directing = ref(false);
/** Once a deferred entry has settled to a non-direct view (e.g. retryable error), keep its sheet open during retries. */
const settledNonDirect = ref(false);
const sheetOpen = computed(() =>
  Boolean(props.item) && !directing.value && (!props.deferOpen || settledNonDirect.value || !loading.value),
);
const pageMode = computed(() => props.presentation === "page");
const title = computed(() => {
  const action = props.item?.label ?? "", name = props.conversationName?.trim();
  if (props.conversationName !== undefined) return name ? t("app.plugin.composerTitle", { action, name }) : action;
  return (bundleShown.value ? bundleTitle.value : view.value.title) || action;
});
const retryable = computed(() => !view.value.available && (!view.value.unavailableReason || view.value.unavailableReason === "catalog_unreachable"));
let generation = 0;
onBeforeUnmount(() => { generation++; });

/** The contribution's own document, rendered for this conversation. */
function message(item: ComposerPluginItem): PluginMessageEnvelope {
  return { pluginId: item.pluginId, contributionId: item.contributionId, schemaVersion: 1, summary: item.label,
    payload: { conversationId: props.conversationId } };
}

/**
 * The action that collects the contribution's inputs (its create action): the primary one when
 * several do. The sheet is then that action's form; without one the view is drawn as it is.
 */
const formAction = computed<FlarePluginAction | undefined>(() => {
  if (!view.value.available || !view.value.inputs?.length) return undefined;
  const collecting = view.value.actions.filter((action) => action.form?.length);
  const target = collecting.find((action) => action.style === "primary") ?? collecting[0];
  return target?.disabledReason != null ? undefined : target;
});
const formInputs = computed<FlarePluginInput[]>(() => (formAction.value?.form ?? [])
  .map((id) => view.value.inputs?.find((input) => input.id === id))
  .filter((input): input is FlarePluginInput => Boolean(input)));
/** What the document shows besides the form (fields, blocks), drawn above it without its keys. */
const preface = computed<FlarePluginViewModel | null>(() => (view.value.fields.length || view.value.blocks?.length
  ? { ...view.value, actions: [] } : null));

async function load(resetSettled = false): Promise<void> {
  const mine = ++generation, host = session.value, item = props.item;
  busyActionId.value = undefined; error.value = ""; formErrors.value = []; confirming.value = null;
  view.value = { available: false, title: item?.label ?? "", fields: [], actions: [] };
  bundleTitle.value = ""; bundleOffered.value = false; directing.value = false;
  if (resetSettled) settledNonDirect.value = false;
  draft = undefined; pollFields.value = undefined;
  loading.value = Boolean(host && item);
  if (!host || !item) return;
  const result = await host.present(message(item), undefined, "composer-action");
  if (mine !== generation) return;
  view.value = result;
  bundleOffered.value = result.bundle === true;
  if (isPoll.value && formAction.value?.id === "create" && props.conversationId) {
    const current = openPollDraft(host, props.conversationId);
    draft = current;
    pollFields.value = { values: current.values, onDraftChange: values => { current.values = values; } };
  }
  // Only a way into one page: open it now, no sheet with one key. A failure leaves the entry drawn, with its error.
  const direct = composerDirectPage(result);
  if (!direct) {
    settledNonDirect.value = true;
    loading.value = false;
    return;
  }
  directing.value = true;
  loading.value = false;
  if (!(await invoke(direct.id, {})) && mine === generation) {
    directing.value = false;
    settledNonDirect.value = true;
  }
}

/** Runs a key of the drawn view; true when the action finished and the sheet asked to close. */
async function invoke(id: string, payload: FlarePluginActionPayload): Promise<boolean> {
  const host = session.value, item = props.item, mine = generation;
  if (!host || !item || offline() || busyActionId.value || !view.value.available) return false;
  const poll = draft, submitted = poll?.values, conversationId = props.conversationId;
  if (isPoll.value && id === "create" && (!poll || formAction.value?.id !== id ||
    (payload.formValues?.anonymous === true && !canBeAnonymous.value))) return false;
  busyActionId.value = id; error.value = ""; formErrors.value = [];
  let done = false;
  try {
    const outcome = await host.invokeAction(message(item), id, { conversationId: props.conversationId, userGesture: true,
      ...(payload.formValues ? { formValues: payload.formValues } : {}), ...(payload.selection ? { selection: payload.selection } : {}) });
    const posted = outcome.kind === "operation" && outcome.response.success === true
      ? pluginPagePostedCard(outcome.response.data, conversationId) : null;
    if (posted && id === "create" && poll && poll.values === submitted) delete poll.values;
    if (mine !== generation) return false;
    if (outcome.kind === "formErrors") { formErrors.value = outcome.errors; return false; }
    // A payment the viewer did not confirm keeps the sheet; one the host could not run says so.
    if (outcome.kind === "declined") { if (outcome.reason === "unavailable") error.value = t("pluginRuntime.unavailable"); return false; }
    if (outcome.kind === "flow" && outcome.result.status !== "completed") {
      if (outcome.result.status === "failed") error.value = t("pluginRuntime.unavailable");
      return false;
    }
    if (outcome.kind === "operation") {
      if (outcome.response.success === false) { error.value = outcome.message || t("pluginRuntime.rejected"); return false; }
      if (outcome.response.success !== true) return false;
      if (!posted && outcome.response.data && typeof outcome.response.data === "object" && Object.prototype.hasOwnProperty.call(outcome.response.data, "posted")) return false;
      if (posted) emit("posted", posted);
    }
    done = mine === generation;
  } catch (failure) {
    if (mine === generation) error.value = errorText(failure) ?? t("pluginRuntime.unavailable");
  } finally {
    // The outcome is set: settle it, then let the keys go.
    if (mine === generation) { settleToken.value++; busyActionId.value = undefined; }
  }
  if (done) emit("close");
  return done;
}

/** A key of the drawn view; the kit has already asked its confirmation and collected its form. */
function action(id: string, payload?: FlarePluginActionPayload): void {
  void invoke(id, payload ?? {});
}
/** The form's submit: confirmed first when the action asks to be. */
function submitForm(values: Record<string, unknown>): void {
  const target = formAction.value;
  if (!target || busyActionId.value) return;
  const payload = { formValues: values };
  if (target.confirm) confirming.value = { action: target, payload };
  else void invoke(target.id, payload);
}
function confirmed(): void {
  const next = confirming.value;
  confirming.value = null;
  if (next) void invoke(next.action.id, next.payload);
}
function close(): void {
  if (!busyActionId.value) emit("close");
}

watch(() => [props.item, props.conversationId, session.value], () => { void load(true); }, { immediate: true });
</script>

<template>
  <slot v-if="$slots.task && !bundleShown && !loading && !directing && item?.pluginId === 'plugin.task'
      && item.contributionId === 'plugin.task.compose' && formAction?.id === 'create'" name="task"
      :inputs="formInputs" :members="members" />
  <component v-else :is="pageMode ? FlareDrawer : FlareBottomSheet" :open="sheetOpen" :title="title" :dismissible="!busyActionId"
    v-bind="pageMode ? { titleHidden: true, showClose: false, contentPadding: 'none' } : {}" @close="close">
    <component :is="pageMode ? FlareScreen : 'div'" v-bind="pageMode ? { title, back: true, scroll: false, surface: 'surface' } : {}" @back="close">
    <div :class="{ 'core-plugin-entry__page': pageMode }">
    <FlareEmptyState v-if="loading || directing" loading :title="t('common.loading')" />
    <CorePluginBundle
      v-else-if="bundleShown && item && pluginHost.bundles"
      :host="pluginHost.bundles"
      :plugin-id="item.pluginId"
      :contribution-id="item.contributionId"
      presentation="composerForm"
      :args="{ conversationId }"
      :conversation="{ id: conversationId, type: conversationType ?? '' }"
      :prepare-navigation="prepareBundleNavigation"
      @title="(value) => { bundleTitle = value; }"
      @close="bundleClosed"
      @fallback="bundleFallback"
    />
    <FlareEmptyState v-else-if="retryable" icon="info" :title="t('pluginView.unavailable.catalogUnreachable')">
      <template #actions><FlareButton :label="t('common.retry')" variant="secondary" @click="load()" /></template>
    </FlareEmptyState>
    <template v-else-if="formAction">
      <FlarePluginView v-if="preface" :view="preface" embedded inset="sheetTop" :resolve-user="resolver" />
      <FlarePluginForm
        :inputs="formInputs"
        v-bind="pollFields"
        :distinct-options="isPoll"
        :disabled-toggles="disabledToggles"
        :errors="formErrors"
        :submit-label="formAction.label"
        :busy="Boolean(busyActionId)"
        :offline="offline()"
        :error="error || undefined"
        :members="members"
        :layout="pageMode ? 'page' : 'content'"
        :autofocus="pageMode"
        :select-presentation="pageMode ? 'dropdown' : 'radio'"
        @submit="submitForm"
        @cancel="close"
      />
      <FlareDangerConfirm
        v-if="confirming"
        :open="Boolean(confirming)"
        :title="confirming.action.label"
        :description="confirming.action.confirm ?? ''"
        target=""
        :confirm-text="confirming.action.label"
        @confirm="confirmed"
        @cancel="confirming = null"
      />
    </template>
    <FlarePluginView
      v-else
      :view="view"
      embedded
      inset="sheet"
      :busy-action-id="busyActionId"
      :error="error || undefined"
      :form-errors="formErrors"
      :settle-token="settleToken"
      :resolve-user="resolver"
      :members="members"
      @action="action"
    />
    </div>
    </component>
  </component>
</template>

<style scoped>
.core-plugin-entry__page {
  display: flex;
  flex-direction: column;
  height: 100%;
  min-height: 0;
}
</style>
