<script setup lang="ts">
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

const { t } = useFlareI18n();
</script>

<template>
  <div class="flare-unread-divider" role="separator" :aria-label="t('timeline.newMessages')">
    <span class="flare-unread-divider__line" />
    <span class="flare-unread-divider__label">{{ t("timeline.newMessages") }}</span>
    <span class="flare-unread-divider__line" />
  </div>
</template>

<style scoped>
/* The prototype's divider: the label between two short lines, no count (spec/message-grouping-vectors.json unread). */
.flare-unread-divider {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: var(--flare-size-spacing-2sm);
  margin: var(--flare-size-spacing-2md) 0;
  /* The text token keeps AA contrast on dark grounds, where the brand fill is too dark to read. */
  color: var(--flare-color-primary-text);
}
.flare-unread-divider__line {
  flex: 0 0 auto;
  /* The prototype's short 44px line. */
  width: var(--flare-size-layout-touch-target-min);
  height: 1px;
  background: currentColor;
  opacity: 0.4;
}
.flare-unread-divider__label {
  flex: 0 0 auto;
  font-size: var(--flare-size-font-size-md);
  font-weight: 400;
  line-height: var(--flare-text-caption-line-height);
}
</style>
