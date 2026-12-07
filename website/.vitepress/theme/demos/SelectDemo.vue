<script setup>
import { ref } from "vue";
import { FlareSelect } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const v = ref("");
const many = ref(["zh"]);
const port = ref(443);
const tags = ref([]);
const grouped = [
  { value: 80, label: "HTTP 80" },
  { type: "group", key: "tls", label: "TLS", children: [{ value: 443, label: "HTTPS 443" }, { value: 8443, label: "8443" }] },
];
const opts = [
  { value: "zh", label: "简体中文" },
  { value: "en", label: "English" },
  { value: "ja", label: "日本語" },
  { value: "ko", label: "한국어(即将支持)", disabled: true },
];
</script>
<template>
  <DemoStage>
    <div class="stage">
      <FlareSelect v-model="v" :options="opts" placeholder="选择语言" clearable tooltip="界面语言" />
      <FlareSelect v-model="many" :options="opts" placeholder="多选" multiple clearable />
      <FlareSelect v-model="port" :options="grouped" aria-label="端口" />
      <FlareSelect v-model="tags" :options="opts" placeholder="可搜索、可新建" multiple filterable tag />
      <FlareSelect model-value="" :options="[]" placeholder="加载中" loading />
      <p class="hint">当前:{{ v || "（未选）" }}</p>
    </div>
  </DemoStage>
</template>
<style scoped>
.stage { display: flex; flex-direction: column; align-items: center; gap: 14px; padding: 40px 24px 100px; border-radius: 14px; background: var(--flare-color-bg-secondary); }
.hint { margin: 0; font-size: 13px; color: var(--flare-color-text-tertiary); }
</style>
