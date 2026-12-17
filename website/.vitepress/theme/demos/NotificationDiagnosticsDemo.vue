<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareNotificationDiagnostics } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";
// 宿主把 diagnostics.reach 的结果原样交给组件，并执行组件上报的动作：出哪些检查、顺序和动作由引擎决定，
// 每项说什么、什么语气由组件库决定。这里用假数据演示几种结果，动作只改本地数据，不调用 SDK。
const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));

const scenes = [
  {
    id: "androidPush",
    diagnosis: {
      status: "ok",
      level: "push",
      checks: [
        { id: "notifications", status: "ok" },
        { id: "push", status: "ok", value: "ready" },
        { id: "residentLink", status: "ok", value: "notNeeded" },
        { id: "batteryOptimization", status: "ok", value: "optimized" },
        { id: "link", status: "ok", value: "online" },
      ],
      lastAlertAtMs: Date.now() - 4 * 60_000,
      catchUpAlerts: 2,
    },
  },
  {
    id: "androidResident",
    diagnosis: {
      status: "warn",
      level: "periodic",
      checks: [
        { id: "push", status: "warn", value: "unavailable" },
        { id: "residentLink", status: "warn", value: "off", action: "enableResidentLink" },
        { id: "autoStart", status: "advice", action: "openAutoStartSettings" },
        { id: "notifications", status: "ok" },
        { id: "link", status: "ok", value: "online" },
      ],
      catchUpAlerts: 0,
    },
  },
  {
    id: "denied",
    diagnosis: {
      status: "fail",
      level: "foreground",
      checks: [
        { id: "notifications", status: "fail", action: "openNotificationSettings" },
        { id: "link", status: "warn", value: "reconnecting", action: "openConnectionDiagnostics" },
      ],
      catchUpAlerts: 0,
    },
  },
  { id: "loading", diagnosis: null },
  { id: "failed", diagnosis: null, failed: true },
];
const actions = ["openNotificationSettings", "enableResidentLink", "openAutoStartSettings", "openConnectionDiagnostics"];

const selected = ref(scenes[0]);
const exportOutcome = ref(null);
const lastAction = ref("");
function pick(scene) {
  selected.value = scene;
  exportOutcome.value = null;
  lastAction.value = "";
}
</script>

<template>
  <DemoStage>
    <div class="stage">
      <div class="scenes" role="group" :aria-label="en ? 'Result' : '检测结果'">
        <FlareButton
          v-for="scene in scenes"
          :key="scene.id"
          size="sm"
          :variant="selected.id === scene.id ? 'primary' : 'secondary'"
          :label="scene.id"
          @click="pick(scene)"
        />
      </div>
      <div class="page">
        <FlareNotificationDiagnostics
          :diagnosis="selected.diagnosis"
          :failed="selected.failed ?? false"
          :actions="actions"
          :export-outcome="exportOutcome"
          @action="(id) => (lastAction = id)"
          @export="exportOutcome = 'copied'"
          @retry="pick(scenes[0])"
        />
      </div>
      <p v-if="lastAction" class="note">{{ en ? "The host runs" : "宿主执行" }} {{ lastAction }}</p>
    </div>
  </DemoStage>
</template>

<style scoped>
.stage { display: flex; flex-direction: column; gap: 14px; width: 100%; max-width: 560px; padding: 20px; border-radius: 14px; background: var(--flare-color-bg-secondary); }
.scenes { display: flex; flex-wrap: wrap; gap: 6px; }
.page { overflow: hidden; border-radius: 12px; background: var(--flare-color-bg-primary); }
.note { margin: 0; font-size: 13px; color: var(--flare-color-text-secondary); }
</style>
