<script setup>
import { ref } from "vue";
import { useRoute } from "vitepress";
import { FlareServiceCenter } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const en = useRoute().path.startsWith("/en");
const catalog = [
  { key: "files", label: en ? "Files" : "文件", icon: "folder" },
  { key: "poll", label: en ? "Polls" : "投票", icon: "poll" },
  { key: "contacts", label: en ? "Contacts" : "通讯录", icon: "people" },
];
const services = {
  items: catalog.slice(0, 1), catalog, hidden: [], heading: true, all: true,
  groups: new Map([["files", "collaboration"], ["poll", "activity"], ["contacts", "collaboration"]]),
};
const recent = ref(["poll"]);
function visit({ key }) {
  recent.value = [key, ...recent.value.filter(id => id !== key)];
}
</script>

<template>
  <DemoStage>
    <FlareServiceCenter :services="services" :recent-ids="recent" @open="visit" @clear-recent="recent = []" />
  </DemoStage>
</template>
