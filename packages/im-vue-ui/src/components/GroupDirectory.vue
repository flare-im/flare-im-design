<script setup lang="ts">
/** 群目录：我的群列表 + 入群申请角标；解散/加群策略徽标。 */
import { GroupStatus, JoinPolicy, type GroupInfo } from "@flare-im/im-typescript-sdk";
import FlareImAvatar from "./FlareImAvatar.vue";

withDefaults(
  defineProps<{
    groups: GroupInfo[];
    joinRequestBadge?: number;
    loading?: boolean;
  }>(),
  { joinRequestBadge: 0, loading: false },
);

const emit = defineEmits<{
  (e: "select", group: GroupInfo): void;
  (e: "openJoinRequests"): void;
}>();

const policyLabel: Record<number, string> = {
  [JoinPolicy.InviteOnly]: "仅邀请",
  [JoinPolicy.Approval]: "需审批",
  [JoinPolicy.Open]: "开放",
};
</script>

<template>
  <div class="im-group-directory">
    <button
      v-if="joinRequestBadge > 0"
      type="button"
      class="im-group-directory__inbox"
      @click="emit('openJoinRequests')"
    >
      入群申请
      <span class="im-group-directory__badge">{{ joinRequestBadge }}</span>
    </button>

    <div v-if="loading" class="im-group-directory__empty">加载中…</div>
    <div v-else-if="groups.length === 0" class="im-group-directory__empty">
      <slot name="empty">还没有群组</slot>
    </div>
    <button
      v-for="group in groups"
      :key="group.groupId"
      type="button"
      class="im-group-directory__row"
      @click="emit('select', group)"
    >
      <FlareImAvatar
        :user-id="group.groupId"
        :display-name="group.displayName || group.name"
        :avatar-url="group.avatarUrl"
        :size="40"
      />
      <span class="im-group-directory__body">
        <span class="im-group-directory__name">
          {{ group.displayName || group.name }}
          <em
            v-if="group.status === GroupStatus.Dissolved"
            class="im-group-directory__dissolved"
            >已解散</em
          >
        </span>
        <span class="im-group-directory__meta">
          {{ group.memberCount }} 人
          <template v-if="policyLabel[group.joinPolicy]">
            · {{ policyLabel[group.joinPolicy] }}
          </template>
        </span>
      </span>
    </button>
  </div>
</template>

<style scoped>
.im-group-directory {
  display: flex;
  flex-direction: column;
  overflow-y: auto;
}
.im-group-directory__inbox {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin: 8px 16px;
  padding: 10px 14px;
  border: 0;
  border-radius: 8px;
  background: var(--flare-color-bg-secondary, #f7f8fa);
  font-size: 14px;
  cursor: pointer;
}
.im-group-directory__badge {
  min-width: 20px;
  padding: 1px 6px;
  border-radius: 10px;
  background: #f04438;
  color: #fff;
  font-size: 12px;
  text-align: center;
}
.im-group-directory__row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 16px;
  border: 0;
  background: transparent;
  text-align: left;
  cursor: pointer;
}
.im-group-directory__row:hover {
  background: var(--flare-color-bg-hover, #f2f3f5);
}
.im-group-directory__body {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.im-group-directory__name {
  font-size: 14px;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-group-directory__dissolved {
  margin-left: 6px;
  font-size: 11px;
  font-style: normal;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-group-directory__meta {
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-group-directory__empty {
  padding: 48px 16px;
  text-align: center;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
