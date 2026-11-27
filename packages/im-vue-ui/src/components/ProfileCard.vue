<script setup lang="ts">
/**
 * 资料卡：资料/个人状态展示 + 关系驱动的动作区
 * （可发消息→发消息；非好友→加好友；被拉黑态禁用）。
 */
import type { FriendshipCheck, UserProfile } from "@flare-im/im-typescript-sdk";
import { formatHandle } from "../composables/username";
import FlareImAvatar from "./FlareImAvatar.vue";

withDefaults(
  defineProps<{
    profile: UserProfile;
    relationship?: FriendshipCheck | null;
    remark?: string;
  }>(),
  { relationship: null, remark: "" },
);

const emit = defineEmits<{
  (e: "message"): void;
  (e: "addFriend"): void;
  (e: "editRemark"): void;
}>();
</script>

<template>
  <div class="im-profile-card">
    <div class="im-profile-card__header">
      <FlareImAvatar
        :user-id="profile.userId"
        :display-name="remark || profile.displayName || profile.nickname"
        :avatar-url="profile.avatarUrl"
        :size="56"
      />
      <div class="im-profile-card__identity">
        <span class="im-profile-card__name">
          {{ remark || profile.displayName || profile.nickname || profile.name }}
        </span>
        <span v-if="profile.username" class="im-profile-card__handle">
          {{ formatHandle(profile.username) }}
        </span>
        <span v-if="remark" class="im-profile-card__subname">
          昵称：{{ profile.nickname || profile.name }}
        </span>
        <span v-if="profile.description" class="im-profile-card__desc">
          {{ profile.description }}
        </span>
      </div>
    </div>

    <dl class="im-profile-card__fields">
      <template v-if="profile.email">
        <dt>邮箱</dt>
        <dd>{{ profile.email }}</dd>
      </template>
      <template v-if="profile.mobile">
        <dt>手机</dt>
        <dd>{{ profile.mobile }}</dd>
      </template>
      <template v-if="profile.title">
        <dt>职位</dt>
        <dd>{{ profile.title }}</dd>
      </template>
      <template v-if="profile.departmentName">
        <dt>部门</dt>
        <dd>{{ profile.departmentName }}</dd>
      </template>
    </dl>

    <div class="im-profile-card__actions">
      <button
        v-if="relationship?.canSendMessage"
        type="button"
        class="im-profile-card__btn im-profile-card__btn--primary"
        @click="emit('message')"
      >
        发消息
      </button>
      <button
        v-if="relationship && !relationship.isFriend && !relationship.isBlocked"
        type="button"
        class="im-profile-card__btn"
        @click="emit('addFriend')"
      >
        加好友
      </button>
      <button
        v-if="relationship?.isFriend"
        type="button"
        class="im-profile-card__btn"
        @click="emit('editRemark')"
      >
        设置备注
      </button>
      <span
        v-if="relationship?.isBlocked"
        class="im-profile-card__blocked"
      >
        已拉黑
      </span>
    </div>
  </div>
</template>

<style scoped>
.im-profile-card {
  display: flex;
  flex-direction: column;
  gap: 16px;
  padding: 20px;
  border-radius: 12px;
  background: var(--flare-color-bg-primary, #fff);
}
.im-profile-card__header {
  display: flex;
  gap: 14px;
  align-items: center;
}
.im-profile-card__identity {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.im-profile-card__name {
  font-size: 17px;
  font-weight: 600;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-profile-card__handle {
  font-size: 13px;
  color: var(--flare-color-text-link, #2f6bff);
}
.im-profile-card__subname,
.im-profile-card__desc {
  font-size: 12px;
  color: var(--flare-color-text-secondary, #646a73);
}
.im-profile-card__fields {
  display: grid;
  grid-template-columns: 64px 1fr;
  gap: 6px 12px;
  margin: 0;
  font-size: 13px;
}
.im-profile-card__fields dt {
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-profile-card__fields dd {
  margin: 0;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-profile-card__actions {
  display: flex;
  gap: 8px;
}
.im-profile-card__btn {
  flex: 1;
  padding: 8px 0;
  border: 1px solid var(--flare-color-border-primary, #d0d3d6);
  border-radius: 8px;
  background: var(--flare-color-bg-primary, #fff);
  font-size: 14px;
  cursor: pointer;
}
.im-profile-card__btn--primary {
  border-color: transparent;
  background: var(--flare-color-text-link, #2f6bff);
  color: #fff;
}
.im-profile-card__blocked {
  align-self: center;
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
