<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareSearchPanel } from "@flareim/design-vue/components";

defineProps({ overlay: Boolean });
const emit = defineEmits(["select", "cancel"]);
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const filters = computed(() => en.value
  ? { all: "All", contact: "Contacts", group: "Groups" }
  : { all: "全部", contact: "好友", group: "群聊" });
const recent = computed(() => [
  { id: "ivy", kind: "contact", title: "Ivy Chen" },
  { id: "leo", kind: "contact", title: "Leo Wang" },
  { id: "design", kind: "group", title: en.value ? "Design review" : "设计评审" },
]);
const otherContacts = ["Alex", "Grace", "Jia", "Lily", "Max", "Noah", "Ray", "Sue"]
  .map(name => ({ id: name.toLowerCase(), kind: "contact", title: `${name} Chen` }));
const overviewLimit = 8;
const idleGroups = computed(() => [{
  kind: "conversation",
  label: en.value ? "Recent chats" : "最近会话",
  items: recent.value.map((item) => ({
    id: item.id, title: item.title, kind: "conversation", group: item.kind === "group",
    target: { conversationId: item.id },
  })),
}, {
  kind: "action",
  label: en.value ? "Quick access" : "快捷入口",
  items: [{ id: "add", kind: "action", title: en.value ? "Add friend" : "添加好友", icon: "person-add" }],
}]);
const criteria = ref({ query: "", filterId: "all" });
const snapshot = computed(() => {
  const { query, filterId } = criteria.value;
  if (!query) return { criteria: criteria.value, state: "idle", groups: [] };
  const term = query.toLowerCase();
  const matches = [...recent.value, ...otherContacts]
    .filter(item => item.title.toLowerCase().includes(term));
  const groups = ["contact", "group"]
    .filter((kind) => filterId === "all" || filterId === kind)
    .map((kind) => {
      const items = matches.filter(item => item.kind === kind);
      const hasMore = filterId === "all" && items.length > overviewLimit;
      return { kind, label: filters.value[kind], items: hasMore ? items.slice(0, overviewLimit) : items, hasMore };
    })
    .filter((group) => group.items.length);
  return { criteria: criteria.value, state: "success", groups };
});
</script>

<template>
  <div>
    <FlareSearchPanel
      :layout="overlay ? 'palette' : 'page'" :autofocus="overlay" require-query
      :filters="filters" :snapshot="snapshot" :idle-groups="idleGroups"
      @search="criteria = $event" @idle="criteria = $event" @open="emit('select', $event)"
      v-on="overlay ? { cancel: () => emit('cancel') } : {}"
    />
  </div>
</template>
