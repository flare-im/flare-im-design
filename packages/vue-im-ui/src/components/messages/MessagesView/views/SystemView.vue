<script setup lang="ts">
import { computed } from "vue";
import type { ContentElem } from "../../../../utils/contentElem";
import { getContentDecodedPreview } from "../../../../utils/messagePreview";
import { useFlareLocaleOptional } from "../../../../shared/i18n/useFlareI18n";
import FlareSystemMessage from "../../standalone/FlareSystemMessage.vue";

// Timeline adapter: resolves the system text from the content elem / stored preview and
// renders the contract body (FlareSystemMessage) — the same pill the native kits draw.
const props = defineProps<{
  content: ContentElem;
  isSelf: boolean;
  senderName?: string;
  messageExtra?: Record<string, unknown>;
}>();

// The fallback words for an event without the server's own are the reader's language, not the default.
const locale = useFlareLocaleOptional();

// A kind the kit names reads in the reader's language, then the content's own body. Host IM system
// events (friendship_established / group.created / member_joined…) may carry their text only in the
// message's stored preview token (`{ k: "im.preview.system", a: { fb } }`, exposed as
// `message.textPreview`): it comes before the generic "系统消息" fallback.
const body = computed(() => {
  const raw = props.messageExtra?.textPreview;
  return getContentDecodedPreview(props.content, locale.value, typeof raw === "string" ? raw : null);
});
</script>

<template>
  <div class="im-system"><FlareSystemMessage :text="body" /></div>
</template>

<style scoped>
.im-system { text-align: center; }
</style>
