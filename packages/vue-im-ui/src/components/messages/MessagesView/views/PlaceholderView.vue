<script setup lang="ts">
import { computed } from "vue";
import { AlertCircleOutline, TimeOutline } from "../../../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import type { ContentElem } from "../../../../utils/contentElem";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import { getContentDecodedPreview } from "../../../../utils/messagePreview";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";

const props = defineProps<{ content?: ContentElem; isSelf: boolean; expired?: boolean }>();

const { t } = useFlareI18n();

// Burn-after-read / hard-delete tombstones are universal IM placeholders; the
// reason string carries the intent (locale-agnostic tokens + zh 阅后/焚).
const BURN_REASON_TOKENS = ["burn", "hard_delete", "hard_deleted", "阅后", "焚"];

const nested = computed(() => props.content ? pickNestedPayload(props.content, "placeholder") : {});
const detail = computed(() => props.expired ? t("message.expiredDetail") : readString(nested.value, "description"));

const preview = computed(() => {
  if (props.expired) return t("message.expiredTitle");
  const reason = readString(nested.value, "reason").trim().toLowerCase();
  if (reason && BURN_REASON_TOKENS.some((token) => reason.includes(token))) {
    return t("placeholder.burned");
  }
  // Sender-provided text is not safe to show for an unavailable message.
  return readString(nested.value, "label") || getContentDecodedPreview(props.content) || t("placeholder.fallback");
});
</script>

<template>
  <div class="im-placeholder">
    <n-icon size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="expired ? TimeOutline : AlertCircleOutline" />
    <span class="im-placeholder__copy">
      <strong>{{ preview }}</strong>
      <small v-if="detail">{{ detail }}</small>
    </span>
  </div>
</template>

<style scoped>
.im-placeholder {
  display: flex;
  align-items: flex-start;
  gap: var(--flare-size-spacing-sm);
  color: inherit;
  font-size: 13px;
}
.im-placeholder__copy { display: grid; min-width: 0; overflow-wrap: anywhere; }
.im-placeholder__copy small { opacity: .8; }
</style>
