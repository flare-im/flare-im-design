<script setup lang="ts">
/**
 * The review step of a card share, drawn in the sheet the picker opened (as the Flutter kit's
 * FlareCardShareConfirmation): the card's avatar, name and kind, who receives it, then Send and Reselect; Cancel in
 * the header leaves without sending. The host names the recipients it will send to. `blockedReason` (offline, a
 * person the app does not let be shared) holds Send and says why; `busy` spins Send and holds the rest.
 */
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareButton from "../general/FlareButton.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareCardShareItem, FlareCardShareRecipient } from "../../shared/contracts/contact-picker";

defineProps<{
  items: FlareCardShareItem[];
  recipients: FlareCardShareRecipient[];
  busy?: boolean;
  blockedReason?: string;
}>();
const emit = defineEmits<{ send: []; reselect: []; cancel: [] }>();
const { t } = useFlareI18n();
</script>

<template>
  <section class="flare-card-share" :aria-label="t('cardShare.confirm')" data-card-share-confirmation="true">
    <header class="flare-card-share__head">
      <span />
      <h2 class="flare-card-share__title">{{ t("cardShare.confirm") }}</h2>
      <button type="button" class="flare-card-share__cancel" :disabled="busy" @click="emit('cancel')">{{ t("common.cancel") }}</button>
    </header>
    <div class="flare-card-share__body">
      <div v-for="item in items" :key="item.userId ?? item.title" class="flare-card-share__card">
        <FlareAvatar :user-id="item.userId ?? item.title" :display-name="item.title" :avatar-url="item.avatarUrl"
          :group="item.kind === 'group'" :size="56" aria-hidden="true" />
        <h3 class="flare-card-share__name">{{ item.title }}</h3>
        <p class="flare-card-share__kind">{{ t(item.kind === "group" ? "card.groupReadOnly" : "card.personal") }}</p>
      </div>
      <p class="flare-card-share__to">{{ t("cardShare.to") }}</p>
      <p v-for="recipient in recipients" :key="recipient.id" class="flare-card-share__recipient" data-card-share-recipient="true">{{ recipient.name }}</p>
      <p v-if="blockedReason" class="flare-card-share__blocked" role="status" data-card-share-blocked="true">{{ blockedReason }}</p>
      <FlareButton block size="lg" :label="t('common.send')" :loading="busy"
        :disabled="Boolean(blockedReason) || !items.length || !recipients.length" data-card-share-send="true" @click="emit('send')" />
      <FlareButton block size="lg" variant="secondary" :label="t('cardShare.reselect')" :disabled="busy"
        data-card-share-reselect="true" @click="emit('reselect')" />
    </div>
  </section>
</template>

<style scoped>
.flare-card-share { display: flex; flex-direction: column; width: 100%; height: 100%; min-height: 0; overflow-y: auto; background: var(--flare-color-bg-primary); color: var(--flare-color-text-primary); }
.flare-card-share__head { display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; min-height: var(--flare-size-layout-control-height-lg); padding: 0 var(--flare-size-spacing-md); flex: none; }
.flare-card-share__title { margin: 0; font-size: var(--flare-size-font-size-2xl); font-weight: var(--flare-size-font-weight-bold); }
.flare-card-share__cancel { justify-self: end; min-height: var(--flare-size-layout-touch-target-min); padding: 0 var(--flare-size-spacing-xs); border: 0; background: transparent; color: var(--flare-color-text-secondary); font: inherit; font-size: var(--flare-size-font-size-xl); cursor: pointer; }
.flare-card-share__cancel:disabled { cursor: default; opacity: 0.5; }
.flare-card-share__cancel:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; border-radius: var(--flare-size-radius-sm); }
.flare-card-share__body { display: flex; flex-direction: column; align-items: center; gap: var(--flare-size-spacing-sm); padding: var(--flare-size-spacing-lg); text-align: center; }
.flare-card-share__card { display: flex; flex-direction: column; align-items: center; gap: var(--flare-size-spacing-xs); margin-bottom: var(--flare-size-spacing-md); }
.flare-card-share__name { margin: 0; font-size: var(--flare-size-font-size-3xl); font-weight: var(--flare-size-font-weight-semibold); }
.flare-card-share__kind, .flare-card-share__to { margin: 0; color: var(--flare-color-text-secondary); }
.flare-card-share__recipient { margin: 0; font-size: var(--flare-size-font-size-2xl); }
.flare-card-share__blocked { margin: var(--flare-size-spacing-md) 0 0; color: var(--flare-color-text-secondary); }
.flare-card-share__body > .flare-card-share__recipient:last-of-type { margin-bottom: var(--flare-size-spacing-lg); }
</style>
