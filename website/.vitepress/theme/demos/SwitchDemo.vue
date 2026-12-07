<script setup>
import { ref } from "vue";
import { FlareSwitch } from "@flare-im/design-vue/components";
import DemoStage from "./DemoStage.vue";
const a = ref(true), b = ref(false), c = ref(true), saving = ref(false);
function save() { saving.value = true; setTimeout(() => (saving.value = false), 1200); }
</script>
<template>
  <DemoStage>
    <div class="stack">
      <label class="line"><FlareSwitch v-model="a" /> 消息通知 {{ a ? "开" : "关" }}</label>
      <label class="line"><FlareSwitch v-model="b" /> 免打扰</label>
      <label class="line"><FlareSwitch :model-value="true" disabled /> 禁用(开)</label>
      <label class="line"><FlareSwitch v-model="c" :loading="saving" @change="save" /> 保存中转圈</label>
      <label class="line"><FlareSwitch v-model="a"><template #checked>开</template><template #unchecked>关</template></FlareSwitch> 轨道文字</label>
    </div>
  </DemoStage>
</template>
<style scoped>
.stack { display: flex; flex-direction: column; gap: 16px; padding: 24px; border-radius: 14px; background: var(--flare-color-bg-secondary); }
.line { display: flex; align-items: center; gap: 10px; font-size: 14px; color: var(--flare-color-text-primary); }
</style>
