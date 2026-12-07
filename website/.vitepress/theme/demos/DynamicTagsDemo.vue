<script setup>
import { ref } from "vue";
import { FlareDynamicTags } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const hosts = ref(["im.example.com", "api.example.com"]);
const noSpaces = (value) => (/\s/.test(value) ? "不能包含空格" : null);
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareDynamicTags v-model="hosts" label="接入域名" :max="5" :validate="noSpaces" monospace placeholder="输入域名" />
      <FlareDynamicTags :model-value="['ios', 'android']" label="平台" disabled />
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: grid; gap: 16px; width: 100%; }
</style>
