<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import {
  FlareButton, FlareIconTile, FlareProfileOverview, FlareQuickTiles,
  FlareSectionTitle, FlareSettingsNotice,
} from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

defineProps({ component: { type: String, required: true } });
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const services = computed(() => [
  { key: "files", icon: "folder", label: en.value ? "Files" : "文件" },
  { key: "contacts", icon: "people", label: en.value ? "Contacts" : "通讯录" },
  { key: "poll", icon: "poll", label: en.value ? "Polls" : "投票" },
]);
const last = ref("");
const expanded = ref(true);
</script>

<template>
  <DemoStage>
    <div class="settings">
      <FlareProfileOverview
        v-if="component === 'ProfileOverview'"
        :user="{ id: 'ivy', name: 'Ivy Chen', flareId: 'ivy_chen', signature: en ? 'Working from Shanghai' : '在上海工作' }"
        @edit="last = en ? 'Edit profile requested' : '已请求编辑资料'"
      />
      <FlareSettingsNotice
        v-else-if="component === 'SettingsNotice'"
        :text="en ? 'Only your contacts can see your updates.' : '只有好友可以看到你的动态。'"
      />
      <div v-else-if="component === 'IconTile'" class="tiles">
        <span v-for="item in services" :key="item.key">
          <FlareIconTile :icon="item.icon" />
          <FlareIconTile :icon="item.icon" size="quick" />
          {{ item.label }}
        </span>
      </div>
      <template v-else>
        <FlareSectionTitle :title="en ? 'Frequently used' : '常用服务'">
          <FlareButton
            v-if="component === 'SectionTitle'" appearance="text" size="sm"
            :label="expanded ? (en ? 'Hide' : '收起') : (en ? 'Show' : '展开')"
            :aria-expanded="expanded" @click="expanded = !expanded"
          />
        </FlareSectionTitle>
        <FlareQuickTiles v-if="expanded" :items="services" @select="last = $event.label" />
      </template>
      <p v-if="last" role="status">{{ last }}</p>
    </div>
  </DemoStage>
</template>

<style scoped>
.settings { min-width: 0; background: var(--flare-color-bg-primary); }
.settings p[role="status"] { text-align: center; color: var(--flare-color-text-secondary); }
.tiles, .tiles span { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
.tiles { flex-wrap: wrap; justify-content: space-evenly; padding: var(--flare-size-spacing-md); }
</style>
