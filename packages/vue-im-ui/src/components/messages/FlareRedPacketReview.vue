<script setup lang="ts">
import { computed, useId } from "vue";
import FlareDescriptionList from "../data/FlareDescriptionList.vue";
import RedPacketGlyph from "./RedPacketGlyph.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

const props = withDefaults(
  defineProps<{
    /** The formatted total ("¥26.64"). */
    amount: string;
    /** Kind and count, such as "拼手气红包 · 3 个". */
    kindLabel?: string;
    recipientName?: string;
    groupName?: string;
    amountEach?: string;
    fundingLabel?: string;
    editable?: boolean;
    /** The greeting. */
    blessing?: string;
    /** Send key label; t('redPacket.send') when absent. */
    submitLabel?: string;
    /** The send runs: the key spins and is locked. */
    busy?: boolean;
    /** Failure text in a danger banner above the key. */
    error?: string;
  }>(),
  { busy: false },
);
const emit = defineEmits<{ (e: "submit"): void; (e: "edit"): void }>();
const { t } = useFlareI18nOptional();
const id = useId();
const facts = computed(() => [
  { key: "kind", label: t("redPacket.kindLabel"), value: props.kindLabel },
  { key: "each", label: t("redPacket.field.each"), value: props.amountEach },
  { key: "group", label: t("redPacket.group"), value: props.groupName },
  { key: "payment", label: t("redPacket.payment"), value: props.fundingLabel },
].filter(item => item.value));
</script>

<template>
  <section class="flare-rp-review" role="group" :aria-labelledby="id" :aria-busy="busy || undefined" data-red-packet-review="true">
    <div class="flare-rp-review__body">
      <RedPacketGlyph />
      <h2 v-if="recipientName">{{ t("redPacket.to", { name: recipientName }) }}</h2>
      <p :id="id" class="flare-rp-review__amount" data-review-amount="true">{{ amount }}</p>
      <p v-if="blessing" class="flare-rp-review__blessing">{{ blessing }}</p>
    </div>
    <FlareDescriptionList v-if="facts.length" :items="facts" appearance="card" variant="aligned" />
    <p v-if="editable" class="flare-rp-review__hint">{{ t("redPacket.authorize") }}</p>
    <div class="flare-rp-review__submit">
      <FlareStatusBanner v-if="error" role="alert" tone="danger" :text="error" />
      <FlareButton
        block wrap
        size="lg"
        variant="primary"
        :label="submitLabel ?? t('redPacket.send')"
        :loading="busy"
        data-review-submit="true"
        @click="emit('submit')"
      />
      <FlareButton v-if="editable" block variant="text" data-review-edit :disabled="busy" :label="t('redPacket.edit')" @click="emit('edit')" />
    </div>
  </section>
</template>

<style scoped>
.flare-rp-review {
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-lg);
  max-width: 480px;
  margin: var(--flare-size-spacing-2xl) auto;
  min-width: 0;
  color: var(--flare-color-text-primary);
}
.flare-rp-review__body {
  display: grid;
  justify-items: center;
  gap: var(--flare-size-spacing-sm);
  padding-inline: var(--flare-size-spacing-lg);
  margin-bottom: var(--flare-size-spacing-xl);
  text-align: center;
}
.flare-rp-review__amount {
  margin: 0;
  font-size: var(--flare-size-component-red-packet-amount-font-size-wide);
  line-height: var(--flare-size-line-height-tight);
  font-weight: var(--flare-size-font-weight-semibold);
  font-variant-numeric: tabular-nums;
  overflow-wrap: anywhere;
}
.flare-rp-review__body h2 { margin: 0; overflow-wrap: anywhere; font-size: var(--flare-size-font-size-4xl); }
.flare-rp-review__hint { margin: 0; font-size: var(--flare-size-font-size-md); color: var(--flare-color-text-secondary); }
.flare-rp-review__blessing {
  margin: 0;
  font-size: var(--flare-size-font-size-xl);
  color: var(--flare-color-text-secondary);
  overflow-wrap: anywhere;
}
/* The kit primary key re-tinted to the packet red, as the composer does. */
.flare-rp-review__submit {
  --flare-color-primary: var(--flare-color-red-packet-end);
  --flare-color-primary-hover: var(--flare-color-red-packet-end-hover);
  --flare-color-primary-active: var(--flare-color-red-packet-end-active);
  display: grid;
  gap: var(--flare-size-spacing-md);
  margin-top: var(--flare-size-spacing-lg);
}
</style>
