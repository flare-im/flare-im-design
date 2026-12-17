<script setup>
import { computed, ref } from "vue";
import { useData } from "vitepress";
import { FlareSteps, FlareButton } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";
const { lang } = useData();
const en = computed(() => lang.value.startsWith("en"));
const items = computed(() => en.value
  ? [{ title: "Inspect" }, { title: "Upload", description: "Resume by chunk" }, { title: "Verify" }, { title: "Refresh" }]
  : [{ title: "检查安装包" }, { title: "上传", description: "按分片续传" }, { title: "校验" }, { title: "刷新目录" }]);
const barItems = computed(() => (en.value
  ? ["Enter details", "Check files", "Review", "Result"]
  : ["填写资料", "核对文件", "审核", "结果"]).map((title) => ({ title })));
const current = ref(1);
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareSteps variant="bar" :items="barItems" :current="current" :label="en ? 'Application progress' : '申请进度'" />
      <FlareSteps :items="items" :current="current" :label="en ? 'Release progress' : '发布进度'" />
      <FlareSteps :items="items" :current="2" status="error" orientation="vertical" :label="en ? 'Failed step' : '失败示例'">
        <template #content="{ index }"><span v-if="index === 2" class="hint">{{ en ? "Signature mismatch" : "签名不匹配" }}</span></template>
      </FlareSteps>
      <FlareButton :label="en ? 'Next' : '下一步'" size="sm" variant="secondary" :disabled="current >= items.length" @click="current++" />
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: grid; gap: 20px; width: 100%; }
.hint { font-size: 12px; color: var(--flare-color-error-text); }
</style>
