<script setup lang="ts">
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

defineProps<{ photo: boolean; self?: boolean; selecting?: boolean; available: boolean }>();
defineEmits<{ open: [] }>();
const { t } = useFlareI18n();
</script>

<template>
  <div class="message-bubble-host" :class="{ 'message-bubble-host--self': self }">
    <div class="message-bubble ephemeral-card" @contextmenu.prevent>
      <strong>
        <FlareIcon :name="photo ? 'eye-off' : 'clock'" aria-hidden="true" />
        {{ t(photo ? "message.readOnce" : "message.burned") }}
      </strong>
      <span>{{ t(photo ? "messageReadOnceHint" : "messageBurnHint") }}</span>
      <FlareButton v-if="!self" :disabled="selecting || !available" @click.stop="$emit('open')">
        {{ t(available ? "messageOpenOnce" : "messageOpenOnline") }}
      </FlareButton>
      <slot />
    </div>
  </div>
</template>

<style scoped>
.ephemeral-card,
.ephemeral-card strong {
  display: flex;
  gap: var(--flare-size-spacing-sm);
}
.ephemeral-card { flex-direction: column; }
.ephemeral-card strong { align-items: center; }
.ephemeral-card span { color: var(--flare-color-text-secondary); }
</style>
