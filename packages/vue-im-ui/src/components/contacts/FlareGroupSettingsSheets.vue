<script setup lang="ts">
/**
 * The settings sheets of `FlareGroupDetail`: reading the announcement, editing the name / announcement / my nickname /
 * my remark, the join policy, join-request approval and the invite link. The parent opens them through the exposed
 * methods after its own capability checks.
 */
import { computed, ref, watch } from "vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareQRCard from "../profile/FlareQRCard.vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareFormSheet from "../general/FlareFormSheet.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareInput from "../general/FlareInput.vue";
import FlareRadioGroup from "../form/FlareRadioGroup.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareGroupDetailModel, FlareGroupJoinRequestView } from "../../shared/contracts";
import type { FlareGroupJoinPolicy } from "../../shared/contracts/group-permissions";
import { groupAnnouncementText, groupJoinPolicyOptions } from "./groupDetailSections";

type EditKind = "name" | "announcement" | "nickname" | "remark";

const props = defineProps<{
  model: FlareGroupDetailModel | null;
  groupName: string;
  canEditAnnouncement: boolean;
  /** Await host persistence before closing; rejection keeps the editor draft. */
  submitEdit?: (kind: "name" | "announcement" | "nickname", value: string) => Promise<void>;
  submitRemarkName?: (value: string) => Promise<void>;
  joinRequests?: FlareGroupJoinRequestView[];
  loadingJoinRequests?: boolean;
  joinRequestsError?: string;
  notifyLabel: string;
  notifyOptions: { value: NonNullable<FlareGroupDetailModel["notifyMode"]>; label: string; disabled?: boolean }[];
  inviteCode?: string;
  inviteUrl?: string;
  loadingInviteLink?: boolean;
}>();
const emit = defineEmits<{
  (e: "loadJoinRequests"): void;
  (e: "setNotifyMode", mode: NonNullable<FlareGroupDetailModel["notifyMode"]>): void;
  (e: "updateName", value: string): void;
  (e: "updateAnnouncement", value: string): void;
  (e: "updateMyNickname", value: string): void;
  (e: "setJoinPolicy", policy: FlareGroupJoinPolicy): void;
  (e: "respondRequest", requestId: string, accept: boolean): void;
}>();
const { t } = useFlareI18n();
const requests = computed(() => props.joinRequests ?? []);

// ── Edit name / announcement / nickname / remark ────────────────────────────
const editKind = ref<EditKind | null>(null);
const editDraft = ref("");
const editBusy = ref(false);
const editError = ref("");
const announcementOpen = ref(false);
watch(editKind, () => { editError.value = ""; });
const editMeta = computed(() => {
  switch (editKind.value) {
    case "announcement": return { title: t("group.editAnnouncement"), placeholder: t("group.announcement"), max: 200, multiline: true };
    case "remark": return { title: t("group.myRemarkName"), placeholder: t("group.remarkNamePlaceholder"), max: 20, multiline: false };
    case "nickname": return { title: t("group.myNickname"), placeholder: t("group.nicknamePlaceholder"), max: 20, multiline: false };
    default: return { title: t("group.editName"), placeholder: t("group.name"), max: 30, multiline: false };
  }
});
function openEdit(kind: EditKind) {
  const m = props.model;
  editKind.value = kind;
  editDraft.value = (kind === "name" ? m?.name : kind === "announcement" ? m?.announcement : kind === "remark" ? m?.myRemarkName : m?.myNickname) || "";
}
async function saveEdit() {
  const kind = editKind.value;
  const v = editDraft.value.trim();
  if (!kind || editBusy.value || (kind === "name" && !v)) return;
  editBusy.value = true;
  editError.value = "";
  try {
    if (kind === "remark") await props.submitRemarkName?.(v);
    else if (props.submitEdit) await props.submitEdit(kind, v);
    else if (kind === "name") emit("updateName", v);
    else if (kind === "announcement") emit("updateAnnouncement", v);
    else emit("updateMyNickname", v);
    editKind.value = null;
    if (kind === "announcement" && !v) announcementOpen.value = false;
  } catch (error) {
    editError.value = error instanceof Error ? error.message : t("common.operationFailed");
  } finally {
    editBusy.value = false;
  }
}
/** Members can always open the viewer. Editors start an empty announcement in the form. */
function openAnnouncement() {
  if (!props.model?.announcement && props.canEditAnnouncement) openEdit("announcement");
  else announcementOpen.value = true;
}

