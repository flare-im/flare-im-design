<script setup lang="ts">
/**
 * 好友申请收件箱：PENDING 乐观占位（local-*）灰显、失败可重试、
 * 接受/拒绝即时反馈。角标显示走绝对计数（useFriendRequests.pendingBadge）。
 */
import { FriendRequestStatus, type FriendRequest } from "@flare-im/im-typescript-sdk";
import { isLocalPlaceholder } from "../composables/friendRequestMerge";
import FlareImAvatar from "./FlareImAvatar.vue";

withDefaults(
  defineProps<{
    requests: FriendRequest[];
    /** 当前用户 id：区分我发出/我收到。 */
    selfUserId: string;
    displayNames?: Record<string, string>;
    avatarUrls?: Record<string, string>;
    loading?: boolean;
  }>(),
  { displayNames: () => ({}), avatarUrls: () => ({}), loading: false },
);

const emit = defineEmits<{
  (e: "accept", request: FriendRequest): void;
  (e: "reject", request: FriendRequest): void;
  (e: "cancel", request: FriendRequest): void;
}>();

const statusLabel: Record<number, string> = {
  [FriendRequestStatus.Pending]: "等待验证",
  [FriendRequestStatus.Accepted]: "已添加",
  [FriendRequestStatus.Rejected]: "已拒绝",
  [FriendRequestStatus.Cancelled]: "已取消",
  [FriendRequestStatus.Expired]: "已过期",
};
</script>

<template>
  <div class="im-request-inbox">
    <div v-if="loading" class="im-request-inbox__empty">加载中…</div>
    <div v-else-if="requests.length === 0" class="im-request-inbox__empty">
      <slot name="empty">暂无好友申请</slot>
    </div>
    <div
      v-for="request in requests"
      :key="request.requestId"
      class="im-request-inbox__row"
      :class="{
        'im-request-inbox__row--pending-local': isLocalPlaceholder(
          request.requestId,
        ),
      }"
    >
      <FlareImAvatar
        :user-id="
          request.applicantUserId === selfUserId
            ? request.targetUserId
            : request.applicantUserId
        "
        :display-name="
          displayNames[
            request.applicantUserId === selfUserId
              ? request.targetUserId
              : request.applicantUserId
          ]
        "
        :avatar-url="
          avatarUrls[
            request.applicantUserId === selfUserId
              ? request.targetUserId
              : request.applicantUserId
          ]
        "
        :size="44"
      />
      <div class="im-request-inbox__body">
        <span class="im-request-inbox__name">
          {{
            displayNames[
              request.applicantUserId === selfUserId
                ? request.targetUserId
                : request.applicantUserId
            ] ||
            (request.applicantUserId === selfUserId
              ? request.targetUserId
              : request.applicantUserId)
          }}
        </span>
        <span class="im-request-inbox__message">{{ request.message }}</span>
      </div>
      <div class="im-request-inbox__actions">
        <template
          v-if="
            request.status === FriendRequestStatus.Pending &&
            request.applicantUserId !== selfUserId
          "
        >
          <button
            type="button"
            class="im-request-inbox__btn im-request-inbox__btn--primary"
            @click="emit('accept', request)"
          >
            同意
          </button>
          <button
            type="button"
            class="im-request-inbox__btn"
            @click="emit('reject', request)"
          >
            拒绝
          </button>
        </template>
        <template
          v-else-if="
            request.status === FriendRequestStatus.Pending &&
            request.applicantUserId === selfUserId
          "
        >
          <span class="im-request-inbox__status">
            {{ isLocalPlaceholder(request.requestId) ? "发送中…" : "等待验证" }}
          </span>
          <button
            v-if="!isLocalPlaceholder(request.requestId)"
            type="button"
            class="im-request-inbox__btn"
            @click="emit('cancel', request)"
          >
            取消
          </button>
        </template>
        <span v-else class="im-request-inbox__status">
          {{ statusLabel[request.status] ?? "" }}
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.im-request-inbox {
  display: flex;
  flex-direction: column;
  overflow-y: auto;
}
.im-request-inbox__row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 16px;
  transition: opacity var(--flare-transition-fast, 0.12s);
}
.im-request-inbox__row--pending-local {
  opacity: 0.6;
}
.im-request-inbox__body {
  display: flex;
  flex: 1;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.im-request-inbox__name {
  font-size: 14px;
  font-weight: 500;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-request-inbox__message {
  font-size: 12px;
  color: var(--flare-color-text-secondary, #646a73);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.im-request-inbox__actions {
  display: flex;
  align-items: center;
  gap: 8px;
}
.im-request-inbox__btn {
  padding: 4px 12px;
  border: 1px solid var(--flare-color-border-primary, #d0d3d6);
  border-radius: 6px;
  background: var(--flare-color-bg-primary, #fff);
  color: var(--flare-color-text-primary, #1f2329);
  font-size: 13px;
  cursor: pointer;
}
.im-request-inbox__btn--primary {
  border-color: transparent;
  background: var(--flare-color-text-link, #2f6bff);
  color: #fff;
}
.im-request-inbox__status {
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-request-inbox__empty {
  padding: 48px 16px;
  text-align: center;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
