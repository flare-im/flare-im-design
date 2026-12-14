<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import {
  FlareActionMenu, FlareBrandLogo, FlareButton, FlareConversationListContainer,
  FlareScreenHeader, FlareStatusBanner, flareIcons,
} from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

defineProps({ component: { type: String, required: true } });
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const title = computed(() => en.value ? "Chats" : "会话");
const syncing = computed(() => en.value ? "Syncing" : "同步中");
const scope = ref("all");
const menuLabel = computed(() => en.value ? "Filter chats" : "筛选会话");
const items = computed(() => [
  { id: "all", icon: "chats", label: en.value ? "All chats" : "全部会话" },
  { id: "direct", icon: "user-round", label: en.value ? "Direct chats" : "仅单聊" },
  { id: "groups", icon: "people", label: en.value ? "Group chats" : "仅群聊" },
  { id: "muted", icon: "mute", label: en.value ? "Muted chats" : "免打扰" },
].map((item) => ({ ...item, pressed: scope.value === item.id })));
const selected = computed(() => items.value.find((item) => item.pressed));
</script>

<template>
  <DemoStage>
    <div class="inbox">
      <template v-if="component === 'SyncIndicator'">
        <FlareScreenHeader :title="title" :status="syncing" />
        <FlareStatusBanner tone="neutral" strip busy :text="syncing" />
      </template>
      <FlareScreenHeader v-else-if="component === 'ConversationScopeMenu'" :title="title">
        <template #actions>
          <FlareActionMenu :items="items" :label="menuLabel" titled @select="scope = $event">
            <FlareButton
              :label="scope === 'all' ? menuLabel : selected.label"
              :icon="flareIcons['list-filter']" appearance="text" size="sm"
            />
          </FlareActionMenu>
        </template>
      </FlareScreenHeader>
      <FlareConversationListContainer
        v-else-if="component === 'ConversationLoadingHeader'" class="loading"
        :state="{ status: 'loading' }" :label="title"
      >
        <template #header><FlareScreenHeader :title="title" /></template>
      </FlareConversationListContainer>
      <div v-else class="resting" role="note" :aria-label="en ? 'Choose a chat' : '选择会话'">
        <FlareBrandLogo class="mark" :size="46" aria-hidden="true" />
      </div>
    </div>
  </DemoStage>
</template>

<style scoped>
.inbox { width: 100%; max-width: 25rem; margin-inline: auto; }
.loading { height: 18rem; }
.resting { display: grid; place-items: center; min-height: 15rem; background: var(--flare-color-bg-secondary); }
.mark { filter: grayscale(100%); opacity: var(--flare-opacity-tint-strong); --flare-component-brand-logo-shadow: none; }
</style>
