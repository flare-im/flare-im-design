<script setup lang="ts">
// 红包页 —— 插件页的视图声明 presentation.renderer 为 redPacket.compose / redPacket.detail / redPacket.review 时，
// FlarePluginPage 用它代替通用文档（docs/plugin-experience.md §11「从 + 到详情都是红包版式」）：发红包是
// FlareRedPacketComposer，确认页是 FlareRedPacketReview，红包详情是 FlareRedPacketDetail，能领时盖上 FlareRedPacketOpenSheet。数据和命令仍是这页的：表单值按页面的输入
// 交回 onAction，领取、去钱包都是清单绑定的动作。视图映射不上（flareRedPacketPagePlan 为空）时什么也不画，页面画通用文档。
import { computed, nextTick, onBeforeUnmount, ref, watch } from "vue";
import RedPacketRefund from "./RedPacketRefund.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareDescriptionList from "../data/FlareDescriptionList.vue";
import FlareIconTile from "../general/FlareIconTile.vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareContactPicker from "../composer/FlareContactPicker.vue";
import FlarePluginView from "./FlarePluginView.vue";
import FlareRedPacketComposer from "./FlareRedPacketComposer.vue";
import FlareRedPacketDetail from "./FlareRedPacketDetail.vue";
import FlareRedPacketOpenSheet from "./FlareRedPacketOpenSheet.vue";
import FlareRedPacketReview from "./FlareRedPacketReview.vue";
import { flareCurrencyAmountText } from "../../shared/contracts/plugin-ui-format";
import {
  flarePluginCheckInput,
  flarePluginFormValues,
  flarePluginVisibleInputs,
  type FlarePluginActionPayload,
  type FlarePluginFormError,
  type FlarePluginMember,
  type FlarePluginResolveUser,
  type FlarePluginViewModel,
} from "../../shared/contracts/plugin-ui";
import {
  flareRedPacketAmountMinor,
  flareRedPacketComposePlan,
  flareRedPacketDetailPlan,
  flareRedPacketMoney,
  flareRedPacketReviewPlan,
  flareRedPacketPendingPlan,
  type FlareRedPacketClaim,
  type FlareRedPacketField,
  type FlareRedPacketKind,
} from "../../shared/contracts/red-packet";
import type { FlareContactPickerEntry } from "../../shared/contracts/contact-picker";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareInsideSheet } from "../../shared/sheetHeader";

const props = defineProps<{
  view: FlarePluginViewModel;
  busyActionId?: string;
  error?: string;
  formErrors?: ReadonlyArray<FlarePluginFormError>;
  settleToken?: number;
  refreshing?: boolean;
  /** UI memory of the shown page (the host drops it on close, reopen or session change): the composer's draft. */
  contentState?: Record<string, unknown>;
  members?: FlarePluginMember[];
  viewerId?: string;
  conversation?: { name: string; avatarUrl?: string };
  /** The group's size counting the viewer, from the host's own group or conversation data (never members.length). */
  memberCount?: number;
  membersLoading?: boolean;
  membersError?: string;
  membersRevision?: number;
  resolveUser?: FlarePluginResolveUser;
  onAction: (id: string, payload?: FlarePluginActionPayload) => void;
  onMemberSearch?: (query: string) => void;
  onMembersRetry?: () => void;
  onBack?: () => void;
  /** Re-read the page; with it, a failed opening offers 「查看结果」 instead of claiming again. */
  onRefresh?: () => void;
}>();
const { t } = useFlareI18nOptional();
const insideSheet = useFlareInsideSheet();
const plan = computed(() => flareRedPacketComposePlan(props.view));
const detail = computed(() => flareRedPacketDetailPlan(props.view));
const review = computed(() => flareRedPacketReviewPlan(props.view));
const pending = computed(() => flareRedPacketPendingPlan(props.view));
const binding = (key: string) => props.view.presentation?.props[key];
const label = (key: string) => { const value = binding(key); return typeof value === "string" ? value.trim() : ""; };
const destination = computed(() => plan.value ? props.conversation?.name || label("conversationName") : label("conversationName"));
const selectable = computed(() => (props.members ?? []).filter(m => m.userId !== props.viewerId));
const reviewing = ref(false), refunding = ref(false);
const busy = computed(() => Boolean(props.busyActionId || props.refreshing));