// ── Join policy ─────────────────────────────────────────────────────────────
const policyOpen = ref(false);
// Empty until the viewer picks one when the host does not know the current policy.
const policyDraft = ref<FlareGroupJoinPolicy | "">("");
const policyOptions = computed(() => groupJoinPolicyOptions(t));
function openPolicy() {
  policyDraft.value = props.model?.joinPolicy ?? "";
  policyOpen.value = true;
}
function savePolicy() {
  if (!policyDraft.value) return;
  emit("setJoinPolicy", policyDraft.value);
  policyOpen.value = false;
}

// ── Join requests and the invite link ───────────────────────────────────────
const requestsOpen = ref(false);
const notifyOpen = ref(false);
watch(() => props.model?.capabilities?.canManageJoinRequests, allowed => { if (!allowed) requestsOpen.value = false; });
function chooseNotification(value: string) {
  const choice = props.notifyOptions.find(option => option.value === value);
  if (!choice || choice.disabled || !props.model?.notifyMode) return;
  notifyOpen.value = false;
  if (value !== props.model.notifyMode) emit("setNotifyMode", choice.value);
}
const inviteLinkOpen = ref(false);
const copied = ref(false);
async function copyInviteCode(code = props.inviteCode) {
  if (!code) return;
  try {
    await navigator.clipboard.writeText(code);
    copied.value = true;
    setTimeout(() => (copied.value = false), 1600);
  } catch {
    /* clipboard blocked */
  }
}

defineExpose({
  openEdit,
  openAnnouncement,
  openPolicy,
  openNotifications: () => { notifyOpen.value = true; },
  openRequests: () => { requestsOpen.value = true; },
  openInviteLink: () => { inviteLinkOpen.value = true; },
});
</script>

<template>
  <FlareBottomSheet :open="announcementOpen" :title="t('group.announcement')" show-close @close="announcementOpen = false">
    <div class="flare-group-detail__sheet">
      <p class="flare-group-detail__announcement" :class="{ 'is-empty': !model?.announcement }">{{ groupAnnouncementText(model?.announcement, t) }}</p>
      <FlareButton v-if="canEditAnnouncement" variant="secondary" @click="openEdit('announcement')">
        {{ t("group.editAnnouncement") }}
      </FlareButton>
    </div>
  </FlareBottomSheet>

  <FlareFormSheet :open="editKind !== null" :title="editMeta.title" :busy="editBusy"
    :error="editError" :confirm-disabled="editKind === 'name' && !editDraft.trim()"
    :confirm-label="t('common.save')" :cancel-label="t('group.cancel')"
    @close="editKind = null" @confirm="saveEdit">
    <FlareInput v-model="editDraft" :multiline="editMeta.multiline" :placeholder="editMeta.placeholder" :max-length="editMeta.max" />
  </FlareFormSheet>

  <FlareBottomSheet :open="policyOpen" :title="t('group.joinMode')" @close="policyOpen = false">
    <div class="flare-group-detail__sheet">
      <FlareRadioGroup v-model="policyDraft" :options="policyOptions" />
      <div class="flare-group-detail__sheet-actions">
        <FlareButton size="sm" variant="secondary" @click="policyOpen = false">{{ t("group.cancel") }}</FlareButton>
        <FlareButton size="sm" :disabled="!policyDraft" @click="savePolicy">{{ t("common.save") }}</FlareButton>
      </div>
    </div>
  </FlareBottomSheet>

  <FlareBottomSheet :open="notifyOpen" :title="notifyLabel" @close="notifyOpen = false">
    <FlareRadioGroup :options="notifyOptions" :model-value="model?.notifyMode ?? ''" vertical option-layout="list" @change="chooseNotification" />
  </FlareBottomSheet>
  <FlareBottomSheet :open="requestsOpen" :title="t('group.joinRequests')" max-height="80vh" @close="requestsOpen = false">
    <div class="flare-group-detail__sheet">
      <FlareStatusBanner v-if="joinRequestsError && !loadingJoinRequests" tone="danger" :text="joinRequestsError" :action-text="t('common.retry')" @action="emit('loadJoinRequests')" />
      <div v-if="loadingJoinRequests && !requests.length" class="flare-group-detail__empty-row">{{ t("group.loading") }}</div>
      <div v-else-if="!requests.length && !joinRequestsError" class="flare-group-detail__empty-row">{{ t("group.noRequests") }}</div>
      <div v-else class="flare-group-detail__list">
        <div v-for="r in requests" :key="r.requestId" class="flare-group-detail__req">
          <FlareAvatar :user-id="r.applicantId" :display-name="r.applicantName" :avatar-url="r.avatarUrl" :local-path="r.avatarLocalPath" :size="36" />
          <div class="flare-group-detail__req-info">
            <span class="flare-group-detail__row-name">{{ r.applicantName }}</span>
            <span v-if="r.message" class="flare-group-detail__req-msg">{{ r.message }}</span>
          </div>
          <div class="flare-group-detail__req-actions">
            <FlareButton size="sm" variant="secondary" @click="emit('respondRequest', r.requestId, false)">{{ t("common.reject") }}</FlareButton>
            <FlareButton size="sm" @click="emit('respondRequest', r.requestId, true)">{{ t("group.approve") }}</FlareButton>
          </div>
        </div>
      </div>
    </div>
  </FlareBottomSheet>

  <FlareBottomSheet :open="inviteLinkOpen" :title="t('group.inviteLink')" @close="inviteLinkOpen = false">
    <div class="flare-group-detail__sheet">
      <p class="flare-group-detail__confirm">{{ t("group.inviteLinkHint") }}</p>
      <div v-if="loadingInviteLink" class="flare-group-detail__empty-row">{{ t("group.generating") }}</div>
      <template v-else-if="inviteCode">
        <FlareQRCard
          v-if="inviteUrl"
          :name="model?.name || groupName"
          :avatar-url="model?.avatarUrl"
          :avatar-local-path="model?.avatarLocalPath"
          :qr-payload="inviteUrl"
          :hint="t('group.inviteLinkHint')"
        />
        <div class="flare-group-detail__code">{{ inviteCode }}</div>
        <div class="flare-group-detail__sheet-actions">
          <FlareButton size="lg" block @click="copyInviteCode()">{{ copied ? t("group.copied") : t("group.copyCode") }}</FlareButton>
          <FlareButton size="sm" v-if="inviteUrl" block @click="copyInviteCode(inviteUrl)">{{ t("group.copyInviteLink") }}</FlareButton>
        </div>
      </template>
      <div v-else class="flare-group-detail__empty-row">{{ t("group.cannotGenerate") }}</div>
    </div>
  </FlareBottomSheet>
