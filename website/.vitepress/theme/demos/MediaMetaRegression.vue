<script setup lang="ts">
import { ref } from "vue";
import { FlareMessageBubble } from "@flareim/design-vue/components";
import type { MessageLike, MessageStatusState } from "@flareim/design-vue/contracts";
import type { MessageMenuConfig } from "@flareim/design-vue/utils";
import DemoStage from "./DemoStage.vue";
import artwork from "../../../../packages/vue-im-ui/src/assets/brand/auth-technology.webp";

const status = ref<MessageStatusState>("read");
const retries = ref(0);
const states: MessageStatusState[] = ["pending", "sending", "sent", "read", "failed"];
const cases = [
  { id: "sticker", content: { contentType: "sticker", sticker: { url: "/flare-im-ui-assets/stickers/classic/001.webp" } } },
  { id: "emoji", content: { contentType: "emoji", emoji: { key: "grinning_face" } } },
  { id: "single-emoji", content: { contentType: "text", text: { text: "[grinning_face]" } } },
  { id: "image", content: { contentType: "image", image: { url: artwork } } },
  // A playable video with its cover: a video with no source to play draws as not available, not as media with a footer.
  { id: "video", content: { contentType: "video", video: { url: "https://media.example.com/release-review.mp4", coverUrl: artwork } } },
  { id: "upload", content: { contentType: "image", image: { url: artwork } } },
  { id: "edited", content: { contentType: "emoji", emoji: { key: "grinning_face" } } },
  { id: "text", content: { contentType: "text", text: { text: "See you tomorrow." } } },
  { id: "file", content: { contentType: "file", file: { fileId: "f-1", fileName: "连调测试.txt", fileSize: 8704 } } },
];
// A stored file offers its download key; the saved one on the right shows its folder.
const fileMenu: MessageMenuConfig = { resolveMediaAction: () => "save" };
const fileAction = ref("");
function onFileAction(id: string, action: "download" | "openFolder") {
  fileAction.value = `${id}:${action}`;
}
const timestamp = new Date(2025, 0, 15, 23, 13).getTime();
function message(item: typeof cases[number], self: boolean): MessageLike {
  const id = `${item.id}-${self ? "out" : "in"}`;
  return {
    serverId: id, clientMsgId: id, senderId: self ? "me" : "ivy", senderDisplayName: "Ivy",
    conversationSeq: 1, createdAt: timestamp, clientCreatedAt: timestamp, messageType: 1,
    content: item.content, status: item.id === "upload" ? "sending" : status.value,
    isRecalled: false, isRead: item.id !== "upload" && status.value === "read",
    localState: item.id === "upload" && self ? { uploading: true, uploadProgress: 45 } : undefined,
    timelineKey: id, timelineSortTs: timestamp, isEdited: item.id === "edited",
    attributes: item.id === "edited" ? { ephemeralState: "readOnce" } : {},
  };
}
</script>

<template>
  <DemoStage>
    <main id="media-meta-regression" :data-retries="retries" :data-file-action="fileAction">
      <label class="state-picker">Delivery state
        <select v-model="status" aria-label="Delivery state">
          <option v-for="state in states" :key="state" :value="state">{{ state }}</option>
        </select>
      </label>
      <section v-for="item in cases" :key="item.id" :data-media-case="item.id" :aria-label="item.id">
        <FlareMessageBubble v-for="self in [false, true]" :key="String(self)"
          :message="message(item, self)" :self="self" current-user-id="me"
          :menu-config="item.id === 'file' ? fileMenu : undefined"
          :media-download-state="item.id === 'file' && self ? 'openFolder' : undefined"
          @media-action="onFileAction"
          @resend="retries += 1" />
      </section>
    </main>
  </DemoStage>
</template>

<style scoped>
#media-meta-regression {
  box-sizing: border-box;
  width: min(100%, 900px);
  margin-inline: auto;
  padding: var(--flare-size-spacing-md);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
}
section { margin-block: var(--flare-size-spacing-md); }
.state-picker { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
select { font: inherit; color: inherit; background: var(--flare-color-bg-primary); }
</style>
