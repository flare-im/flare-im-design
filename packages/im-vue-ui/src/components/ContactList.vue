<script setup lang="ts">
/**
 * 通讯录列表 + 字母分组索引。名字是社交 SDK 给的 `contact.name`（核心按备注、资料名出名，从不用 id），
 * 由 Kit 的 `flareDisplayNameText` 写成文字；没有名字的人显示 Kit 的「用户 9876」/「未知用户」。
 * 数据由 useContacts / 上层喂入（缓存首屏 <200ms 的取数责任在 composable）。
 */
import { computed } from "vue";
import type { Contact } from "@flare-im/im-typescript-sdk";
import { contactNameText } from "./contactName";
import FlareImAvatar from "./FlareImAvatar.vue";

const props = withDefaults(
  defineProps<{
    contacts: Contact[];
    loading?: boolean;
    avatarUrls?: Record<string, string>;
  }>(),
  { loading: false, avatarUrls: () => ({}) },
);

const emit = defineEmits<{
  (e: "select", contact: Contact): void;
}>();

const names = computed(() => new Map(props.contacts.map((contact) => [contact, contactNameText(contact)])));

function displayName(contact: Contact): string {
  return names.value.get(contact) ?? "";
}

function sectionKey(name: string): string {
  const ch = name.trim().charAt(0).toUpperCase();
  return /[A-Z]/.test(ch) ? ch : "#";
}

const sections = computed(() => {
  const map = new Map<string, Contact[]>();
  const sorted = [...props.contacts].sort((a, b) =>
    displayName(a).localeCompare(displayName(b), "zh-Hans-CN"),
  );
  for (const contact of sorted) {
    const key = sectionKey(displayName(contact));
    const bucket = map.get(key);
    if (bucket) bucket.push(contact);
    else map.set(key, [contact]);
  }
  return [...map.entries()]
    .sort(([a], [b]) => (a === "#" ? 1 : b === "#" ? -1 : a.localeCompare(b)))
    .map(([key, items]) => ({ key, items }));
});
</script>

<template>
  <div class="im-contact-list">
    <div v-if="loading" class="im-contact-list__empty">加载中…</div>
    <div v-else-if="contacts.length === 0" class="im-contact-list__empty">
      <slot name="empty">还没有好友，去搜索添加吧</slot>
    </div>
    <template v-else>
      <section v-for="section in sections" :key="section.key">
        <header class="im-contact-list__section">{{ section.key }}</header>
        <button
          v-for="contact in section.items"
          :key="contact.friendUserId"
          type="button"
          class="im-contact-list__row"
          @click="emit('select', contact)"
        >
          <FlareImAvatar
            :user-id="contact.friendUserId"
            :display-name="displayName(contact)"
            :avatar-url="avatarUrls[contact.friendUserId]"
            :size="40"
          />
          <span class="im-contact-list__name">
            {{ displayName(contact) }}
            <i v-if="contact.starred" class="im-contact-list__star">★</i>
          </span>
        </button>
      </section>
    </template>
  </div>
</template>

<style scoped>
.im-contact-list {
  display: flex;
  flex-direction: column;
  overflow-y: auto;
}
.im-contact-list__section {
  position: sticky;
  top: 0;
  padding: 4px 16px;
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
  background: var(--flare-color-bg-secondary, #f7f8fa);
}
.im-contact-list__row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 16px;
  border: 0;
  background: transparent;
  text-align: left;
  cursor: pointer;
  transition: background var(--flare-transition-fast, 0.12s);
}
.im-contact-list__row:hover {
  background: var(--flare-color-bg-hover, #f2f3f5);
}
.im-contact-list__name {
  font-size: 14px;
  color: var(--flare-color-text-primary, #1f2329);
}
.im-contact-list__star {
  margin-left: 4px;
  font-style: normal;
  color: #f59e0b;
}
.im-contact-list__empty {
  padding: 48px 16px;
  text-align: center;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
