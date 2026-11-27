<script setup lang="ts">
/**
 * 群成员列表：窗口化渲染 O(visible)（500+ 成员不整列表渲染），
 * 角色徽标 + 禁言态；滚动近底部触发 loadMore（游标分页）。
 */
import { computed, ref } from "vue";
import { GroupRole, type GroupMember } from "@flare-im/im-typescript-sdk";
import FlareImAvatar from "./FlareImAvatar.vue";

const ROW_HEIGHT = 52;
const OVERSCAN = 6;

const props = withDefaults(
  defineProps<{
    members: GroupMember[];
    displayNames?: Record<string, string>;
    avatarUrls?: Record<string, string>;
    hasMore?: boolean;
    /** 视口高度（px）；容器需固定高度以窗口化。 */
    height?: number;
  }>(),
  {
    displayNames: () => ({}),
    avatarUrls: () => ({}),
    hasMore: false,
    height: 480,
  },
);

const emit = defineEmits<{
  (e: "select", member: GroupMember): void;
  (e: "loadMore"): void;
}>();

const scrollTop = ref(0);

const range = computed(() => {
  const start = Math.max(
    0,
    Math.floor(scrollTop.value / ROW_HEIGHT) - OVERSCAN,
  );
  const visible = Math.ceil(props.height / ROW_HEIGHT) + OVERSCAN * 2;
  const end = Math.min(props.members.length, start + visible);
  return { start, end };
});

const visibleMembers = computed(() =>
  props.members.slice(range.value.start, range.value.end),
);

function onScroll(event: Event): void {
  const el = event.target as HTMLElement;
  scrollTop.value = el.scrollTop;
  if (
    props.hasMore &&
    el.scrollTop + el.clientHeight >= el.scrollHeight - ROW_HEIGHT * 4
  ) {
    emit("loadMore");
  }
}

function roleLabel(member: GroupMember): string {
  if (member.roles.includes(GroupRole.Owner)) return "群主";
  if (member.roles.includes(GroupRole.Admin)) return "管理员";
  return "";
}
</script>

<template>
  <div
    class="im-member-list"
    :style="{ height: `${height}px` }"
    @scroll.passive="onScroll"
  >
    <div
      class="im-member-list__spacer"
      :style="{ height: `${members.length * 52}px` }"
    >
      <div
        class="im-member-list__window"
        :style="{ transform: `translateY(${range.start * 52}px)` }"
      >
        <button
          v-for="member in visibleMembers"
          :key="member.userId"
          type="button"
          class="im-member-list__row"
          @click="emit('select', member)"
        >
          <FlareImAvatar
            :user-id="member.userId"
            :display-name="
              member.groupNickname || displayNames[member.userId]
            "
            :avatar-url="avatarUrls[member.userId]"
            :size="36"
          />
          <span class="im-member-list__name">
            {{
              member.groupNickname ||
              displayNames[member.userId] ||
              member.userId
            }}
          </span>
          <span v-if="roleLabel(member)" class="im-member-list__role">
            {{ roleLabel(member) }}
          </span>
          <span v-if="member.muted" class="im-member-list__muted">
            已禁言
          </span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.im-member-list {
  overflow-y: auto;
}
.im-member-list__spacer {
  position: relative;
}
.im-member-list__window {
  position: absolute;
  inset-inline: 0;
  top: 0;
}
.im-member-list__row {
  display: flex;
  align-items: center;
  gap: 10px;
  width: 100%;
  height: 52px;
  padding: 0 16px;
  border: 0;
  background: transparent;
  text-align: left;
  cursor: pointer;
}
.im-member-list__row:hover {
  background: var(--flare-color-bg-hover, #f2f3f5);
}
.im-member-list__name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  font-size: 14px;
  color: var(--flare-color-text-primary, #1f2329);
  text-overflow: ellipsis;
  white-space: nowrap;
}
.im-member-list__role {
  padding: 1px 6px;
  border-radius: 4px;
  background: var(--flare-color-bg-selected, #e8f0ff);
  color: var(--flare-color-text-link, #2f6bff);
  font-size: 11px;
}
.im-member-list__muted {
  font-size: 11px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
