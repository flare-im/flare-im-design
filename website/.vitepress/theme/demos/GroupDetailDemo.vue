<script setup>
import { FlareGroupDetail } from "@flareim/design-vue/components";
import DemoStage from "./DemoStage.vue";

const model = {
  groupId: "flare_demo_group",
  name: "设计评审群",
  memberCount: 4,
  announcement: "每周三 14:00 设计评审",
  members: [
    { id: "ivy", name: "Ivy Chen" },
    { id: "leo", name: "Leo Wang · 移动端与桌面端产品体验设计负责人" },
    { id: "mia", name: "Mia Zhao" },
    { id: "sam", name: "Sam Li" },
  ],
  ownerId: "ivy",
  adminIds: ["leo"],
  mutedIds: [],
  // What the host's permission source answered for the viewer (the owner) and for each member.
  capabilities: { canManageInfo: true, canManageJoinSettings: true, canManageJoinRequests: true, canInvite: true, canDissolve: true },
  memberActions: {
    leo: { canRemove: true, canMute: true, canChangeRole: true, canTransferOwner: true },
    mia: { canRemove: true, canMute: true, canChangeRole: true, canTransferOwner: true },
    sam: { canRemove: true, canMute: true, canChangeRole: true, canTransferOwner: true },
  },
  myNickname: "",
  myMuted: false,
  myPinned: false,
  joinPolicy: "approval",
  muteAll: false,
  onlyAdminCanAtAll: false,
  onlyAdminCanPin: false,
  shareCardPermission: true,
};
</script>

<template>
  <DemoStage>
    <div class="stage">
      <FlareGroupDetail :model="model" />
    </div>
  </DemoStage>
</template>

<style scoped>
.stage {
  width: 100%;
  max-width: 380px;
  border-radius: 14px;
  overflow: hidden;
  background: var(--flare-color-bg-secondary);
  border: 1px solid var(--flare-color-border-secondary);
}
</style>
