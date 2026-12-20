<script setup lang="ts">
import { computed } from "vue";
import FlareIcon from "../../../general/FlareIcon.vue";
import type { ContentElem } from "../../../../utils/contentElem";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import { getContentDecodedPreview } from "../../../../utils/messagePreview";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";

const props = defineProps<{ content?: ContentElem; isSelf: boolean; expired?: boolean }>();

const { locale, t } = useFlareI18n();

// Burn-after-read / hard-delete tombstones are universal IM placeholders; the
// reason string carries the intent (locale-agnostic tokens + zh 阅后/焚).
const BURN_REASON_TOKENS = ["burn", "hard_delete", "hard_deleted", "阅后", "焚"];

const nested = computed(() => props.content ? pickNestedPayload(props.content, "placeholder") : {});
const reason = computed(() => (
  readString(nested.value, "reason") || readString(props.content ?? {}, "reason")
).toLowerCase());
const unsupported = computed(() => reason.value === "fallback");
const icon = computed(() => {
  if (props.expired || reason.value === "expired") return "clock";
  if (unsupported.value) return "info";
  if (["hidden", "invisible", "decrypt_failed", "e2e_placeholder", "e2e_ciphertext"].includes(reason.value)) return "eye-off";
  return "error";
});
const detail = computed(() => (
  props.expired
    ? t(props.isSelf ? "messageEphemeralSentExpiredDetail" : "message.expiredDetail")
    : readString(nested.value, "description")
));

const preview = computed(() => {
  if (props.expired) return t(props.isSelf ? "messageEphemeralSentExpired" : "message.expiredTitle");
  if (BURN_REASON_TOKENS.some((token) => reason.value.includes(token))) {
    return t("placeholder.burned");
  }
  // Sender-provided text is not safe to show for an unavailable message.
  return readString(nested.value, "label") || getContentDecodedPreview(props.content, locale.value) || t("placeholder.fallback");
});
</script>

<template>
  <div class="im-placeholder" :class="{ 'im-placeholder--unsupported': unsupported }">
    <FlareIcon :name="icon" size="md" aria-hidden="true" />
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
.im-placeholder--unsupported { color: var(--flare-color-text-secondary); }
.im-placeholder--unsupported strong { font-weight: 400; }
</style>
