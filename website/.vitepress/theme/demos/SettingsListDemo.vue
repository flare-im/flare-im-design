<script setup>
import { FlareProfilePanel, FlareSettingsList } from "@flareim/design-vue/components";
import { flareMePage } from "@flareim/design-vue";
import DemoStage from "./DemoStage.vue";

const sections = [
  {
    title: "通用",
    items: [
      { key: "notify", label: "新消息通知", kind: "toggle", value: true },
      { key: "sound", label: "声音", kind: "toggle", value: false },
      { key: "lang", label: "语言", detail: "简体中文" },
    ],
  },
  {
    title: "隐私",
    items: [
      { key: "read", label: "已读回执", kind: "toggle", value: true },
      { key: "block", label: "黑名单", detail: "2 人" },
    ],
  },
];

// 「我」页的服务、本人记录与设置由 Kit 按菜单分组。
const meMenu = {
  items: [
    { kind: "builtin", id: "moments", icon: "moments", order: 10, target: { route: "moments" } },
    { kind: "builtin", id: "reports", icon: "reports", order: 20, target: { route: "reports" } },
    { kind: "plugin", id: "plugin:flare.redpacket.wallet-entry", title: "钱包", icon: "wallet", order: 100 },
    { kind: "plugin", id: "plugin:acme.points", title: "积分", icon: "coins-stack", order: 110 },
    { kind: "builtin", id: "settings", icon: "settings", order: 2147483647, target: { route: "settings" } },
  ],
  complete: true,
};
const { services, records, settings } = flareMePage(meMenu, undefined, { reports: "处理进度" }, "zh-CN");
const meSections = [{ items: records }, { items: settings ? [settings] : [] }];
</script>

<template>
  <DemoStage>
    <div class="stage">
      <FlareSettingsList :sections="sections" />
      <p class="caption">「我」页（flareMePage）</p>
      <FlareProfilePanel :user="{ id: 'u2', name: 'Ivy Chen' }" :show-identity="false" :services="services" :sections="meSections" />
    </div>
  </DemoStage>
</template>

<style scoped>
.stage { width: 100%; max-width: 380px; }
.caption { margin: 16px 0 8px; color: var(--flare-color-text-tertiary); font-size: var(--flare-size-font-size-sm); }
</style>
