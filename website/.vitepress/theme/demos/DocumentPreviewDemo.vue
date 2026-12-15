<script setup>
import { computed, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareButton, FlareDocumentPreview } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const open = ref(false);
const page = ref(1);
const content = computed(() => ({
  kind: "table", sheet: 0, sheets: [en.value ? "Stock" : "库存"],
  page: page.value, pages: 2, offset: (page.value - 1) * 2,
  headings: en.value ? ["Item", "Quantity"] : ["物品", "数量"],
  rows: page.value === 1
    ? [[en.value ? "Notebook" : "笔记本", "8"], [en.value ? "Pencil" : "铅笔", "24"]]
    : [[en.value ? "Envelope" : "信封", "12"], [en.value ? "Ruler" : "直尺", "6"]],
}));
</script>

<template>
  <DemoStage>
    <FlareButton @click="open = true">{{ en ? "Preview worksheet" : "预览工作表" }}</FlareButton>
    <FlareDocumentPreview v-if="open" title="stock.xlsx" :content="content" :loading="false"
      @navigate="page = $event" @close="open = false" />
  </DemoStage>
</template>
