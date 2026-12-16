<script setup lang="ts">
/**
 * Group detail / management, flat on every width (I3–I5, R7): the group's name as the section label, one line of
 * members, the settings rows (`groupDetailSections`, untitled), and leaving last. The sheets
 * live in `FlareGroupSettingsSheets` and `FlareGroupMemberSheets`. Purely presentational: it renders the `model` and
 * emits intents; the host performs im.group.* writes and refreshes the model.
 *
 * Every management entry follows the host's answer: `model.capabilities` through `groupManagementEntries`, and each
 * member's sheet through `model.memberActions` (`groupDetailMemberActions`). The kit reads no role or owner rule.
 */
import { computed, getCurrentInstance, ref } from "vue";
import FlareGroupMemberGrid from "./FlareGroupMemberGrid.vue";
import FlareGroupMemberSheets from "./FlareGroupMemberSheets.vue";
import FlareGroupSettingsSheets from "./FlareGroupSettingsSheets.vue";
import FlareSettingsList from "../profile/FlareSettingsList.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import { useFlareI18n, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { flareMeAppCopy } from "../../utils/meMenu";
import type {
  FlareContact,
  FlareDetailExtraAction,
  FlareGroupDetailModel,
  FlareGroupJoinRequestView,
  FlareSettingsItem,
  FlareSettingsSection,
} from "../../shared/contracts";
import { groupManagementEntries, type FlareGroupJoinPolicy, type GroupManagementEntry } from "../../shared/contracts/group-permissions";
import { groupDetailSections } from "./groupDetailSections";

const props = defineProps<{
  model: FlareGroupDetailModel | null;
  loading?: boolean;
  /** Await host persistence before closing; rejection keeps the editor draft. */
  submitEdit?: (kind: "name" | "announcement" | "nickname", value: string) => Promise<void>;
  joinRequests?: FlareGroupJoinRequestView[];
  loadingJoinRequests?: boolean;
  joinRequestsError?: string;
  moreMembers?: boolean;
  inviteCode?: string;
  inviteUrl?: string;
  submitRemarkName?: (value: string) => Promise<void>;
  loadingInviteLink?: boolean;
  /** Host-backed member search state. Without a listener, the component filters the loaded members locally. */
  memberSearchLoading?: boolean;
  memberSearchError?: string;
  /** Host actions the kit cannot know about (report, an admin tool); drawn above leaving the group. */
  extraActions?: FlareDetailExtraAction[];
  /** Friends the viewer can add to the group (already-members filtered out by the host or here). */
  invitableContacts?: FlareContact[];
}>();
const emit = defineEmits<{
  (e: "back"): void;
  /** Positional `(userIds, name)` — same order as the Flutter / iOS / Compose `onOpenChat`. */
  (e: "openChat", userIds: string[], name: string): void;
  (e: "updateName", value: string): void;
  (e: "updateAnnouncement", value: string): void;
  (e: "updateMyNickname", value: string): void;
  (e: "setJoinPolicy", policy: FlareGroupJoinPolicy): void;
  (e: "toggleDiscoverable", value: boolean): void;
  (e: "toggleMuteAll", value: boolean): void;
  (e: "setFlag", key: "onlyAdminCanAtAll" | "onlyAdminCanPin" | "shareCardPermission" | "forbidGroupFriendRequests", value: boolean): void;
  (e: "requestFriend", userId: string): void;
  (e: "setNotifyMode", value: NonNullable<FlareGroupDetailModel["notifyMode"]>): void;
  (e: "loadMoreMembers"): void;
  (e: "toggleMyPinned", value: boolean): void;
  (e: "loadJoinRequests"): void;
  (e: "respondRequest", requestId: string, accept: boolean): void;
  (e: "ensureInviteLink"): void;
  /** `admin` is the role the member should have after the change: true sets admin, false revokes it. */
  (e: "promoteMember", userId: string, admin: boolean): void;
  /** `muted` is the state the member should have after the change. */
  (e: "muteMember", userId: string, muted: boolean): void;
  (e: "transferOwner", userId: string): void;
  (e: "removeMember", userId: string): void;
  (e: "loadContacts"): void;
  (e: "inviteMembers", userIds: string[]): void;
  (e: "searchMembers", query: string): void;
  /** Open the chat's history search (I6). The 查找聊天记录 row is drawn only when the host handles this. */
  (e: "searchHistory"): void;
  (e: "leave"): void;
  /** One of `extraActions` was chosen; the payload is its id. */
  (e: "extraAction", id: string): void;
}>();

