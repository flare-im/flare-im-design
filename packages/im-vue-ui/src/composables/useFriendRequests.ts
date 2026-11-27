/**
 * 好友申请收件箱数据源：REST 绝对集合 + 事件流乐观归并（占位/ack/回滚）。
 * 角标计数走 badge 事件的绝对值，绝不本地增减。
 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type { EventSubscription } from "@flare-im/sdk";
import type {
  FriendRequest,
  RespondFriendRequestRequest,
  SendFriendRequestRequest,
} from "@flare-im/im-typescript-sdk";
import {
  mergeFriendRequest,
  rollbackFriendRequest,
  type FriendRequestEventLike,
} from "./friendRequestMerge";
import { useFlareSdk } from "./useFlareSdk";

export interface UseFriendRequests {
  requests: Ref<FriendRequest[]>;
  pendingBadge: Ref<number>;
  loading: Ref<boolean>;
  error: Ref<string | null>;
  send: (params: SendFriendRequestRequest) => Promise<void>;
  respond: (requestId: string, accept: boolean) => Promise<void>;
  cancel: (requestId: string) => Promise<void>;
  reload: () => Promise<void>;
}

export function useFriendRequests(): UseFriendRequests {
  const sdk = useFlareSdk();
  const requests = ref<FriendRequest[]>([]);
  const pendingBadge = ref(0);
  const loading = ref(true);
  const error = ref<string | null>(null);
  const subs: EventSubscription[] = [];

  async function reload(): Promise<void> {
    try {
      const resp = await sdk.im.relation.listFriendRequests({ limit: 50 });
      requests.value = resp.requests;
      error.value = null;
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
  }

  async function send(params: SendFriendRequestRequest): Promise<void> {
    // PENDING 占位由 Rust 核经事件流下发（<16ms），此处只提交
    await sdk.im.relation.sendFriendRequest(params);
  }

  async function respond(requestId: string, accept: boolean): Promise<void> {
    // shortcut: the generated RespondFriendRequestRequest lacks requestId the core reads; drop the cast once sdk-spec has it.
    await sdk.im.relation.respondFriendRequest({ requestId, accept } as RespondFriendRequestRequest);
  }

  async function cancel(requestId: string): Promise<void> {
    await sdk.im.relation.cancelFriendRequest(requestId);
  }

  onMounted(async () => {
    await reload();
    subs.push(
      sdk.im.on("im.relation.friend_request_failed", (failed) => {
        requests.value = rollbackFriendRequest(requests.value, failed.requestId);
      }),
      sdk.im.on("im.relation.friend_request_changed", (request) => {
        requests.value = mergeFriendRequest(requests.value, request as FriendRequestEventLike);
      }),
      sdk.im.on("im.relation.badge_changed", (badge) => {
        if (badge.key === "relation.friend_request") {
          pendingBadge.value = badge.count;
        }
      }),
    );
  });

  onBeforeUnmount(() => {
    for (const sub of subs.splice(0)) sub.unsubscribe();
  });

  return {
    requests,
    pendingBadge,
    loading,
    error,
    send,
    respond,
    cancel,
    reload,
  };
}
