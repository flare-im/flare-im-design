<script setup>
import { ref } from "vue";
import { FlareNumberInput, FlareFormField } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const weight = ref(100), ratio = ref(0.5), port = ref(null);
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareFormField label="权重（0–1000，整数）"><FlareNumberInput v-model="weight" :min="0" :max="1000" :precision="0" /></FlareFormField>
      <FlareFormField label="比例（步长 0.1，一位小数）"><FlareNumberInput v-model="ratio" :min="0" :max="1" :step="0.1" :precision="1" /></FlareFormField>
      <FlareFormField label="端口（可为空）"><FlareNumberInput v-model="port" :min="1" :max="65535" :precision="0" placeholder="未设置" /></FlareFormField>
      <FlareFormField label="只读"><FlareNumberInput :model-value="42" readonly /></FlareFormField>
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: grid; gap: 14px; width: 100%; max-width: 320px; }
</style>
