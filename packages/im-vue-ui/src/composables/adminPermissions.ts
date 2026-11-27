/**
 * 群管理员权限位工具（飞书群管理员权限范围）。纯函数，单测覆盖。
 * 与 Rust 核 / sdk-spec 位定义一致：1=成员 2=资料 4=禁言 8=审批。已存的管理员掩码里，0 与未知位
 * 都没有分项权限（与社交 SDK 的能力规则、服务端判定一致）；只有授予请求里的 0 表示全权，
 * 所以编辑结果永远不交出 0。
 */

/** The admin permission bits a grant names (the server's and sdk-spec's bits; the SDK exports no constant for them). */
export const AdminPermission = {
  ManageMembers: 1,
  ManageInfo: 2,
  ManageMute: 4,
  ManageJoin: 8,
} as const;
export type AdminPermission = (typeof AdminPermission)[keyof typeof AdminPermission];

/** Every known bit. */
export const ADMIN_PERMISSION_ALL = 15;

export interface AdminPermissionItem {
  bit: AdminPermission;
  label: string;
  hint: string;
}

export const ADMIN_PERMISSION_ITEMS: AdminPermissionItem[] = [
  { bit: AdminPermission.ManageMembers, label: "成员管理", hint: "邀请/移除成员、邀请链接" },
  { bit: AdminPermission.ManageInfo, label: "群资料管理", hint: "改群名/头像/公告/群设置" },
  { bit: AdminPermission.ManageMute, label: "禁言管理", hint: "禁言成员" },
  { bit: AdminPermission.ManageJoin, label: "入群审批", hint: "处理入群申请" },
];

/** 已存的管理员掩码里有效的权限位：只认已知的四位，0 就是没有分项权限。 */
export function effectivePermissions(mask: number | undefined): number {
  return (mask ?? 0) & ADMIN_PERMISSION_ALL;
}

export function hasPermission(mask: number | undefined, bit: AdminPermission): boolean {
  return (effectivePermissions(mask) & bit) !== 0;
}

/**
 * 切换一个权限位，返回新掩码。若结果为 0（清空最后一位）则回退为「仅成员管理」：授予请求里的 0
 * 表示全权，交出 0 就会把「什么都不勾」变成全部权限。
 */
export function togglePermission(
  mask: number,
  bit: AdminPermission,
  checked: boolean,
): number {
  const base = effectivePermissions(mask);
  const next = checked ? base | bit : base & ~bit;
  return next === 0 ? AdminPermission.ManageMembers : next;
}

