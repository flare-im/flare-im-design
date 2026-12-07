<script setup>
import { FlareVoteMessage as C } from "@flare-im/design-vue/components";
const options = [{ text: "周四 15:00", pct: 62 }, { text: "周五 10:00", pct: 38 }];
</script>
<template>
  <C title="周会时间投票" :options="options" />
</template>
