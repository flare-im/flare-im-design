<script setup>
import { ref } from "vue";
import { useRoute } from "vitepress";
import { FlareBottomSheet, FlareButton, FlareTextMessage } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const en = useRoute().path.startsWith("/en");
const open = ref(false);
const title = en ? "Select message text" : "选择消息文字";
</script>

<template>
  <DemoStage>
    <FlareButton @click="open = true">{{ title }}</FlareButton>
    <FlareBottomSheet :open="open" show-close :title="title" @close="open = false">
      <FlareTextMessage selectable :text="en ? 'The next train leaves at 15:20.' : '下一班列车 15:20 出发。'" />
    </FlareBottomSheet>
  </DemoStage>
</template>
