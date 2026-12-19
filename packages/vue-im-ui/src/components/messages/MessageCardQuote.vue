<script setup lang="ts">
import { computed, inject } from "vue";
import MessageQuoteThumbnail, { quoteImagePreviewKey } from "./MessageQuoteThumbnail.vue";
import { NIcon } from "naive-ui";
import { ReturnUpBackOutline } from "../../shared/icon-glyphs";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

// The plain reply names its source. Cards keep the compact icon inside their own shell.
const props = defineProps<{ preview: string; locate?: () => void; plain?: boolean; senderName?: string }>();
const { t } = useFlareI18nOptional();
const quoteImage = inject(quoteImagePreviewKey, undefined);
const text = computed(() => {
  const preview = props.preview.trim() || t("preview.message");
  const sender = props.plain && props.senderName?.trim();
  return sender ? `${sender} · ${preview}` : preview;
});
</script>

<template>
  <div class="message-card-quote-row" :class="{ 'has-image': quoteImage }">
  <button v-if="locate" type="button" class="message-card-quote is-clickable" :class="{ 'is-plain': plain }" data-card-quote="true" @click.stop="locate()">
    <n-icon v-if="!plain" size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="ReturnUpBackOutline" />
    <span class="message-card-quote__text">{{ text }}</span>
  </button>
  <div v-else class="message-card-quote" :class="{ 'is-plain': plain }" data-card-quote="true">
    <n-icon v-if="!plain" size="var(--flare-size-icon-size-sm)" aria-hidden="true" :component="ReturnUpBackOutline" />
    <span class="message-card-quote__text">{{ text }}</span>
  </div>
    <MessageQuoteThumbnail v-if="quoteImage" :locate="locate" />
  </div>
</template>

<style scoped>
.message-card-quote-row { display: contents; }
.message-card-quote-row.has-image { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); }
.message-card-quote {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-xs);
  width: 100%;
  min-width: 0;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
  border: 0;
  border-inline-start: 3px solid var(--flare-color-border-selected);
  border-radius: 0 var(--flare-size-radius-sm) var(--flare-size-radius-sm) 0;
  background: var(--flare-color-bg-tertiary);
  color: var(--flare-color-text-secondary);
  font: inherit;
  font-size: var(--flare-size-font-size-sm);
  text-align: start;
}
.message-card-quote.is-clickable { cursor: pointer; }
.message-card-quote.is-plain {
  min-block-size: var(--flare-size-layout-touch-target-min);
  background: transparent;
  border-inline-start-color: currentColor;
  color: inherit;
  font-size: var(--flare-size-font-size-md);
  margin-block-end: var(--flare-size-spacing-xs);
}
.message-card-quote:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.message-card-quote__text { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
</style>
