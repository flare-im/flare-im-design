<script setup>
import { FlareTag } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

// 文字承载含义，色调只是重复它：宿主把每个服务端状态映射到一个色调。
</script>

<template>
  <DemoStage>
    <div class="tag-demo">
      <div class="tag-demo__row">
        <FlareTag label="群主" tone="brand" />
        <FlareTag label="管理员" />
        <FlareTag label="审核中" tone="info" />
        <FlareTag label="正常" tone="success" />
        <FlareTag label="即将到期" tone="warning" />
        <FlareTag label="已冻结" tone="danger" />
      </div>
      <div class="tag-demo__row">
        <FlareTag label="在线" tone="success" dot />
        <FlareTag label="同步中" tone="info" dot />
        <FlareTag label="v1.0.0" monospace />
        <FlareTag label="app_7f3a9c" monospace tone="info" />
        <FlareTag label="当前租户" tone="info" closable />
      </div>
    </div>
  </DemoStage>
</template>

<style scoped>
.tag-demo {
  display: grid;
  gap: var(--flare-size-spacing-md);
}
.tag-demo__row {
  display: flex;
  flex-wrap: wrap;
  gap: var(--flare-size-spacing-sm);
}
</style>
