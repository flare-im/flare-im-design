<script setup>
import { FlareGroupMemberGrid } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";
const members = [
  { id: "ivy", name: "Ivy Chen" }, { id: "leo", name: "Leo Wang" },
  { id: "mia", name: "Mia Zhao" }, { id: "sam", name: "Sam Li" },
  { id: "amy", name: "Amy Xu" }, { id: "ken", name: "Ken Zhou" },
  { id: "me", name: "我" },
];
</script>
<template>
  <DemoStage>
    <div class="stage">
      <!-- The heading opens the roster: the name, the whole group's count and a chevron. -->
      <FlareGroupMemberGrid title="Flare 设计评审" :members="members" :roles="{ ownerId: 'mia', adminIds: ['leo'] }" :total="12" @view-all="() => {}" />
    </div>
  </DemoStage>
</template>
<style scoped>
.stage { width: 100%; max-width: 420px; border-radius: 14px; background: var(--flare-color-bg-primary); border: 1px solid var(--flare-color-border-secondary); }
</style>
