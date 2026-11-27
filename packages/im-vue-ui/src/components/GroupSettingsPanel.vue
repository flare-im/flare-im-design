<script setup lang="ts">
/**
 * 群管理面板（飞书式）：全员禁言 / 仅管理员@全员 / 仅管理员置顶 / 允许成员邀请。
 * 只读渲染当前 GroupInfo，切换开关 emit patch（服务端强制群主/管理员权限）；
 * 非管理员视角传 canManage=false 时开关只读展示。
 */
import type { GroupInfo, UpdateGroupRequest } from "@flare-im/im-typescript-sdk";

const props = withDefaults(
  defineProps<{
    group: GroupInfo;
    canManage?: boolean;
  }>(),
  { canManage: true },
);

const emit = defineEmits<{
  (e: "patch", patch: UpdateGroupRequest & { groupId: string }): void;
}>();

interface Toggle {
  key: "muteAll" | "onlyAdminCanAtAll" | "onlyAdminCanPin" | "shareCardPermission";
  label: string;
  hint: string;
  /** shareCardPermission 语义相反（关=仅管理员可邀请），单独反显。 */
  invert?: boolean;
}

const toggles: Toggle[] = [
  {
    key: "muteAll",
    label: "全员禁言",
    hint: "开启后仅群主和管理员可发言",
  },
  {
    key: "onlyAdminCanAtAll",
    label: "仅群主/管理员可 @全员",
    hint: "限制 @全员 权限",
  },
  {
    key: "onlyAdminCanPin",
    label: "仅群主/管理员可管理置顶",
    hint: "限制置顶消息权限",
  },
  {
    key: "shareCardPermission",
    label: "允许成员邀请",
    hint: "关闭后仅群主/管理员可邀请或分享群",
  },
];

function value(t: Toggle): boolean {
  return Boolean(props.group[t.key]);
}

function onToggle(t: Toggle, checked: boolean): void {
  if (!props.canManage) return;
  emit("patch", { groupId: props.group.groupId, [t.key]: checked });
}
</script>

<template>
  <div class="im-group-settings">
    <label
      v-for="toggle in toggles"
      :key="toggle.key"
      class="im-group-settings__row"
      :class="{ 'im-group-settings__row--readonly': !canManage }"
    >
      <span class="im-group-settings__text">
        <span class="im-group-settings__label">{{ toggle.label }}</span>
        <span class="im-group-settings__hint">{{ toggle.hint }}</span>
      </span>
      <input
        type="checkbox"
        class="im-group-settings__switch"
        :checked="value(toggle)"
        :disabled="!canManage"
        @change="onToggle(toggle, ($event.target as HTMLInputElement).checked)"
      />
    </label>
  </div>
</template>

<style scoped>
.im-group-settings {
  display: flex;
  flex-direction: column;
}
.im-group-settings__row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--flare-color-border-secondary, #eceef0);
  cursor: pointer;
}
.im-group-settings__row--readonly {
  cursor: default;
}
.im-group-settings__text {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.im-group-settings__label {
  font-size: 14px;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-group-settings__hint {
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-group-settings__switch {
  width: 18px;
  height: 18px;
  accent-color: var(--flare-color-text-link, #2f6bff);
}
</style>
