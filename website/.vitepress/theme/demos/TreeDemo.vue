<script setup>
import { ref } from "vue";
import { FlareTree } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const nodes = [
  { key: "im", label: "消息", children: [{ key: "im.list", label: "消息列表" }, { key: "im.audit", label: "内容审核", description: "需要审核权限" }] },
  { key: "users", label: "用户", children: [{ key: "users.list", label: "用户列表" }, { key: "users.ban", label: "封禁", disabled: true }] },
];
const selected = ref("im.list");
const checked = ref(["im.list"]);
const open = ref(["im", "users"]);
</script>
<template>
  <DemoStage>
    <div class="grid">
      <FlareTree v-model:selected-key="selected" v-model:expanded-keys="open" :nodes="nodes" label="菜单" />
      <FlareTree v-model:checked-keys="checked" v-model:expanded-keys="open" :nodes="nodes" checkable label="可见页面" />
    </div>
  </DemoStage>
</template>
<style scoped>
.grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 20px; width: 100%; }
</style>
