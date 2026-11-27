<script setup lang="ts">
/**
 * 群管理员权限编辑（飞书群管理员权限范围）：勾选授予的管理范围，
 * emit 新的权限位掩码，供 setGroupMemberRoles({ roles:[ADMIN], adminPermissions }) 使用。
 * 群主视角编辑某成员的管理员权限；不涉及取数（数据由上层喂入）。
 */
import {
  ADMIN_PERMISSION_ITEMS,
  hasPermission,
  togglePermission,
} from "../composables/adminPermissions";
import type { AdminPermission } from "../composables/adminPermissions";

const props = withDefaults(
  defineProps<{
    /** 当前已存的权限掩码；0 与未知位都没有分项权限，显示为不勾选。 */
    modelValue: number;
    disabled?: boolean;
  }>(),
  { disabled: false },
);

const emit = defineEmits<{
  (e: "update:modelValue", mask: number): void;
}>();

function onToggle(bit: AdminPermission, checked: boolean): void {
  if (props.disabled) return;
  emit("update:modelValue", togglePermission(props.modelValue, bit, checked));
}
</script>

<template>
  <div class="im-admin-perms">
    <label
      v-for="item in ADMIN_PERMISSION_ITEMS"
      :key="item.bit"
      class="im-admin-perms__row"
      :class="{ 'im-admin-perms__row--disabled': disabled }"
    >
      <span class="im-admin-perms__text">
        <span class="im-admin-perms__label">{{ item.label }}</span>
        <span class="im-admin-perms__hint">{{ item.hint }}</span>
      </span>
      <input
        type="checkbox"
        class="im-admin-perms__switch"
        :checked="hasPermission(modelValue, item.bit)"
        :disabled="disabled"
        @change="onToggle(item.bit, ($event.target as HTMLInputElement).checked)"
      />
    </label>
  </div>
</template>

<style scoped>
.im-admin-perms {
  display: flex;
  flex-direction: column;
}
.im-admin-perms__row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 10px 16px;
  border-bottom: 1px solid var(--flare-color-border-secondary, #eceef0);
  cursor: pointer;
}
.im-admin-perms__row--disabled {
  cursor: default;
  opacity: 0.6;
}
.im-admin-perms__text {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.im-admin-perms__label {
  font-size: 14px;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-admin-perms__hint {
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-admin-perms__switch {
  width: 18px;
  height: 18px;
  accent-color: var(--flare-color-text-link, #2f6bff);
}
</style>