// ── compose ──────────────────────────────────────────────────────────────
const kind = ref<FlareRedPacketKind>("normal"), amount = ref(""), count = ref(1), greeting = ref("");
const composer = ref<InstanceType<typeof FlareRedPacketComposer>>();
type PacketIssue = { field: FlareRedPacketField | "form"; text: string };
const fieldFor = (input: string): PacketIssue["field"] =>
  ({ amount: "amount", shareCount: "count", greeting: "greeting", designatedUserIds: "recipient" } as const)[
    input as "amount" | "shareCount" | "greeting" | "designatedUserIds"] ?? "form";
const chosen = ref<FlareContactPickerEntry>(), picking = ref(false), attempted = ref(false), hostErrors = ref(true);
const initialFocused = ref(false);
const draftOf = (value: unknown): Record<string, unknown> =>
  value && typeof value === "object" && !Array.isArray(value) ? (value as Record<string, unknown>) : {};
watch([() => plan.value?.action.id ?? "", () => props.contentState, () => props.viewerId, () => label("conversationId")], () => {
  reviewing.value = false;
  initialFocused.value = false;
  const inputs = plan.value?.inputs ?? [];
  const saved = draftOf(props.contentState?.redPacketDraft);
  kind.value = plan.value?.kinds.includes(saved.kind as FlareRedPacketKind) ? (saved.kind as FlareRedPacketKind) : plan.value?.kinds[0] ?? "normal";
  amount.value = typeof saved.amount === "string" ? saved.amount : "";
  count.value = Number.isSafeInteger(saved.count) && Number(saved.count) >= 0 ? Number(saved.count) : 1;
  const value = inputs.find((input) => input.id === "greeting")?.default;
  greeting.value = typeof saved.greeting === "string" ? saved.greeting : typeof value === "string" ? value : "";
  chosen.value = kind.value === "exclusive" ? selectable.value.find(member => member.userId === saved.recipientId) : undefined;
  picking.value = false;
  attempted.value = false;
}, { immediate: true });
watch(() => props.membersRevision, () => { chosen.value = undefined; picking.value = false; reviewing.value = false; });
function switchKind(next: FlareRedPacketKind): void {
  if (kind.value === next || busy.value || !plan.value?.kinds.includes(next)) return;
  kind.value = next;
  amount.value = "";
  chosen.value = undefined;
  attempted.value = false;
  if (next === "exclusive") count.value = 1;
}
watch([kind, amount, count, greeting, chosen], () => {
  hostErrors.value = false;
  if (props.contentState && plan.value) props.contentState.redPacketDraft = {
    kind: kind.value, amount: amount.value, count: count.value, greeting: greeting.value, recipientId: chosen.value?.userId,
  };
}, { flush: "sync" });
watch(() => props.settleToken, () => { hostErrors.value = true; reviewing.value = false; refunding.value = false; });
const scale = computed(() => plan.value?.scale ?? 2);
const amountMinor = computed(() => flareRedPacketAmountMinor(amount.value, scale.value));
const totalMinor = computed(() => amountMinor.value == null ? null : kind.value === "normal" && plan.value?.kinds.length !== 1
  ? (BigInt(amountMinor.value) * BigInt(Number.isSafeInteger(count.value) && count.value > 0 ? count.value : 0)).toString()
  : amountMinor.value);
