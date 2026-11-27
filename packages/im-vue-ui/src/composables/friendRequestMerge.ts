/**
 * 好友申请乐观占位归并（纯函数，单测覆盖）。
 *
 * 写路径两分法的 UI 侧配套：
 * - PENDING 占位（`local-*` requestId）先入列表（<16ms 反馈）；
 * - 服务端 ack 事件携带 `replacesRequestId` → 用真实记录替换占位；
 * - `im.relation.friend_request_failed` → 删除占位（回滚）；
 * - 其余按 requestId upsert，同 id 以 updatedAt/状态新者胜（不回退）。
 */

import type { FriendRequest } from "@flare-im/im-typescript-sdk";

export interface FriendRequestEventLike extends FriendRequest {
  /** ack 事件对占位的归并指针（wire: replacesRequestId）。 */
  replacesRequestId?: string;
}

export function isLocalPlaceholder(requestId: string): boolean {
  return requestId.startsWith("local-");
}

export function mergeFriendRequest(
  list: FriendRequest[],
  incoming: FriendRequestEventLike,
): FriendRequest[] {
  const { replacesRequestId, ...request } = incoming;
  let next = list;
  if (replacesRequestId) {
    next = next.filter((r) => r.requestId !== replacesRequestId);
  }
  const idx = next.findIndex((r) => r.requestId === request.requestId);
  if (idx >= 0) {
    const current = next[idx];
    // 状态不回退：占位(1) 可被任何服务端状态覆盖；已终态记录不被 PENDING 重置
    if (
      !isLocalPlaceholder(current.requestId) &&
      request.status === 1 &&
      current.status > 1
    ) {
      return next;
    }
    const copy = next.slice();
    copy[idx] = request;
    return copy;
  }
  return [request, ...next];
}

export function rollbackFriendRequest(
  list: FriendRequest[],
  failedRequestId: string,
): FriendRequest[] {
  return list.filter((r) => r.requestId !== failedRequestId);
}
