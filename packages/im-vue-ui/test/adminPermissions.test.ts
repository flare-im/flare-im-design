/** 群管理员权限位工具（与 Rust 核位定义一致）。 */

import { describe, expect, it } from "vitest";
import { AdminPermission } from "../src/composables/adminPermissions";
import {
  ADMIN_PERMISSION_ALL,
  effectivePermissions,
  hasPermission,
  togglePermission,
} from "../src/composables/adminPermissions";

describe("adminPermissions", () => {
  it("a stored 0 mask grants no scoped permission, as the business core and the server read it", () => {
    expect(effectivePermissions(0)).toBe(0);
    expect(effectivePermissions(undefined)).toBe(0);
    for (const bit of [
      AdminPermission.ManageMembers,
      AdminPermission.ManageInfo,
      AdminPermission.ManageMute,
      AdminPermission.ManageJoin,
    ]) {
      expect(hasPermission(0, bit)).toBe(false);
      expect(hasPermission(undefined, bit)).toBe(false);
    }
  });

  it("unknown bits grant nothing and leave the known ones as they are", () => {
    expect(effectivePermissions(16)).toBe(0);
    expect(effectivePermissions(16 | AdminPermission.ManageMute)).toBe(AdminPermission.ManageMute);
    expect(hasPermission(16, AdminPermission.ManageMembers)).toBe(false);
  });

  it("checking a scope on an admin stored with 0 grants exactly that scope", () => {
    expect(togglePermission(0, AdminPermission.ManageJoin, true)).toBe(AdminPermission.ManageJoin);
  });

  it("explicit mask gates each permission", () => {
    const membersOnly = AdminPermission.ManageMembers;
    expect(hasPermission(membersOnly, AdminPermission.ManageMembers)).toBe(true);
    expect(hasPermission(membersOnly, AdminPermission.ManageInfo)).toBe(false);
    expect(hasPermission(membersOnly, AdminPermission.ManageMute)).toBe(false);
    expect(hasPermission(membersOnly, AdminPermission.ManageJoin)).toBe(false);
  });

  it("toggle sets and clears bits", () => {
    // start from all, remove mute
    const noMute = togglePermission(
      ADMIN_PERMISSION_ALL,
      AdminPermission.ManageMute,
      false,
    );
    expect(hasPermission(noMute, AdminPermission.ManageMute)).toBe(false);
    expect(hasPermission(noMute, AdminPermission.ManageMembers)).toBe(true);
    // add mute back
    const withMute = togglePermission(noMute, AdminPermission.ManageMute, true);
    expect(hasPermission(withMute, AdminPermission.ManageMute)).toBe(true);
  });

  it("clearing the last bit falls back to members (avoids 0=all ambiguity)", () => {
    let mask: number = AdminPermission.ManageInfo;
    mask = togglePermission(mask, AdminPermission.ManageInfo, false);
    expect(mask).toBe(AdminPermission.ManageMembers);
    // never collapses to 0 (which would mean "all")
    expect(mask).not.toBe(0);
  });

  it("ALL includes every bit", () => {
    for (const bit of [
      AdminPermission.ManageMembers,
      AdminPermission.ManageInfo,
      AdminPermission.ManageMute,
      AdminPermission.ManageJoin,
    ]) {
      expect((ADMIN_PERMISSION_ALL & bit) !== 0).toBe(true);
    }
  });
});