const { t } = useFlareI18n();
const locale = useFlareLocaleOptional();
const instance = getCurrentInstance();
const listens = (name: string): boolean => Boolean(instance?.vnode.props?.[name]);
// The message button exists only when the host opens the chat (not inside the chat's own settings).
const canOpenChat = computed(() => listens("onOpenChat"));
// My nickname is editable when the host persists it, through `submitEdit` or the `updateMyNickname` event.
const canEditNickname = (): boolean => Boolean(props.submitEdit || listens("onUpdateMyNickname"));
const model = computed(() => props.model);
/** The management entries the host's capabilities name; nothing else is offered. */
const entries = computed(() => new Set<GroupManagementEntry>(groupManagementEntries(model.value?.capabilities)));
const can = (entry: GroupManagementEntry): boolean => entries.value.has(entry);
const groupName = computed(() => model.value?.myRemarkName || model.value?.name || t("group.title"));

const notifyLabel = computed(() => flareMeAppCopy(locale.value, "groupDetail.notifyMode"));
const notifyOptions = computed(() => ([
  { value: "all", label: flareMeAppCopy(locale.value, "groupDetail.notifyAll") },
  { value: "mentions", label: flareMeAppCopy(locale.value, "groupDetail.notifyMentions") },
  { value: "muted", label: flareMeAppCopy(locale.value, "groupDetail.notifyMuted") },
] as const).map(option => ({ ...option, disabled: model.value?.savingNotifyMode })));
const settingsSections = computed<FlareSettingsSection[]>(() => model.value
  ? groupDetailSections(model.value, {
    t,
    can,
    canEditNickname: canEditNickname(),
    canEditRemark: Boolean(props.submitRemarkName),
    requestCount: props.joinRequests?.length ?? 0,
    notifyLabel: notifyLabel.value,
    notifyDetail: notifyOptions.value.find(option => option.value === model.value?.notifyMode)?.label,
    searchHistoryLabel: listens("onSearchHistory") ? flareMeAppCopy(locale.value, "chat.searchHistory") : undefined,
  })
  : []);

const settingsSheets = ref<InstanceType<typeof FlareGroupSettingsSheets> | null>(null);
const memberSheets = ref<InstanceType<typeof FlareGroupMemberSheets> | null>(null);
/** The full roster opens from the member line's heading. */
const openRoster = () => memberSheets.value?.openRoster();

function onSettingSelect(item: FlareSettingsItem) {
  const sheets = settingsSheets.value;
  if (item.key === "notif" && model.value?.notifyMode && !model.value.savingNotifyMode) sheets?.openNotifications();
  else if (item.key === "editName" && can("editName")) sheets?.openEdit("name");
  else if (item.key === "myRemarkName" && props.submitRemarkName) sheets?.openEdit("remark");
  else if (item.key === "myNickname" && canEditNickname()) sheets?.openEdit("nickname");
  else if (item.key === "announcement") sheets?.openAnnouncement();
  else if (item.key === "searchHistory") emit("searchHistory");
  else if (item.key === "joinPolicy" && can("joinPolicy")) sheets?.openPolicy();
  else if (item.key === "joinRequests" && can("joinRequests")) {
    emit("loadJoinRequests");
    sheets?.openRequests();
  } else if (item.key === "inviteLink" && can("inviteLink")) {
    emit("ensureInviteLink");
    sheets?.openInviteLink();
  }
}
const LEAVE_KEY = "leave";
// The host's actions close the run of rows; leaving (or dissolving) follows a band as a centred red key, like signing out.
const footSections = computed<FlareSettingsSection[]>(() => [
  { items: (props.extraActions ?? []).map((action) => ({ key: `extra:${action.id}`, label: action.label, icon: action.icon, kind: "action" as const, danger: action.danger })) },
  { items: [{ key: LEAVE_KEY, label: can("dissolve") ? t("group.dissolve") : t("group.leave"), kind: "action" as const, danger: true, centered: true }] },
]);
function onFootSelect(item: FlareSettingsItem) {
  if (item.key === LEAVE_KEY) emit("leave");
  else if (item.key.startsWith("extra:")) emit("extraAction", item.key.slice("extra:".length));
}
function onSettingToggle(item: FlareSettingsItem, value: boolean) {
  if (item.key === "pin") return emit("toggleMyPinned", value);
  if (item.key === "discoverable" && can("discoverable")) emit("toggleDiscoverable", value);
  else if (item.key === "muteAll" && can("muteAll")) emit("toggleMuteAll", value);
  else if (item.key === "atAll" && can("onlyAdminCanAtAll")) emit("setFlag", "onlyAdminCanAtAll", value);
  else if (item.key === "pinPerm" && can("onlyAdminCanPin")) emit("setFlag", "onlyAdminCanPin", value);
  else if (item.key === "forbidGroupFriendRequests" && model.value?.capabilities.canManageInfo) emit("setFlag", "forbidGroupFriendRequests", value);
  else if (item.key === "shareCard" && can("shareCardPermission")) emit("setFlag", "shareCardPermission", value);
}

/** The member line previews the first members (it draws the ones that fit); the heading opens everyone. */
const MEMBER_PREVIEW_CELLS = 20;
const previewMembers = computed(() => {
  const members = model.value?.members ?? [];
  return members.slice(0, can("inviteMembers") ? MEMBER_PREVIEW_CELLS - 1 : MEMBER_PREVIEW_CELLS);
});
</script>

