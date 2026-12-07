<script setup>
import { ref } from "vue";
import { FlareTreeSelect } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const nodes = [
  { key: "im", label: "消息", children: [{ key: "im.list", label: "消息列表" }, { key: "im.audit", label: "内容审核" }] },
  { key: "users", label: "用户", children: [{ key: "users.list", label: "用户列表" }] },
];
const one = ref(null);
const many = ref([]);
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareTreeSelect v-model="one" :nodes="nodes" placeholder="选择页面" clearable />
      <FlareTreeSelect v-model="many" :nodes="nodes" placeholder="选择多个页面" multiple filterable clearable />
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: grid; gap: 14px; padding-bottom: 180px; width: 100%; max-width: 320px; }
</style>
