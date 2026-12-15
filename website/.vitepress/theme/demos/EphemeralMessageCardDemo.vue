<script setup>
import { ref } from "vue";
import { useRoute } from "vitepress";
import { FlareEphemeralViewer, FlareMessageBubble } from "@flareim/design-vue/components";
import { defaultMessageLifecycle } from "@flareim/design-vue/contracts";
import DemoStage from "./DemoStage.vue";

const en = useRoute().path.startsWith("/en");
const open = ref(false);
const message = ref({
  serverId: "1", clientMsgId: "1", conversationSeq: 1, timelineKey: "1",
  senderId: "sender", senderDisplayName: "Lin", status: "sent", isRead: true,
  createdAt: Date.UTC(2025, 0, 15, 14, 30), content: { contentType: "placeholder" },
  lifecycle: { ...defaultMessageLifecycle, ephemeral: "burnAfterRead" },
});
async function consume() {
  if (message.value.lifecycle.ephemeral === "expired") return null;
  message.value.lifecycle.ephemeral = "expired";
  return { text: en ? "The table is by the window." : "座位在窗边。", remainingMs: 10000 };
}
</script>

<template>
  <DemoStage>
    <FlareMessageBubble :message="message" current-user-id="me" :self="false" conversation-kind="single"
      :open-ephemeral="() => open = true" />
    <FlareEphemeralViewer v-if="open" :photo="false" :consume="consume" @close="open = false" />
  </DemoStage>
</template>
