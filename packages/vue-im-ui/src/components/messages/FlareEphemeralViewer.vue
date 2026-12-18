<script setup lang="ts">
import FlareModal from "../general/FlareModal.vue";
import FlareProgressBar from "../general/FlareProgressBar.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useEphemeralViewerViewModel, type FlareEphemeralContent } from "./useEphemeralViewerViewModel";

const props = defineProps<{ photo: boolean; consume: () => Promise<FlareEphemeralContent | null> }>();
const emit = defineEmits<{ close: [] }>();
const { t } = useFlareI18n();
const { state, image, text, seconds, progress, close, failed } = useEphemeralViewerViewModel(props, () => emit("close"));
</script>

<template>
  <FlareModal :open="state !== 'closed'" :title="t(photo ? 'messageReadOnce' : 'messageBurnAfterRead')" @close="close">
    <div class="ephemeral-viewer" @contextmenu.prevent @copy.prevent @dragstart.prevent>
      <FlareProgressBar v-if="state === 'opening'" :label="t('common.loading')" />
      <span v-else-if="state === 'failed'" role="alert">{{ t("messageOpenFailed") }}</span>
      <span v-else-if="state === 'expired'" role="status">{{ t("message.expired") }}</span>
      <template v-else-if="image">
        <img :src="image" :alt="t('messageReadOnce')" draggable="false" @error="failed" />
        <span>{{ t("messageReadOnceHint") }}</span>
      </template>
      <template v-else-if="text">
        <span class="ephemeral-viewer__text">{{ text }}</span>
        <span role="timer">{{ t("messageBurnCountdown", { seconds }) }}</span>
        <FlareProgressBar :value="progress" :label="t('messageBurnAfterRead')" />
      </template>
    </div>
  </FlareModal>
</template>

<style scoped>
.ephemeral-viewer {
  display: grid;
  gap: var(--flare-size-spacing-md);
  user-select: none;
  -webkit-user-select: none;
  -webkit-touch-callout: none;
}
.ephemeral-viewer img { max-width: 100%; max-height: 50dvh; justify-self: center; }
.ephemeral-viewer__text { white-space: pre-wrap; overflow-wrap: anywhere; }
</style>
