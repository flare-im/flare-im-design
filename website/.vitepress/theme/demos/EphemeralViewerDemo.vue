<script setup>
import { ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareEphemeralViewer } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const en = useRoute().path.startsWith("/en");
const open = ref(false);
const consumed = ref(false);
async function consume() {
  if (consumed.value) return null;
  consumed.value = true;
  return { text: en ? "Meet by the west entrance." : "在西门见。", remainingMs: 10000 };
}
</script>

<template>
  <DemoStage>
    <FlareButton :disabled="consumed" @click="open = true">
      {{ consumed ? (en ? "Expired" : "已过期") : (en ? "View timed text" : "查看限时文字") }}
    </FlareButton>
    <FlareEphemeralViewer v-if="open" :photo="false" :consume="consume" @close="open = false" />
  </DemoStage>
</template>
