<script setup>
import { ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareEphemeralComposer } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const en = useRoute().path.startsWith("/en");
const open = ref(false);
const submitted = ref(false);
</script>

<template>
  <DemoStage>
    <FlareButton @click="submitted = false; open = true">
      {{ en ? "Write timed text" : "撰写阅后销毁文字" }}
    </FlareButton>
    <span v-if="submitted" role="status">{{ en ? "Demo draft discarded" : "演示草稿已清除" }}</span>
    <FlareEphemeralComposer v-if="open" :busy="false" :blocked="false"
      @close="open = false" @submit="open = false; submitted = true" />
  </DemoStage>
</template>
