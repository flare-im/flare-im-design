<script setup>
import { useRoute } from "vitepress";
import { FlareTextMessageView } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const text = useRoute().path.startsWith("/en") ? "See you at the station." : "车站见。";
</script>

<template>
  <DemoStage>
    <FlareTextMessageView :content="{ contentType: 'text', text: { text } }" :is-self="false" />
  </DemoStage>
</template>
