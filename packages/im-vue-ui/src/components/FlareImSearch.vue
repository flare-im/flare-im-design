<script setup lang="ts">
/**
 * 社交搜索：本地前缀即时（<16ms，好友缓存内存过滤）+
 * 服务端模糊 300ms debounce 双通道，结果分区展示。
 */
import { computed, onBeforeUnmount, ref, watch } from "vue";
import type { Contact, UserProfile } from "@flare-im/im-typescript-sdk";
import { useFlareSdk } from "../composables/useFlareSdk";
import FlareImAvatar from "./FlareImAvatar.vue";

const props = withDefaults(
  defineProps<{
    /** 本地即时通道数据（通讯录缓存）。 */
    contacts: Contact[];
    displayNames?: Record<string, string>;
    placeholder?: string;
    debounceMs?: number;
  }>(),
  {
    displayNames: () => ({}),
    placeholder: "搜索用户",
    debounceMs: 300,
  },
);

const emit = defineEmits<{
  (e: "selectContact", contact: Contact): void;
  (e: "selectUser", user: UserProfile): void;
}>();

const sdk = useFlareSdk();
const keyword = ref("");
const remote = ref<UserProfile[]>([]);
const searching = ref(false);
let timer: ReturnType<typeof setTimeout> | null = null;
let generation = 0;

/** 本地前缀即时通道：备注/展示名/ID 前缀匹配，主线程内存过滤。 */
const localHits = computed(() => {
  const kw = keyword.value.trim().toLowerCase();
  if (!kw) return [];
  return props.contacts
    .filter((c) => {
      const name = (
        c.remark ||
        props.displayNames[c.friendUserId] ||
        c.friendUserId
      ).toLowerCase();
      return name.startsWith(kw) || c.friendUserId.startsWith(kw);
    })
    .slice(0, 20);
});

watch(keyword, (kw) => {
  if (timer) clearTimeout(timer);
  const trimmed = kw.trim();
  if (!trimmed) {
    remote.value = [];
    searching.value = false;
    return;
  }
  searching.value = true;
  const myGeneration = ++generation;
  timer = setTimeout(async () => {
    try {
      const hits = await sdk.im.user.searchUsers({ keyword: trimmed, limit: 20 });
      if (myGeneration === generation) remote.value = hits;
    } catch {
      if (myGeneration === generation) remote.value = [];
    } finally {
      if (myGeneration === generation) searching.value = false;
    }
  }, props.debounceMs);
});

onBeforeUnmount(() => {
  if (timer) clearTimeout(timer);
  generation++;
});
</script>

<template>
  <div class="im-search">
    <input
      v-model="keyword"
      class="im-search__input"
      type="search"
      :placeholder="placeholder"
    />
    <div v-if="keyword.trim()" class="im-search__results">
      <template v-if="localHits.length">
        <header class="im-search__section">我的好友</header>
        <button
          v-for="contact in localHits"
          :key="`c-${contact.friendUserId}`"
          type="button"
          class="im-search__row"
          @click="emit('selectContact', contact)"
        >
          <FlareImAvatar
            :user-id="contact.friendUserId"
            :display-name="contact.remark || displayNames[contact.friendUserId]"
            :size="32"
          />
          <span>{{
            contact.remark ||
            displayNames[contact.friendUserId] ||
            contact.friendUserId
          }}</span>
        </button>
      </template>
      <header class="im-search__section">
        全部用户
        <span v-if="searching" class="im-search__hint">搜索中…</span>
      </header>
      <button
        v-for="user in remote"
        :key="`u-${user.userId}`"
        type="button"
        class="im-search__row"
        @click="emit('selectUser', user)"
      >
        <FlareImAvatar
          :user-id="user.userId"
          :display-name="user.displayName || user.nickname"
          :avatar-url="user.avatarUrl"
          :size="32"
        />
        <span>{{ user.displayName || user.nickname || user.name }}</span>
      </button>
      <div
        v-if="!searching && remote.length === 0 && localHits.length === 0"
        class="im-search__empty"
      >
        未找到相关用户
      </div>
    </div>
  </div>
</template>

<style scoped>
.im-search {
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.im-search__input {
  padding: 8px 12px;
  border: 1px solid var(--flare-color-border-primary, #d0d3d6);
  border-radius: 8px;
  font-size: 14px;
  outline: none;
}
.im-search__input:focus {
  border-color: var(--flare-color-border-selected, #2f6bff);
}
.im-search__results {
  display: flex;
  flex-direction: column;
  max-height: 360px;
  overflow-y: auto;
}
.im-search__section {
  padding: 6px 4px;
  font-size: 12px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-search__hint {
  margin-left: 8px;
}
.im-search__row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 6px 4px;
  border: 0;
  background: transparent;
  font-size: 14px;
  text-align: left;
  cursor: pointer;
}
.im-search__row:hover {
  background: var(--flare-color-bg-hover, #f2f3f5);
}
.im-search__empty {
  padding: 24px;
  text-align: center;
  font-size: 13px;
  color: var(--flare-color-text-tertiary, #8a919f);
}
</style>
