<script setup lang="ts">
/**
 * The member sheets of `FlareGroupDetail`: one member's actions, the owner-transfer confirmation, the whole roster
 * (searchable) and the invite picker. Each sheet's actions follow the host's answer in `model.memberActions`
 * (`groupDetailMemberActions`); a member with nothing to do opens no sheet.
 */
import { computed, ref, watch } from "vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";
import FlareContactItem from "./FlareContactItem.vue";
import { pinnedMembers } from "./member-role";
import FlareContactList from "./FlareContactList.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareContact, FlareGroupDetailModel } from "../../shared/contracts";
import { groupDetailMemberRole, groupDetailMemberActions, type MemberRoleActionId } from "../../shared/contracts/group-permissions";

const props = defineProps<{
  model: FlareGroupDetailModel | null;
  /** The host searches members (`searchMembers`); otherwise the loaded members are filtered here. */
  hostSearch: boolean;
  memberSearchLoading?: boolean;
  moreMembers?: boolean;
  memberSearchError?: string;
  invitableContacts?: FlareContact[];
}>();
const emit = defineEmits<{
  (e: "requestFriend", userId: string): void;
  (e: "promoteMember", userId: string, admin: boolean): void;
  (e: "muteMember", userId: string, muted: boolean): void;
  (e: "transferOwner", userId: string): void;
  (e: "removeMember", userId: string): void;
  (e: "loadContacts"): void;
  (e: "inviteMembers", userIds: string[]): void;
  (e: "loadMoreMembers"): void;
  (e: "searchMembers", query: string): void;
}>();
const { t } = useFlareI18n();

// ── One member ──────────────────────────────────────────────────────────────
const memberSheet = ref<string | null>(null);
const selectedMember = computed(() => props.model?.members.find(m => m.id === memberSheet.value));
const memberIsAdmin = (id: string) => props.model?.adminIds.includes(id) ?? false;
const memberIsMuted = (id: string) => props.model?.mutedIds.includes(id) ?? false;
const actionsFor = (id: string) => (props.model ? groupDetailMemberActions(props.model, id) : []);
const canAct = (id: string) => actionsFor(id).length > 0 || Boolean(props.model?.memberActions[id]?.canRequestFriend);
const sheetActions = computed(() => (memberSheet.value ? actionsFor(memberSheet.value) : []));
const sheetLabels = computed<Record<MemberRoleActionId, string>>(() => ({
  promote: t("group.setAdmin"),
  demote: t("group.unsetAdmin"),
  mute: t("group.mute"),
  unmute: t("group.unmute"),
  transferOwner: t("group.transferOwner"),
  remove: t("group.removeMember"),
}));
function openMember(id: string) {
  if (canAct(id)) memberSheet.value = id;
}
// Each intent carries the state the viewer asked for — the one its button named — so a host
// never re-derives the direction from data that may have changed since the sheet opened.
function requestMemberFriendship() {
  const id = memberSheet.value;
  memberSheet.value = null;
  if (id && props.model?.memberActions[id]?.canRequestFriend) emit("requestFriend", id);
}
const transferTarget = ref<string | null>(null);
const transferName = computed(() => props.model?.members.find((m) => m.id === transferTarget.value)?.name || "");
function runSheetAction(action: MemberRoleActionId) {
  const id = memberSheet.value;
  memberSheet.value = null;
  if (!id) return;
  if (action === "promote" || action === "demote") emit("promoteMember", id, !memberIsAdmin(id));
  else if (action === "mute" || action === "unmute") emit("muteMember", id, !memberIsMuted(id));
  else if (action === "transferOwner") transferTarget.value = id;
  else emit("removeMember", id);
}
function confirmTransfer() {
  if (transferTarget.value) emit("transferOwner", transferTarget.value);
  transferTarget.value = null;
}

// ── Everyone, searchable ────────────────────────────────────────────────────
const membersOpen = ref(false);
const memberQuery = ref("");
watch(memberQuery, (query) => {
  if (props.hostSearch) emit("searchMembers", query);
});
const matchingMembers = computed(() => {
  const query = memberQuery.value.trim().toLocaleLowerCase();
  const members = props.model?.members ?? [];
  if (!query && props.model) return pinnedMembers(members, props.model);
  return props.hostSearch ? members : members.filter(member => member.name.toLocaleLowerCase().includes(query));
});
function openRoster() {
  memberQuery.value = "";
  membersOpen.value = true;
}
function closeRoster() {
  membersOpen.value = false;
  // Restore the unfiltered presentation through the existing search intent.
  memberQuery.value = "";
}
function onMemberListSelect(member: FlareContact) {
  if (!canAct(member.id)) return;
  // Keep the search page (including actions) alive for a member outside the first roster page.
  membersOpen.value = false;
  memberSheet.value = member.id;
}
watch([memberSheet, transferTarget], ([member, transfer]) => {
  if (!member && !transfer && !membersOpen.value) memberQuery.value = "";
});

// ── Invite ──────────────────────────────────────────────────────────────────
const inviteOpen = ref(false);
const invitePicked = ref<Set<string>>(new Set());
function openInvite() {
  invitePicked.value = new Set();
  emit("loadContacts");
  inviteOpen.value = true;
}
const invitePickedIds = computed(() => [...invitePicked.value]);
function toggleInvite(id: string) {
  const next = new Set(invitePicked.value);
  if (!next.delete(id)) next.add(id);
  invitePicked.value = next;
}
const memberIdSet = computed(() => new Set(props.model?.members.map((m) => m.id) ?? []));
const invitable = computed(() => (props.invitableContacts ?? []).filter((c) => !memberIdSet.value.has(c.id)));
function submitInvite() {
  const ids = [...invitePicked.value];
  if (!ids.length) return;
  emit("inviteMembers", ids);
  inviteOpen.value = false;
}