const money = (minor?: string | null) => flareRedPacketMoney(minor, scale.value, plan.value?.currency ?? "") ?? "";
const symbol = computed(() => flareCurrencyAmountText("0", plan.value?.currency ?? "")?.replace("0", "").trim());
const total = computed(() => money(displayIssue.value && displayIssue.value.field !== "form" ? "0" : totalMinor.value ?? "0"));
const draft = computed(() => ({
  kind: kind.value, amount: amount.value,
  shareCount: kind.value === "exclusive" || plan.value?.kinds.length === 1 ? 1 : count.value,
  greeting: greeting.value.trim() || String(plan.value?.inputs.find((input) => input.id === "greeting")?.default ?? ""),
  designatedUserIds: chosen.value ? [chosen.value.userId] : [],
}));
function issueText(issue: FlarePluginFormError["issue"], inputId: string): string {
  const input = plan.value?.inputs.find((candidate) => candidate.id === inputId);
  // §4.2: a missing exclusive recipient reads 请选择发给谁, not the generic "<label>: 必填".
  if (fieldFor(inputId) === "recipient" && (issue === "required" || issue === "tooFewItems")) return t("redPacket.chooseRecipient");
  const key = issue === "required" || issue === "tooLong" || issue === "outOfRange" || issue === "tooFewItems"
    || issue === "tooManyItems" || issue === "duplicateItem" ? issue : "invalid";
  const text = t(`pluginForm.${key}`, { n: key === "tooFewItems" ? input?.min ?? 1 : input?.max ?? 1 });
  return input ? `${input.label}: ${text}` : text;
}
function validation(): PacketIssue | undefined {
  const active = plan.value;
  if (!active) return;
  if (kind.value === "exclusive" && !chosen.value) return { field: "recipient", text: t("redPacket.chooseRecipient") };
  for (const input of flarePluginVisibleInputs(active.inputs, draft.value)) {
    const value = draft.value[input.id as keyof typeof draft.value];
    if (input.id === "shareCount" && input.kind === "number" && typeof value === "number") {
      const limits = [input.max, active.maxRecipients, memberCount.value]
        .filter((limit): limit is number => typeof limit === "number" && Number.isSafeInteger(limit) && limit > 0);
      const max = limits.length ? Math.min(...limits) : undefined;
      if (max !== undefined && value > max) return { field: "count", text: t("redPacket.countLimit", { n: max }) };
    }
    // The composer's empty count is 0: the input's declared range applies before a payment is prepared; the generic
    // validator only checks that a number is there.
    const issue = input.id === "shareCount" && input.kind === "number"
      ? !Number.isSafeInteger(value) || Number(value) <= 0 ? "required"
        : (input.min != null && Number(value) < input.min) || (input.max != null && Number(value) > input.max) ? "outOfRange" : null
      : flarePluginCheckInput(input, value);
    if (!issue) continue;
    if (input.kind === "money" && input.money?.min != null && input.money.max != null)
      return { field: fieldFor(input.id), text: t("pluginForm.moneyRange", { min: input.money.min, max: input.money.max, currency: input.money.currency ?? "" }) };
    return { field: fieldFor(input.id), text: issueText(issue, input.id) };
  }
  if (totalMinor.value == null || BigInt(totalMinor.value) < BigInt(draft.value.shareCount))
    return { field: "amount", text: t("redPacket.minimum", { money: money("1") }) };
  const length = typeof Intl.Segmenter === "function"
    ? Array.from(new Intl.Segmenter(undefined, { granularity: "grapheme" }).segment(draft.value.greeting)).length
    : Array.from(draft.value.greeting).length;
  if (length > 64) return { field: "greeting", text: t("redPacket.tooLong") };
  const max = active.money.money?.max;
  const maxMinor = max == null ? null : flareRedPacketAmountMinor(max, scale.value);
  if (totalMinor.value != null && maxMinor != null && BigInt(totalMinor.value) > BigInt(maxMinor))
    return { field: "amount", text: `${t("redPacket.field.total")}: ${t("pluginForm.moneyRange", { min: active.money.money?.min ?? "", max: max ?? "", currency: active.money.money?.currency ?? "" })}` };
}
const displayIssue = computed<PacketIssue | undefined>(() => props.error ? { field: "form", text: props.error }
  : hostErrors.value && props.formErrors?.length
    ? { field: fieldFor(props.formErrors[0]!.input), text: issueText(props.formErrors[0]!.issue, props.formErrors[0]!.input) }
    : attempted.value || amount.value || kind.value === "exclusive" ? validation() : undefined);
