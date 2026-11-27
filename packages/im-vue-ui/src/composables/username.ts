/**
 * 唯一句柄格式校验（与 Rust 核 flare-user validate_username 规则一致）：
 * 3-32 位，首字母 a-z，其余 [a-z0-9_]，大小写不敏感（归一化小写）。纯函数，单测覆盖。
 */

export interface UsernameValidation {
  ok: boolean;
  /** 归一化后的小写句柄（ok 时有效）。 */
  normalized: string;
  /** 校验失败原因（ok=false 时）。 */
  reason?: string;
}

export function normalizeUsername(raw: string): string {
  return raw.trim().replace(/^@/, "").toLowerCase();
}

export function validateUsername(raw: string): UsernameValidation {
  const u = normalizeUsername(raw);
  if (u.length < 3 || u.length > 32) {
    return { ok: false, normalized: u, reason: "句柄需 3-32 个字符" };
  }
  if (!/^[a-z]/.test(u)) {
    return { ok: false, normalized: u, reason: "句柄需以字母开头" };
  }
  if (!/^[a-z0-9_]+$/.test(u)) {
    return { ok: false, normalized: u, reason: "只能包含字母、数字和下划线" };
  }
  return { ok: true, normalized: u };
}

/** 展示形式：`@handle`（空则返回空串）。 */
export function formatHandle(username: string | undefined | null): string {
  const u = (username ?? "").trim();
  return u ? `@${u}` : "";
}
