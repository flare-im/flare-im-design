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
    <div class="message-bubble ephemeral-card" @contextmenu.prevent>
      <strong>
        <FlareIcon :name="photo ? 'eye-off' : 'clock'" aria-hidden="true" />
        {{ t(photo ? "message.readOnce" : "message.burned") }}
        <small>{{ t(photo ? "messageEphemeralPhotoType" : "messageEphemeralTextType") }}</small>
      </strong>
      <span>{{ t(photo ? "messageReadOnceHint" : "messageBurnHint") }}</span>
      <FlareButton v-if="!self" class="ephemeral-card__open" appearance="text" size="sm" :disabled="selecting || !available" @click.stop="$emit('open')">
        {{ t(available ? "messageOpenOnce" : "messageOpenOnline") }}
      </FlareButton>
      <FlareIcon v-if="available && !self && !selecting" name="chevron-right" size="sm" class="ephemeral-card__chevron" aria-hidden="true" />
    </div>
    <slot />
  </div>
</template>

<style scoped>
.ephemeral-card,
.ephemeral-card strong {
  display: flex;
  gap: var(--flare-size-spacing-sm);
}
.ephemeral-card { position: relative; flex-direction: column; }
.ephemeral-card strong small { margin-inline-start: auto; color: var(--flare-color-text-secondary); font-weight: 400; }
.ephemeral-card__open { align-self: flex-start; }
.ephemeral-card__chevron { position: absolute; inset-inline-end: var(--flare-size-spacing-md); inset-block-end: var(--flare-size-spacing-md); color: var(--flare-color-primary-text); }
.ephemeral-card strong { align-items: center; }
.ephemeral-card span { color: var(--flare-color-text-secondary); }
</style>