</template>

<style scoped>
.flare-group-detail__sheet { padding: 8px 12px 16px; display: flex; flex-direction: column; gap: var(--flare-size-spacing-2md); }
.flare-group-detail__announcement {
  margin: 0;
  color: var(--flare-color-text-primary);
  font-size: var(--flare-size-font-size-lg);
  line-height: 1.65;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
  user-select: text;
}
.flare-group-detail__announcement.is-empty { color: var(--flare-color-text-tertiary); }
.flare-group-detail__sheet-actions { display: flex; gap: 12px; }
.flare-group-detail__sheet-actions > * { flex: 1; }
.flare-group-detail__confirm { margin: 0; color: var(--flare-color-text-secondary); font-size: 14px; line-height: 1.6; }
.flare-group-detail__list { max-height: 46vh; overflow-y: auto; border-radius: var(--flare-size-radius-lg); background: var(--flare-color-bg-secondary); }
.flare-group-detail__row-name { flex: 1; min-width: 0; color: var(--flare-color-text-primary); }
.flare-group-detail__empty-row { padding: 20px; text-align: center; color: var(--flare-color-text-tertiary); font-size: 13px; }
.flare-group-detail__req { display: flex; align-items: center; gap: 12px; padding: var(--flare-size-spacing-2sm) 12px; }
.flare-group-detail__req-info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.flare-group-detail__req-msg { font-size: 12px; color: var(--flare-color-text-tertiary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-group-detail__req-actions { display: flex; gap: 8px; flex-shrink: 0; }
.flare-group-detail__code { padding: var(--flare-size-spacing-2md) 16px; border-radius: var(--flare-size-radius-lg); background: var(--flare-color-bg-secondary); text-align: center; font-size: 18px; font-weight: 700; letter-spacing: 0.08em; color: var(--flare-color-text-primary); word-break: break-all; }
</style>
