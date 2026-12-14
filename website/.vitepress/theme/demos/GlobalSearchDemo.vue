<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareModal } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";
import GlobalSearchExample from "./GlobalSearchExample.vue";

defineProps({ component: { type: String, required: true } });
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const open = ref(false);
const selected = ref("");

function choose(item) {
  selected.value = item.title;
  open.value = false;
}
</script>

<template>
  <DemoStage>
    <div>
      <template v-if="component === 'GlobalSearchOverlay'">
        <FlareButton :label="en ? 'Open global search' : '打开全局搜索'" @click="open = true" />
        <FlareModal
          :open="open" :title="en ? 'Global search' : '全局搜索'" title-hidden
          placement="start" width="var(--flare-size-component-global-search-panel-width)"
          max-height="min(504px, 72vh)" fill :scrollable="false" :show-close="false" @close="open = false"
        >
          <GlobalSearchExample class="palette" overlay @select="choose" @cancel="open = false" />
        </FlareModal>
      </template>
      <GlobalSearchExample v-else class="page" @select="choose" />
      <p v-if="selected" role="status">{{ selected }}</p>
    </div>
  </DemoStage>
</template>

<style scoped>
.palette { flex: 1 1 0; min-height: 0; }
.page { height: 24rem; }
</style>