<template>
  <div class="flare-group-detail">
    <FlareEmptyState v-if="!model && loading" class="flare-group-detail__empty" loading :title="t('group.loading')" />
    <FlareEmptyState
      v-else-if="!model"
      class="flare-group-detail__empty"
      icon="people"
      :title="t('group.unavailable')"
      :description="t('group.unavailableHint')"
    />

    <template v-else-if="model">
      <!-- One heading over the members on every width (I3): the group's name, the count and a chevron; it opens the roster. -->
      <FlareGroupMemberGrid
        :title="groupName"
        :members="previewMembers"
        :total="model.memberCount"
        :show-add="can('inviteMembers')"
        @select="(id) => memberSheets?.openMember(id)"
        @add-member="memberSheets?.openInvite()"
        @view-all="openRoster"
      />

      <FlareSettingsList :sections="settingsSections.slice(0, 1)" @select="onSettingSelect" @toggle="onSettingToggle" />
      <div v-if="$slots['after-info']" class="flare-group-detail__slot">
        <slot name="after-info" />
      </div>
      <FlareSettingsList :sections="settingsSections.slice(1)" @select="onSettingSelect" @toggle="onSettingToggle" />

      <!-- The page's own actions close it as rows, like signing out in Me: leaving (or dissolving) last, centred and in
           red after a band, not two large filled buttons (HIG menus: destructive items last; buttons: one prominent action). -->
      <FlareSettingsList class="flare-group-detail__foot" :sections="footSections" @select="onFootSelect" />
      <div v-if="$slots.footer" class="flare-group-detail__footer">
        <slot name="footer" />
      </div>
      <div v-if="canOpenChat" class="flare-group-detail__actions">
        <FlareButton size="lg" block @click="emit('openChat', model.members.map((m) => m.id), groupName)">{{ t("group.message") }}</FlareButton>
      </div>
    </template>

    <FlareGroupSettingsSheets
      ref="settingsSheets"
      :model="model"
      :group-name="groupName"
      :can-edit-announcement="can('editAnnouncement')"
      :submit-edit="submitEdit"
      :submit-remark-name="submitRemarkName"
      :notify-label="notifyLabel"
      :notify-options="notifyOptions"
      @set-notify-mode="emit('setNotifyMode', $event)"
      :join-requests-error="joinRequestsError"
      @load-join-requests="emit('loadJoinRequests')"
      :join-requests="joinRequests"
      :loading-join-requests="loadingJoinRequests"
      :invite-code="inviteCode"
      :invite-url="inviteUrl"
      :loading-invite-link="loadingInviteLink"
      @update-name="(v) => emit('updateName', v)"
      @update-announcement="(v) => emit('updateAnnouncement', v)"
      @update-my-nickname="(v) => emit('updateMyNickname', v)"
      @set-join-policy="(p) => emit('setJoinPolicy', p)"
      @respond-request="(id, accept) => emit('respondRequest', id, accept)"
    />
    <FlareGroupMemberSheets
      ref="memberSheets"
      :model="model"
      :host-search="listens('onSearchMembers')"
      :more-members="moreMembers"
      @load-more-members="emit('loadMoreMembers')"
      :member-search-loading="memberSearchLoading"
      :member-search-error="memberSearchError"
      :invitable-contacts="invitableContacts"
      @request-friend="(id) => emit('requestFriend', id)"
      @promote-member="(id, admin) => emit('promoteMember', id, admin)"
      @mute-member="(id, muted) => emit('muteMember', id, muted)"
      @transfer-owner="(id) => emit('transferOwner', id)"
      @remove-member="(id) => emit('removeMember', id)"
      @load-contacts="emit('loadContacts')"
      @invite-members="(ids) => emit('inviteMembers', ids)"
      @search-members="(q) => emit('searchMembers', q)"
    />
  </div>
</template>

<style scoped>
/* A flat pane (I1): full-bleed rows at the 18 inset, no inset cards. */
.flare-group-detail { display: flex; flex-direction: column; min-height: 100%; }
.flare-group-detail__empty { margin: 40px auto; }
.flare-group-detail__slot { margin: 0 var(--flare-size-layout-control-pad-xmd); }
.flare-group-detail__footer { display: flex; flex-direction: column; align-items: center; gap: var(--flare-size-spacing-sm); padding: 0 var(--flare-size-spacing-lg) var(--flare-size-spacing-lg); }
.flare-group-detail__actions { position: sticky; bottom: 0; z-index: 1; margin-block-start: auto; background: var(--flare-color-bg-primary); padding: var(--flare-size-spacing-sm) var(--flare-size-layout-control-pad-xmd) max(var(--flare-size-spacing-sm), env(safe-area-inset-bottom)); }
</style>