function submit(confirmed = false): void {
  if (busy.value || !plan.value || plan.value.action.disabledReason) return;
  if (confirmed !== reviewing.value) return;
  attempted.value = true;
  const issue = validation();
  if (issue) {
    reviewing.value = false;
    if (issue.field !== "form") { const field = issue.field; void nextTick(() => composer.value?.focusField(field)); }
    return;
  }
  if (!reviewing.value) { reviewing.value = true; return; }
  reviewing.value = false;
  props.onAction(plan.value.action.id, { formValues: flarePluginFormValues(plan.value.inputs, draft.value) });
}
function choose(entries: FlareContactPickerEntry[]): void { chosen.value = selectable.value.find(m => m.userId === entries[0]?.userId); picking.value = false; }
function openPicker(): void { if (!busy.value) { picking.value = true; props.onMemberSearch?.(""); } }
// 「本群共 N 人」: a group offers more than the one ordinary kind; the composer shows it under the count row only.
const memberCount = computed(() => {
  if (!plan.value || plan.value.kinds.length === 1) return;
  const sizes = [binding("memberCount"), props.memberCount].filter((v): v is number => typeof v === "number" && Number.isSafeInteger(v) && v > 0);
  return sizes.length ? Math.min(...sizes) : undefined;
});
const recipient = computed(() => kind.value === "exclusive" ? chosen.value?.name : destination.value);
const blessing = computed(() => draft.value.greeting || t("redPacket.defaultGreeting"));
// The page's warnings stay above the composer and the review; its other blocks are what they already draw.
const notes = computed<FlarePluginViewModel>(() => ({ ...props.view, presentation: undefined, title: "", fields: [], inputs: [],
  blocks: (props.view.blocks ?? []).filter((block) => block.kind === "note" && (block.tone === "danger" || block.tone === "warning")),
  actions: [], menuActions: [] }));

// ── review ───────────────────────────────────────────────────────────────
const reviewAmount = computed(() => review.value ? (review.value.currency ? flareCurrencyAmountText(review.value.amount, review.value.currency) : null) ?? review.value.amount : "");
const reviewKind = computed(() => {
  const active = review.value;
  if (!active || active.kindLabel) return active?.kindLabel;
  if (!active.packetKind) return undefined;
  const kind = t(`redPacket.kind.${active.packetKind}`);
  const unit = t("redPacket.countUnit");
  return active.shareCount === undefined ? kind : `${kind} · ${active.shareCount}${unit ? ` ${unit}` : ""}`;
});
function send(): void { const action = review.value?.action; if (!busy.value && action) props.onAction(action.id); }

// ── detail ───────────────────────────────────────────────────────────────
const people = ref<Record<string, { name: string; avatarUrl?: string }>>({});
const reviewRecipient = computed(() => {
  const ids = binding("designatedUserIds");
  return (review.value || pending.value?.matchesCommand) && Array.isArray(ids) && typeof ids[0] === "string" ? ids[0] : "";
});
let identityEpoch = 0;
watch(() => [reviewRecipient.value, detail.value?.senderId ?? "", ...(detail.value?.claims ?? []).map((row) => row.id), ...(detail.value?.designatedUserIds ?? [])].join("\0"), async (key) => {
  const epoch = ++identityEpoch;
  people.value = {};
  const ids = [...new Set(key.split("\0").filter(Boolean))];
  const resolved = await Promise.all(ids.map(async (id) => {
    const local = props.members?.find((member) => member.userId === id);
    try { return [id, local ?? await props.resolveUser?.(id)] as const; } catch { return [id, undefined] as const; }
  }));
  if (epoch === identityEpoch) people.value = Object.fromEntries(resolved.filter((row): row is readonly [string, { name: string; avatarUrl?: string }] => Boolean(row[1])));
}, { immediate: true });
onBeforeUnmount(() => { identityEpoch++; });
const unknown = computed(() => t("displayName.unknownUser"));
const reviewName = computed(() => reviewRecipient.value ? people.value[reviewRecipient.value]?.name ?? unknown.value : destination.value);
const sender = computed(() => people.value[detail.value?.senderId ?? ""] ?? { name: unknown.value });
const claims = computed<FlareRedPacketClaim[]>(() => (detail.value?.claims ?? []).map((row) => ({ ...row,
  name: people.value[row.id]?.name ?? unknown.value, avatar: people.value[row.id]?.avatarUrl })));
