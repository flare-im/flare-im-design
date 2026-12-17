import { groupDetailMemberRole, type GroupDetailMemberState, type GroupMemberRole } from "../../shared/contracts/group-permissions";
import type { FlareContact } from "../../shared/contracts";
import type { FlareI18nContext } from "../../shared/i18n/useFlareI18n";

export type MemberRoles = Pick<GroupDetailMemberState, "ownerId" | "adminIds">;

export function memberRank(role?: GroupMemberRole) {
  return role === "owner" ? 0 : role === "admin" ? 1 : 2;
}

// Stable within each rank so the server's join order survives pagination.
export function pinnedMembers(members: FlareContact[], roles: MemberRoles) {
  const rank = (member: FlareContact) => memberRank(groupDetailMemberRole(roles, member.id));
  return [...members].sort((a, b) => rank(a) - rank(b));
}

/** Bind the existing tag and give the row a single spoken name. */
export function memberIdentity(t: FlareI18nContext["t"], name: string, role?: GroupMemberRole) {
  if (!role || role === "member") return { name };
  const owner = role === "owner";
  const label = t(owner ? "group.owner" : "group.admin");
  const tone: "brand" | "neutral" = owner ? "brand" : "neutral";
  return {
    name: t("group.memberNameRole", { name, role: label }),
    tag: { label, tone },
    badge: t(owner ? "groupOwnerBadge" : "groupAdminBadge"),
  };
}
