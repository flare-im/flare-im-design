<script setup>
import { ref } from "vue";
import { FlareDatePicker } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const d = ref("2026-07-16");
const at = ref(null);
const span = ref(null);
const weekendOff = (ms) => [0, 6].includes(new Date(ms).getDay());
</script>
<template>
  <DemoStage>
    <div class="dp-demo">
      <label class="lbl">截止日期</label>
      <FlareDatePicker v-model="d" placeholder="选择日期" title="选择日期" />
      <p class="hint">当前:<code>{{ d || "—" }}</code></p>
      <label class="lbl">发布时间（日期时间，时间戳，周末不可选）</label>
      <FlareDatePicker v-model="at" clearable mode="datetime" value-type="timestamp" :is-date-disabled="weekendOff" placeholder="选择时间" />
      <p class="hint">当前:<code>{{ at ?? "—" }}</code></p>
      <label class="lbl">统计区间</label>
      <FlareDatePicker v-model="span" range clearable placeholder="选择区间" />
      <p class="hint">当前:<code>{{ span ? span.join(" ~ ") : "—" }}</code></p>
    </div>
  </DemoStage>
</template>
<style scoped>
.dp-demo { display: flex; flex-direction: column; gap: 10px; align-items: flex-start; }
.lbl { font-size: 13px; font-weight: 500; color: var(--flare-color-text-secondary); }
.hint { margin: 4px 0 0; font-size: 12px; color: var(--flare-color-text-tertiary); }
.hint code { font-family: var(--vp-font-family-mono); color: var(--flare-color-primary-text); }
</style>
