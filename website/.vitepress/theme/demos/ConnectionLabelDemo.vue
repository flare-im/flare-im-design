<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareConnectionLabel } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";
// 宿主只把 SDK 的 connection://status 原样交给组件：断线或补收满 2 秒才显示「连接中… / 等待网络… / 收取中…」，
// 至少保留 1 秒；安静时显示插槽里的原内容，替换时高度不变。
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const phases = [
  { id: "online", status: { phase: "online", quality: "good" } },
  { id: "connecting", status: { phase: "connecting" } },
  { id: "waitingForNetwork", status: { phase: "waitingForNetwork" } },
  { id: "syncing", status: { phase: "syncing", progress: 0.4 } },
];
const selected = ref(phases[1]);
</script>

<template>
  <DemoStage>
    <div class="stage">
      <div class="phases" role="group" :aria-label="en ? 'Connection phase' : '连接阶段'">
        <FlareButton
          v-for="phase in phases"
          :key="phase.id"
          size="sm"
          :variant="selected.id === phase.id ? 'primary' : 'secondary'"
          :label="phase.id"
          @click="selected = phase"
        />
      </div>
      <div class="header">
        <strong>{{ en ? "Product team" : "产品组" }}</strong>
        <FlareConnectionLabel :status="selected.status">
          <span class="note">{{ en ? "3 members" : "3 位成员" }}</span>
        </FlareConnectionLabel>
      </div>
      <p class="hint">{{ en ? "The label shows once a phase has lasted 2 s." : "阶段持续满 2 秒才显示标签。" }}</p>
    </div>
  </DemoStage>
</template>

<style scoped>
.stage { display: flex; flex-direction: column; gap: 14px; width: 100%; max-width: 560px; padding: 20px; border-radius: 14px; background: var(--flare-color-bg-secondary); }
.phases { display: flex; flex-wrap: wrap; gap: 6px; }
.header { display: flex; flex-direction: column; gap: 2px; padding: 12px 16px; border-radius: 12px; background: var(--flare-color-bg-primary); }
.note, .hint { margin: 0; font-size: 13px; color: var(--flare-color-text-tertiary); }
</style>
