/** 乐观占位归并/回滚（写路径两分法的 UI 侧核心逻辑）。 */

import { describe, expect, it } from "vitest";
import { FriendRequestStatus, type FriendRequest } from "@flare-im/im-typescript-sdk";
import {
  isLocalPlaceholder,
  mergeFriendRequest,
  rollbackFriendRequest,
} from "../src/composables/friendRequestMerge";

function request(overrides: Partial<FriendRequest>): FriendRequest {
  return {
    requestId: "fr_1",
    applicantUserId: "me",
    targetUserId: "peer",
    message: "hi",
    status: FriendRequestStatus.pending,
    source: 0,
    ...overrides,
  };
}

describe("mergeFriendRequest", () => {
  it("inserts a local placeholder at the top (instant pending feedback)", () => {
    const placeholder = request({ requestId: "local-123" });
    const next = mergeFriendRequest([], placeholder);
    expect(next).toHaveLength(1);
    expect(isLocalPlaceholder(next[0].requestId)).toBe(true);
  });

  it("server ack replaces the placeholder via replacesRequestId", () => {
    const list = [request({ requestId: "local-123" })];
    const ack = {
      ...request({ requestId: "fr_server_1" }),
      replacesRequestId: "local-123",
    };
    const next = mergeFriendRequest(list, ack);
    expect(next).toHaveLength(1);
    expect(next[0].requestId).toBe("fr_server_1");
  });

  it("failed event rolls back the placeholder", () => {
    const list = [
      request({ requestId: "local-123" }),
      request({ requestId: "fr_other" }),
    ];
    const next = rollbackFriendRequest(list, "local-123");
    expect(next.map((r) => r.requestId)).toEqual(["fr_other"]);
  });

  it("upserts by requestId without duplicating", () => {
    const list = [request({ requestId: "fr_1" })];
    const next = mergeFriendRequest(
      list,
      request({ requestId: "fr_1", status: FriendRequestStatus.accepted }),
    );
    expect(next).toHaveLength(1);
    expect(next[0].status).toBe(FriendRequestStatus.accepted);
  });

  it("terminal status never regresses to pending (stale echo dropped)", () => {
    const list = [
      request({ requestId: "fr_1", status: FriendRequestStatus.accepted }),
    ];
    const next = mergeFriendRequest(
      list,
      request({ requestId: "fr_1", status: FriendRequestStatus.pending }),
    );
    expect(next[0].status).toBe(FriendRequestStatus.accepted);
  });

  it("unknown ids are prepended (newest first)", () => {
    const list = [request({ requestId: "fr_1" })];
    const next = mergeFriendRequest(list, request({ requestId: "fr_2" }));
    expect(next.map((r) => r.requestId)).toEqual(["fr_2", "fr_1"]);
  });
});
