<script setup lang="ts">
import { ref } from "vue";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareTextarea from "../form/FlareTextarea.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

defineProps<{ busy: boolean; blocked: boolean; error?: string }>();
defineEmits<{ close: []; submit: [text: string] }>();
const { t } = useFlareI18n();
// Mounted only for one attempt. The normal composer's draft, typing and persistence never see this field.
const draft = ref("");
</script>

<template>
  <FlareBottomSheet open :title="t('messageBurnText')" :dismissible="!busy" @close="$emit('close')">
    <div class="ephemeral-composer">
      <span>{{ t("messageBurnHint") }}</span>
      <FlareTextarea v-model="draft" ephemeral autofocus :maxlength="8192" :max-rows="6"
        :placeholder="t('composer.messagePlaceholder')" :disabled="busy"
        @enter="!busy && !blocked && draft.trim() && $emit('submit', draft)" />
      <FlareStatusBanner v-if="blocked" tone="warning" :text="t('composer.offlineHint')" />
      <FlareStatusBanner v-else-if="error" tone="danger" :text="error" />
      <div class="ephemeral-composer__actions">
        <FlareButton variant="secondary" :disabled="busy" @click="$emit('close')">{{ t("common.cancel") }}</FlareButton>
        <FlareButton :loading="busy" :disabled="blocked || !draft.trim()" @click="$emit('submit', draft)">
          {{ t("common.send") }}
        </FlareButton>
      </div>
    </div>
  </FlareBottomSheet>
</template>

<style scoped>
.ephemeral-composer {
  display: grid;
  gap: var(--flare-size-spacing-md);
  padding: var(--flare-size-spacing-md);
}
.ephemeral-composer__actions { display: flex; justify-content: flex-end; gap: var(--flare-size-spacing-sm); }
</style>
