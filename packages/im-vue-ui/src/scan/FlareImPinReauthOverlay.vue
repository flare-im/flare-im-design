<script setup lang="ts">
import { computed } from "vue";
import { FlareReauthSheet } from "@flare-im/design-vue";
import { useFlareI18n } from "@flare-im/design-vue/i18n";
import type { PinReauthUi } from "../composables/pinReauth";
const props = defineProps<{ controller: PinReauthUi }>();
const { t } = useFlareI18n();
const state = computed(() => props.controller.state.value);
const coordinator = props.controller.provider.coordinator;
</script>
<template>
  <FlareReauthSheet :open="state.visible" :destinations="[...state.destinations]" :selected-id="state.selectedId" :code="state.code" :sending="state.sending" :submitting="state.submitting" :can-send="state.canSend" :can-submit="state.canSubmit" :resend-in-seconds="state.resendInSeconds" :error="state.error ? t(state.error === 'unavailable' ? 'reauth.unavailable' : 'reauth.failed') : undefined"
    @select-destination="value => coordinator.selectDestination(value)" @change-code="value => coordinator.changeCode(value)" @send="() => coordinator.send()" @submit="() => coordinator.submit()" @cancel="state.visible && coordinator.cancel()" />
</template>
