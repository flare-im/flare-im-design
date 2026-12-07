<script setup>
import { ref } from "vue";
import { FlareSteps, FlareButton } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const items = [{ title: "检查安装包" }, { title: "上传", description: "按分片续传" }, { title: "校验" }, { title: "刷新目录" }];
const current = ref(1);
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareSteps :items="items" :current="current" label="发布进度" />
      <FlareSteps :items="items" :current="2" status="error" orientation="vertical" label="失败示例">
        <template #content="{ index }"><span v-if="index === 2" class="hint">签名不匹配</span></template>
      </FlareSteps>
      <FlareButton label="下一步" size="sm" variant="secondary" :disabled="current >= items.length" @click="current++" />
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: grid; gap: 20px; width: 100%; }
.hint { font-size: 12px; color: var(--flare-color-error-text); }
</style>
