<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareRestoreScreenView } from "@flareim/design-vue/components";
import { flareResolveRestoreScreen } from "@flareim/design-vue/contracts";
import { flareAppMessagesEnUS, flareAppMessagesZhCN } from "@flareim/design-vue/i18n";
import DemoStage from "./DemoStage.vue";

const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const app = computed(() => (en.value ? flareAppMessagesEnUS : flareAppMessagesZhCN).app);
const copy = computed(() => {
  const labels = app.value.restore;
  return {
    restoreInProgress: labels.inProgress,
    restoreSlow: labels.slow,
    restoreFailedTitle: labels.failedTitle,
    sessionExpiredTitle: labels.expiredTitle,
    signIn: labels.signInAgain,
    switchAccount: labels.switchAccount,
  };
});
const state = ref("restoring");
const screen = computed(() => flareResolveRestoreScreen(state.value, 0));
function handle(action) {
  state.value = action === "retry" ? "restoring" : "signedOut";
}
</script>

<template>
  <DemoStage>
    <div>
      <div class="states" role="group" :aria-label="en ? 'Restore state' : '恢复状态'">
        <FlareButton size="sm" variant="secondary" :label="en ? 'Waiting' : '等待'" @click="state = 'restoring'" />
        <FlareButton size="sm" variant="secondary" :label="en ? 'Failed' : '失败'" @click="state = 'retryable'" />
        <FlareButton size="sm" variant="secondary" :label="en ? 'Expired' : '失效'" @click="state = 'expired'" />
      </div>
      <div class="screen">
        <FlareRestoreScreenView v-if="screen.status" :screen="screen" :product="app.auth.brand.product" :copy="copy" @action="handle" />
        <p v-else role="status">{{ en ? 'The host opens sign-in here.' : '此处由宿主打开登录页。' }}</p>
      </div>
    </div>
  </DemoStage>
</template>

<style scoped>
.states { display: flex; flex-wrap: wrap; gap: var(--flare-size-spacing-sm); margin-bottom: var(--flare-size-spacing-md); }
.screen { height: 21rem; }
</style>
