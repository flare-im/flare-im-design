/**
 * 好友申请收件箱数据源：REST 绝对集合 + 事件流乐观归并（占位/ack/回滚）。
 * 角标计数走 badge 事件的绝对值，绝不本地增减。
 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type {
  FriendRequest,
  SendFriendRequestParams,
  Unsubscribe,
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
  send: (params: SendFriendRequestParams) => Promise<void>;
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
  const subs: Unsubscribe[] = [];

  async function reload(): Promise<void> {
    try {
      const resp = await sdk.relation.listFriendRequests({ limit: 50 });
      requests.value = resp.requests;
      error.value = null;
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
  }

  async function send(params: SendFriendRequestParams): Promise<void> {
    // PENDING 占位由 Rust 核经事件流下发（<16ms），此处只提交
    await sdk.relation.sendFriendRequest(params);
  }

  async function respond(requestId: string, accept: boolean): Promise<void> {
    await sdk.relation.respondFriendRequest(requestId, accept);
  }

  async function cancel(requestId: string): Promise<void> {
    await sdk.relation.cancelFriendRequest(requestId);
  }

  onMounted(async () => {
    await reload();
    subs.push(
      await sdk.events.onFriendRequest((payload, eventType) => {
        if (eventType === "im.relation.friend_request_failed") {
          const failed = payload as { requestId: string };
          requests.value = rollbackFriendRequest(
            requests.value,
            failed.requestId,
          );
          return;
        }
        requests.value = mergeFriendRequest(
          requests.value,
          payload as FriendRequestEventLike,
        );
      }),
    );
    subs.push(
      await sdk.events.onBadgeChanged((badge) => {
        if (badge.key === "relation.friend_request") {
          pendingBadge.value = badge.count;
        }
      }),
    );
  });

  onBeforeUnmount(() => {
    for (const off of subs.splice(0)) off();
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
