<script setup lang="ts">
import { computed } from "vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { flareRedPacketMoney, type FlareRedPacketDetailsView } from "../../shared/contracts/red-packet";
import FlareButton from "../general/FlareButton.vue";
import FlareIconTile from "../general/FlareIconTile.vue";
import FlareDescriptionList from "../data/FlareDescriptionList.vue";

const props = defineProps<{ details: FlareRedPacketDetailsView; busy: boolean; warning?: string }>();
const emit = defineEmits<{ back: []; confirm: [] }>();
const { t } = useFlareI18nOptional();
const money = (minor?: string | null) => flareRedPacketMoney(minor, props.details.currencyExponent, props.details.currency);
const amount = computed(() => money(props.details.remainingMinor));
const facts = computed(() => [
  { key: "sent", label: t("redPacket.sent"), value: money(props.details.totalMinor) },
  { key: "paid", label: t("redPacket.paid"), value: money(props.details.claimedMinor) },
  { key: "account", label: t("redPacket.returnTo"), value: t("redPacket.origin") },
]);
</script>

<template>
  <section class="flare-rp-refund">
    <header class="flare-rp-intro">
      <FlareIconTile icon="gift" size="quick" />
      <div>
        <h2>{{ t("redPacket.returnTitle", { amount: amount ?? "" }) }}</h2>
        <p v-if="warning">{{ warning }}</p>
        <p>{{ t("redPacket.returnEstimate") }}</p>
      </div>
    </header>
    <FlareDescriptionList :items="facts" appearance="card" variant="aligned" />
    <div>
      <FlareButton block wrap variant="tonal" size="lg" data-refund-back :disabled="busy" :label="t('redPacket.stay')" @click="emit('back')" />
      <FlareButton block wrap variant="danger" size="lg" data-refund-confirm :loading="busy" :disabled="!amount" :label="t('redPacket.confirmReturn')" @click="emit('confirm')" />
    </div>
  </section>
</template>

<style scoped>
.flare-rp-refund { display: grid; gap: var(--flare-size-spacing-lg); }
.flare-rp-refund > div:last-child { display: flex; gap: var(--flare-size-spacing-md); }
</style>
