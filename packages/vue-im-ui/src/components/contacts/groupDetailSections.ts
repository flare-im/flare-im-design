import type { FlareGroupDetailModel, FlareSettingsItem, FlareSettingsSection } from "../../shared/contracts";
import { groupJoinPolicies, type FlareGroupJoinPolicy, type GroupManagementEntry } from "../../shared/contracts/group-permissions";

type Translate = (key: string, params?: Record<string, string | number>) => string;

/** What the settings rows of `FlareGroupDetail` depend on besides the model. */
export interface GroupDetailSectionsContext {
  t: Translate;
  /** The management entries the host's capabilities name. */
  can: (entry: GroupManagementEntry) => boolean;
  canEditNickname: boolean;
  canEditRemark: boolean;
  /** Not-yet-answered join requests, shown as a badge. */
  requestCount: number;
  notifyLabel: string;
  notifyDetail?: string;
  /** 查找聊天记录 (I6), given only when the host opens the chat's history search. */
  searchHistoryLabel?: string;
}

export function groupJoinPolicyLabels(t: Translate): Record<FlareGroupJoinPolicy, string> {
  return { open: t("group.joinOpen"), approval: t("group.joinApproval"), invite: t("group.joinInvite") };
}

export function groupJoinPolicyOptions(t: Translate): { value: FlareGroupJoinPolicy; label: string }[] {
  const labels = groupJoinPolicyLabels(t);
  return groupJoinPolicies.map((value) => ({ value, label: labels[value] }));
}

export function groupAnnouncementText(announcement: string | undefined, t: Translate): string {
  return announcement || t("group.notSet");
}

/**
 * The group's settings groups, in order: the group's information, the viewer's own settings, management, permissions.
 * They are drawn as one flat run of rows (I5, R7): no titles, no bands. Each management row shows only when the host's
 * capabilities name it, and an empty group is not drawn. A setting that could not be read claims neither state.
 */
export function groupDetailSections(m: FlareGroupDetailModel, ctx: GroupDetailSectionsContext): FlareSettingsSection[] {
  const { t, can } = ctx;
  // An unknown policy reads "not set" instead of a guessed default.
  const joinPolicyLabel = m.joinPolicy ? groupJoinPolicyLabels(t)[m.joinPolicy] : t("group.notSet");
  const sections: FlareSettingsSection[] = [
    {
      separated: false,
      items: [
        // No 群成员 row: the member line's heading (the group's name) opens the roster. A manager renames from its own
        // row, as on iOS.
        {
          key: "announcement",
          label: t("group.announcement"),
          icon: "announcement",
          kind: "navigation",
          detail: groupAnnouncementText(m.announcement, t),
        },
        ...(ctx.searchHistoryLabel ? [{ key: "searchHistory", label: ctx.searchHistoryLabel, icon: "search", kind: "navigation" } as const] : []),
        ...(can("editName") ? [{ key: "editName", label: t("group.editName"), icon: "edit", kind: "navigation" } as const] : []),
      ],
    },
    {
      separated: false,
      items: [
        ...(m.myRemarkName !== undefined ? [{
          key: "myRemarkName", label: t("group.myRemarkName"), icon: "edit",
          kind: ctx.canEditRemark ? "navigation" as const : "value" as const,
          detail: m.myRemarkName || t("group.notSet"),
        }] : []),
        { key: "myNickname", label: t("group.myNickname"), icon: "edit", kind: ctx.canEditNickname ? "navigation" : "value", detail: m.myNickname || t("group.notSet") },
        { key: "notif", label: ctx.notifyLabel, icon: "notification", kind: m.notifyMode ? "navigation" : "value",
          disabled: m.savingNotifyMode, detail: ctx.notifyDetail ?? t("group.settingUnavailable") },
        m.myPinned === null
          ? { key: "pin", label: t("group.pinGroup"), icon: "pin", kind: "value", detail: t("group.settingUnavailable") }
          : { key: "pin", label: t("group.pinGroup"), icon: "pin", kind: "toggle", value: m.myPinned },
      ],
    },
  ];
  const manage: FlareSettingsItem[] = [
    ...(can("discoverable") ? [{ key: "discoverable", label: t("group.discoverable"), icon: "search", kind: "toggle", value: m.discoverable } as const] : []),
    ...(can("joinPolicy") ? [{ key: "joinPolicy", label: t("group.joinMode"), icon: "lock", kind: "navigation", detail: joinPolicyLabel } as const] : []),
    ...(can("joinRequests") ? [{ key: "joinRequests", label: t("group.joinRequests"), icon: "join-request", kind: "navigation", badge: ctx.requestCount || undefined } as const] : []),
    ...(can("muteAll") ? [{ key: "muteAll", label: t("group.muteAll"), icon: "silence", kind: "toggle", value: m.muteAll } as const] : []),
    ...(can("inviteLink") ? [{ key: "inviteLink", label: t("group.inviteLink"), icon: "link", kind: "navigation" } as const] : []),
  ];
  if (manage.length) sections.push({ separated: false, items: manage });
  const perms: FlareSettingsItem[] = [
    ...(m.forbidGroupFriendRequests !== undefined && m.capabilities.canManageInfo
      ? [{ key: "forbidGroupFriendRequests", label: t("group.forbidGroupFriendRequests"), icon: "lock", kind: "toggle", value: m.forbidGroupFriendRequests } as const]
      : []),
    ...(can("onlyAdminCanAtAll") ? [{ key: "atAll", label: t("group.onlyAdminAtAll"), icon: "mention", kind: "toggle", value: m.onlyAdminCanAtAll } as const] : []),
    ...(can("onlyAdminCanPin") ? [{ key: "pinPerm", label: t("group.onlyAdminPin"), icon: "pin", kind: "toggle", value: m.onlyAdminCanPin } as const] : []),
    ...(can("shareCardPermission") ? [{ key: "shareCard", label: t("group.shareCard"), icon: "share", kind: "toggle", value: m.shareCardPermission } as const] : []),
  ];
  if (perms.length) sections.push({ separated: false, items: perms });
  return sections;
}
