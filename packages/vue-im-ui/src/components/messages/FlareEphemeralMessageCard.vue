<script setup lang="ts">
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

defineProps<{ photo: boolean; self?: boolean; selecting?: boolean; available: boolean }>();
defineEmits<{ open: [] }>();
const { t } = useFlareI18n();
</script>

<template>
  <div class="message-bubble-host">
    <div class="ephemeral-card" :class="{ 'ephemeral-card--self': self }" @contextmenu.prevent>
      <strong>
        <FlareIcon :name="photo ? 'eye-off' : 'clock'" aria-hidden="true" />
        {{ t(photo ? "messageReadOnce" : "messageBurnAfterRead") }}
        <small>{{ t(photo ? "messageEphemeralPhotoType" : "messageEphemeralTextType") }}</small>
      </strong>
      <span>{{ t(self ? (photo ? "messageReadOnceSentHint" : "messageBurnSentHint") : (photo ? "messageReadOnceHint" : "messageBurnHint")) }}</span>
      <FlareButton v-if="!self" class="ephemeral-card__open" appearance="text" size="sm" :disabled="selecting || !available" @click.stop="$emit('open')">
        {{ t(available ? "messageOpenOnce" : "messageOpenOnline") }}
      </FlareButton>
      <FlareIcon v-if="available && !self && !selecting" name="chevron-right" size="sm" class="ephemeral-card__chevron" aria-hidden="true" />
    </div>
    <div class="ephemeral-card__meta"><slot /></div>
  </div>
</template>

<style scoped>
.ephemeral-card,
.ephemeral-card strong {
  display: flex;
  gap: var(--flare-size-spacing-sm);
}
.ephemeral-card {
  position: relative;
  flex-direction: column;
  box-sizing: border-box;
  width: var(--flare-size-component-ephemeral-card-width);
  max-width: 100%;
  padding: var(--flare-size-spacing-md);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
}
.ephemeral-card strong > .flare-icon { color: var(--flare-color-primary-text); flex-shrink: 0; }
.ephemeral-card__meta { margin-block-start: var(--flare-size-spacing-xs); }
.ephemeral-card strong small { margin-inline-start: auto; color: var(--flare-color-text-secondary); font-weight: 400; }
.ephemeral-card__open { align-self: flex-start; }
.ephemeral-card__chevron { position: absolute; inset-inline-end: var(--flare-size-spacing-md); inset-block-end: var(--flare-size-spacing-md); color: var(--flare-color-primary-text); }
.ephemeral-card strong { align-items: center; }
.ephemeral-card > span { color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-md); }
</style>
