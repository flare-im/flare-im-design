<script setup>
import { ref } from "vue";
import { FlareInputGroup, FlareInput, FlareButton } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const icon = ref("apps-outline");
</script>
<template>
  <DemoStage>
    <div class="stack">
      <FlareInputGroup label="菜单图标">
        <FlareInput v-model="icon" aria-label="图标名" clearable monospace />
        <FlareButton label="选择" variant="secondary" />
      </FlareInputGroup>
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { width: 100%; max-width: 360px; }
</style>
