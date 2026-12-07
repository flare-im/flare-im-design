<script setup>
import { FlareComposerRichInput as FlareRichMarkdownInput } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
</script>

<template>
  <DemoStage>
    <div class="stage">
      <FlareRichMarkdownInput placeholder="输入消息，支持 **加粗** / *斜体* / 链接…" formatting-preview />
    </div>
  </DemoStage>
</template>

<style scoped>
.stage { width: 100%; max-width: 480px; }
</style>
