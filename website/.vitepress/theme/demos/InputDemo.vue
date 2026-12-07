<script setup>
import { ref } from "vue";
import { FlareInput } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";

const text = ref("Flare IM 组件库");
const nick = ref("👨‍👩‍👧 一家");
const note = ref("");
</script>

<template>
  <DemoStage>
    <div class="stage">
      <FlareInput v-model="text" placeholder="请输入…" :max-length="40" clearable />
      <FlareInput v-model="nick" aria-label="昵称（按字素计数）" :max-length="8" count-by="grapheme" required />
      <FlareInput model-value="app_7f3a9c" aria-label="应用编号" readonly monospace />
      <FlareInput model-value="example" aria-label="域名" status="warning" />
      <FlareInput v-model="note" aria-label="说明" multiline :autosize="{ minRows: 2, maxRows: 6 }" />
    </div>
  </DemoStage>
</template>

<style scoped>
.stage { display: grid; gap: 12px; width: 100%; max-width: 360px; }
</style>
