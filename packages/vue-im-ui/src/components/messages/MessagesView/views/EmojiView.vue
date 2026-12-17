<script setup lang="ts">
import { computed } from "vue";
import { normalizeEmojiPackKey } from "../../../../utils/messageContent";
import type { ContentElem } from "../../../../utils/contentElem";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import {
  hasEmojiPackAssetKey,
  resolveEmojiPackAssetUrlByKey,
} from "../../../composer/ComposerEmojiStickerPopover/composerEmojiAssets";
import { formatEmojiPackBracket } from "../../../../utils/emojiPackI18n";
import FlareEmojiMessage from "../../standalone/FlareEmojiMessage.vue";

// Timeline adapter: emoji-pack key → asset loader, rendered by the contract body.
const props = defineProps<{ content: ContentElem; isSelf: boolean; playAnimated?: boolean }>();

const raw = computed(() => {
  const nested = pickNestedPayload(props.content, "emoji");
  return readString(nested, "emoji", "key") || readString(props.content, "emoji", "key");
});
const key = computed(() => normalizeEmojiPackKey(raw.value));
const glyph = computed(() => /[\p{Extended_Pictographic}\p{Regional_Indicator}\u20e3]/u.test(raw.value) ? raw.value : "");

const loadSrc = computed(() => {
  const k = key.value;
  if (!k || !hasEmojiPackAssetKey(k)) return undefined;
  return () => resolveEmojiPackAssetUrlByKey(k);
});

const fallbackText = computed(() => (key.value ? formatEmojiPackBracket(key.value) : "[Emoji]"));
</script>

<template>
  <div class="im-emoji">
    <FlareEmojiMessage :emoji="glyph" :load-src="loadSrc" :fallback-text="loadSrc || glyph ? '' : fallbackText" :alt="key" />
  </div>
</template>

<style scoped>
.im-emoji { display: flex; justify-content: center; }
</style>
