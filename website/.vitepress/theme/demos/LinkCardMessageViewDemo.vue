<script setup>
import { useRoute } from "vitepress";
import { FlareLinkCardMessageView } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const content = {
  contentType: "link_card",
  link_card: { title: useRoute().path.startsWith("/en") ? "Project notes" : "项目笔记", url: "https://example.org/notes" },
};
</script>

<template>
  <DemoStage>
    <FlareLinkCardMessageView :content="content" :is-self="false" />
  </DemoStage>
</template>