const designatedName = computed(() => { const id = detail.value?.designatedUserIds[0]; return id ? people.value[id]?.name : undefined; });
const opening = computed(() => {
  const state = detail.value;
  return state?.details.viewerRole === "ineligible" || (state?.details.viewerRole === "eligible"
    && (Boolean(state.claimAction) || state.claimPending || state.details.status !== "open"));
});
const sheetState = computed(() => {
  const state = detail.value;
  if (state?.details.viewerRole === "ineligible") return "notEligible";
  if (state?.claimPending) return "error";
  if (state?.details.status === "completed") return "finished";
  if (state?.details.status === "expired") return "expired";
  if (state?.details.status === "refunded" || state?.details.status === "closing") return "refunded";
  if (props.error || state?.claimAction?.disabledReason) return "error";
  return busy.value ? "opening" : "ready";
});
function claim(): void {
  const action = detail.value?.claimAction;
  if (sheetState.value === "ready" && !busy.value && action && !action.disabledReason) props.onAction(action.id);
}
function deposited(): void { const action = detail.value?.walletAction; if (action && !busy.value) props.onAction(action.id); }
function checkResult(): void {
  if (busy.value) return;
  const action = pending.value?.observeAction ?? detail.value?.observeAction;
  if (action) { if (!action.disabledReason) props.onAction(action.id); }
  else props.onRefresh?.();
}
watch([() => props.view, destination, () => props.viewerId], () => { refunding.value = false; reviewing.value = false; });
function refund(): void {
  const action = detail.value?.cancelAction;
  if (!refunding.value || busy.value || !action || action.disabledReason) return;
  refunding.value = false;
  props.onAction(action.id);
}
const stepTitle = computed(() => reviewing.value ? t("redPacket.pay") : refunding.value ? t("redPacket.refund")
  : pending.value ? t("redPacket.unknown") : undefined);
const canStepBack = computed(() => reviewing.value || refunding.value);
function stepBack(): boolean {
  if (!reviewing.value && !refunding.value) return false;
  reviewing.value = false;
  refunding.value = false;
  return true;
}
// Opened inside a drawer/sheet: move initial focus once per compose session into the first editable control
// (or server error field if present), so keyboard focus does not stay on header chrome.
watch(
  () => [insideSheet, Boolean(plan.value), reviewing.value, busy.value] as const,
  ([inSheet, hasPlan, isReviewing, isBusy]) => {
    if (!inSheet || !hasPlan || isReviewing || isBusy || initialFocused.value) return;
    initialFocused.value = true;
    void nextTick(() => {
      if (reviewing.value || busy.value) return;
      const root = composer.value?.$el as HTMLElement | undefined;
      if (!root || (document.activeElement && root.contains(document.activeElement))) return;
      const errorField = hostErrors.value && props.formErrors?.length ? fieldFor(props.formErrors[0]!.input) : undefined;
      const target = errorField && errorField !== "form" ? errorField : (kind.value === "exclusive" ? "recipient" : "amount");
      composer.value?.focusField(target);
    });
  },
  { immediate: true },
);
// Returning from review or receiving server formErrors: focus the offending field first; otherwise restore form focus.
watch(
  () => [reviewing.value, props.settleToken] as const,
  ([isReviewing], previous) => {
    if (isReviewing || !plan.value || busy.value) return;
    const returnedFromReview = previous?.[0] === true;
    const errorField = hostErrors.value && props.formErrors?.length ? fieldFor(props.formErrors[0]!.input) : undefined;
    if (errorField && errorField !== "form") {
      void nextTick(() => {
        if (!reviewing.value && !busy.value) composer.value?.focusField(errorField);
      });
      return;
    }
    if (returnedFromReview && insideSheet) {
      void nextTick(() => {
        if (reviewing.value || busy.value) return;
        const root = composer.value?.$el as HTMLElement | undefined;
        if (!root || (document.activeElement && root.contains(document.activeElement))) return;
        composer.value?.focusField(kind.value === "exclusive" ? "recipient" : "amount");
      });
    }
  },
  { flush: "post" },
);
defineExpose({ stepTitle, canStepBack, stepBack, opening });
</script>