defineExpose({ openMember, openRoster, openInvite });
</script>

<template>
  <FlareBottomSheet :open="memberSheet !== null" :title="t('group.memberManage')" @close="memberSheet = null">
    <div class="flare-group-detail__sheet flare-group-detail__member-actions">
      <FlareContactItem v-if="selectedMember && model" :item="selectedMember" :member-role="groupDetailMemberRole(model, selectedMember.id)" />
      <FlareButton size="sm" v-if="memberSheet && model?.memberActions[memberSheet]?.canRequestFriend" variant="secondary" block
        @click="requestMemberFriendship">{{ t("relationActionBar.add") }}</FlareButton>
      <FlareButton size="sm"
        v-for="entry in sheetActions"
        :key="entry.action"
        :variant="entry.action === 'remove' ? 'danger' : 'secondary'"
        block
        @click="runSheetAction(entry.action)"
      >{{ sheetLabels[entry.action] }}</FlareButton>
    </div>
  </FlareBottomSheet>

  <FlareBottomSheet :open="transferTarget !== null" :title="t('group.transferOwner')" @close="transferTarget = null">
    <div class="flare-group-detail__sheet">
      <p class="flare-group-detail__confirm">{{ t("group.transferConfirm", { name: transferName }) }}</p>
      <div class="flare-group-detail__sheet-actions">
        <FlareButton size="sm" variant="secondary" @click="transferTarget = null">{{ t("group.cancel") }}</FlareButton>
        <FlareButton size="sm" variant="danger" @click="confirmTransfer">{{ t("group.confirmTransfer") }}</FlareButton>
      </div>
    </div>
  </FlareBottomSheet>

  <FlareBottomSheet :open="membersOpen" :title="t('group.membersTitle', { count: model?.memberCount ?? 0 })" max-height="80vh" @close="closeRoster">
    <div class="flare-group-detail__sheet">
      <FlareSearchBar v-model="memberQuery" committed-only :placeholder="t('group.searchMembers')" :loading="memberSearchLoading" />
      <div class="flare-group-detail__members" :class="{ 'has-state': memberSearchError || !matchingMembers.length }">
        <FlareEmptyState v-if="memberSearchError && !moreMembers" role="alert" tone="error" icon="warning" :title="memberSearchError" :action-text="hostSearch ? t('common.retry') : undefined" @action="emit('searchMembers', memberQuery)" />
        <FlareEmptyState v-else-if="memberSearchLoading && !matchingMembers.length" loading :title="t('common.loading')" />
        <template v-else-if="matchingMembers.length">
          <FlareContactList :items="matchingMembers" :roles="model ?? undefined" :indexed="false" @select="onMemberListSelect" />
          <FlareButton v-if="moreMembers || memberSearchError" variant="quiet" :loading="memberSearchLoading"
            :label="memberSearchError ? t('common.retry') : t('common.loadMore')" @click="emit('loadMoreMembers')" />
        </template>
        <FlareEmptyState v-else icon="search" :title="t('group.noMatchingMembers')" :action-text="memberQuery.trim() ? t('searchBar.clear') : undefined" @action="memberQuery = ''" />
      </div>
    </div>
  </FlareBottomSheet>

  <FlareBottomSheet :open="inviteOpen" :title="t('group.invite')" max-height="80vh" @close="inviteOpen = false">
    <div class="flare-group-detail__sheet">
      <div class="flare-group-detail__list">
        <FlareContactList
          v-if="invitable.length"
          :items="invitable"
          :indexed="false"
          selectable
          :selected-ids="invitePickedIds"
          @toggle-select="toggleInvite"
        />
        <div v-else class="flare-group-detail__empty-row">{{ t("group.inviteEmpty") }}</div>
      </div>
      <div class="flare-group-detail__sheet-actions">
        <FlareButton size="sm" variant="secondary" @click="inviteOpen = false">{{ t("group.cancel") }}</FlareButton>
        <FlareButton size="sm" :disabled="!invitePicked.size" @click="submitInvite">{{ t("group.invite") }}</FlareButton>
      </div>
    </div>
  </FlareBottomSheet>
</template>

<style scoped>
.flare-group-detail__sheet { padding: 8px 12px 16px; display: flex; flex-direction: column; gap: var(--flare-size-spacing-2md); }
.flare-group-detail__sheet-actions { display: flex; gap: 12px; }
.flare-group-detail__sheet-actions > * { flex: 1; }
.flare-group-detail__member-actions { gap: var(--flare-size-spacing-2sm); }
.flare-group-detail__confirm { margin: 0; color: var(--flare-color-text-secondary); font-size: 14px; line-height: 1.6; }
.flare-group-detail__list { max-height: 46vh; overflow-y: auto; border-radius: var(--flare-size-radius-lg); background: var(--flare-color-bg-secondary); }
.flare-group-detail__members { display: flex; flex-direction: column; height: min(56vh, 520px); min-height: 0; border-radius: var(--flare-size-radius-lg); background: var(--flare-color-bg-secondary); overflow: hidden; }
.flare-group-detail__members .flare-contact-list { flex: 1; min-height: 0; }
.flare-group-detail__members.has-state { height: auto; min-height: calc(var(--flare-size-layout-touch-target) * 3); }
.flare-group-detail__empty-row { padding: 20px; text-align: center; color: var(--flare-color-text-tertiary); font-size: 13px; }
</style>