<template>
  <section v-if="pending" class="flare-rp-stage flare-rp-pending">
    <header class="flare-rp-intro">
      <FlareIconTile icon="clock" size="quick" />
      <div><h2>{{ t("redPacket.unknown") }}</h2><p>{{ t("redPacket.checkSend") }}</p></div>
    </header>
    <FlareDescriptionList v-if="pending.matchesCommand" variant="aligned" appearance="card" :items="[
      { key: 'recipient', label: t('redPacket.destination'), value: reviewName },
      { key: 'amount', label: t('redPacket.paymentAmount'), value: flareCurrencyAmountText(label('amount'), label('currency')) },
    ]" />
    <FlareStatusBanner v-if="error" :text="error" tone="danger" />
    <FlareButton block size="lg" :data-action-id="pending.observeAction.id" :loading="busy" :disabled="!!pending.observeAction.disabledReason"
      :label="pending.observeAction.label" @click="checkResult" />
  </section>
  <template v-else-if="plan">
    <div v-if="notes.blocks?.length" class="flare-rp-notes">
      <FlarePluginView :view="notes" embedded :busy-action-id="busyActionId" :on-action="onAction" />
    </div>
    <div v-if="error && onRefresh" class="flare-rp-refresh">
      <FlareButton size="sm" variant="text" :label="t('pluginView.refresh')" :loading="refreshing" :disabled="busy" @click="onRefresh" />
    </div>
    <FlareRedPacketReview v-if="reviewing" :amount="total" :recipient-name="recipient" :blessing="blessing" editable
      :kind-label="t(`redPacket.kind.${kind}`) + ' · ' + t('redPacket.shares', { count: draft.shareCount })"
      :group-name="kind === 'exclusive' ? destination : undefined" :amount-each="kind === 'normal' && draft.shareCount > 1 ? money(amountMinor) : undefined"
      :funding-label="label('fundingLabel') || t('redPacket.funds')" :busy="busy" :submit-label="t('redPacket.checkout', { amount: total })"
      @edit="stepBack" @submit="submit(true)" />
    <div v-else class="flare-rp-layout">
      <FlareRedPacketComposer ref="composer" :kind="kind" @update:kind="switchKind" v-model:amount="amount" v-model:count="count" v-model:greeting="greeting"
        :conversation-name="destination" :conversation-avatar="conversation?.avatarUrl" :currency-symbol="symbol"
        :kinds="plan.kinds" :currency-exponent="scale" :member-count="memberCount" :total="total" :busy="busy" :locked="!!plan.action.disabledReason"
        :error="displayIssue?.text || plan.action.disabledReason" :error-field="displayIssue?.field ?? 'form'"
        :submit-label="plan.action.label" @submit="submit()">
        <template #recipient>
          <FlareAvatar v-if="chosen" :name="chosen.name" :avatar-url="chosen.avatarUrl" :size="29" />
          <FlareButton size="sm" variant="text" :label="chosen?.name || t('redPacket.member')" :disabled="busy" @click="openPicker" />
        </template>
      </FlareRedPacketComposer>
    </div>
    <FlareBottomSheet :open="picking" :title="t('redPacket.pick')" fill @close="picking = false">
      <FlareContactPicker v-if="picking" :groups="[{ id: 'groupMembers', entries: selectable }]" :title="t('redPacket.pick')" :caption="t('redPacket.pickOne')"
        :initial-selected="chosen ? [chosen] : []" :loading="membersLoading" :error="membersError" :on-search="onMemberSearch" :on-retry="onMembersRetry"
        @select="choose" @cancel="picking = false" />
    </FlareBottomSheet>
  </template>
  <template v-else-if="review">
    <FlarePluginView v-if="notes.blocks?.length" :view="notes" embedded :busy-action-id="busyActionId" :on-action="onAction" />
    <FlareRedPacketReview :amount="reviewAmount" :recipient-name="reviewName" :group-name="reviewRecipient ? destination : undefined" :kind-label="reviewKind" :blessing="review.blessing" :submit-label="review.action.label"
      :busy="busy" :error="error" @submit="send" />
  </template>
  <section v-else-if="detail" class="flare-rp-stage">
    <FlareStatusBanner v-if="error" :text="detail.paidClaimPending ? t('redPacket.claimPendingReview') : error" :tone="detail.paidClaimPending ? 'warning' : 'danger'" />
    <RedPacketRefund v-if="refunding && detail.cancelAction" :details="detail.details" :warning="detail.cancelAction.confirm" :busy="busy" @back="stepBack" @confirm="refund" />
    <template v-else>
      <FlareRedPacketDetail :sender-name="sender.name" :sender-avatar="sender.avatarUrl" :details="detail.details" :claims="claims"
        :designated-name="designatedName" :onDeposited="detail.walletAction ? deposited : undefined" />
      <FlareButton v-if="detail.cancelAction" block size="lg" variant="tonal" :label="t('redPacket.refund')" :data-action-id="detail.cancelAction.id"
        :disabled="busy || !!detail.cancelAction.disabledReason" @click="refunding = true" />
      <FlareButton v-else-if="detail.details.status === 'closing' && onRefresh" block size="lg" variant="tonal" data-refund-refresh
        :label="t('redPacket.refreshReturn')" :loading="busy" @click="onRefresh" />
    </template>
    <FlareRedPacketOpenSheet :open="opening" :sender-name="sender.name" :sender-avatar="sender.avatarUrl" :blessing="detail.details.greeting"
      :kind-label="t(`redPacket.kind.${detail.details.kind}`)" :state="sheetState" :can-view-details="sheetState === 'error' && !busy && !!(detail.observeAction || onRefresh)"
      :message="detail.details.status === 'closing' ? t('redPacket.closing') : error" :review-on-error="sheetState === 'error'"
      @open="claim" @close="onBack?.()" @view-details="checkResult" />
  </section>
</template>

<style scoped>
.flare-rp-notes { flex: none; padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) 0; }
.flare-rp-refresh { flex: none; padding: 0 var(--flare-size-spacing-lg) var(--flare-size-spacing-sm); }
.flare-rp-layout {
  container: packet / inline-size;
  display: flex;
  flex-direction: column;
  flex: 1 1 auto;
  min-height: 0;
  width: 100%;
}
.flare-rp-stage { max-width: 480px; margin-inline: auto; display: grid; grid-template-columns: minmax(0, 1fr); gap: var(--flare-size-spacing-2xl); padding-top: var(--flare-size-spacing-sm); }
.flare-rp-stage :deep(.flare-rp-intro) {
  display: flex;
  gap: var(--flare-size-spacing-lg);
  padding: var(--flare-size-spacing-xl);
  border-radius: var(--flare-size-radius-2xl);
  background: var(--flare-color-bg-primary);
  overflow-wrap: anywhere;
}
.flare-rp-stage :deep(.flare-rp-intro h2) { font-size: var(--flare-size-font-size-3xl); margin: 0; }
.flare-rp-stage :deep(.flare-rp-intro p) { color: var(--flare-color-text-secondary); margin: var(--flare-size-spacing-xs) 0 0; }
</style>
