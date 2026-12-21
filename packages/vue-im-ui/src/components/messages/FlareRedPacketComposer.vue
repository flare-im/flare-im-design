<script setup lang="ts">
// 发红包表单 —— 种类分段、金额、个数(拼手气 / 普通)、收款人插槽(专属)、祝福语、大字总额和「塞钱进红包」。
//
// 组件只做格式限制:金额只收数字和币种小数位以内的小数(currencyExponent,0 位时不收小数点),个数只收数字
// (spec/red-packet-vectors.json)。
// 上下限、余额和总额都由宿主算好再传回来;专属红包的收款人由宿主用成员选择组件填进 `recipient` 插槽。
import { computed, ref, useId, watch } from "vue";
import FlareButton from "../general/FlareButton.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIconTile from "../general/FlareIconTile.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareSegmentedControl from "../general/FlareSegmentedControl.vue";
import {
  flareRedPacketAmountMinor,
  flareRedPacketAmountText,
  flareRedPacketExponent,
  sanitizeRedPacketAmount,
  sanitizeRedPacketCount,
  type FlareRedPacketKind,
  type FlareRedPacketField,
} from "../../shared/contracts/red-packet";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";

const props = withDefaults(
  defineProps<{
    /** Kinds the host offers, in segment order; a 1:1 conversation passes only `normal` (no switch, no count). */
    kinds: ReadonlyArray<FlareRedPacketKind>;
    /** The total the host computed, already formatted ("¥0.00"); drawn large. */
    total: string;
    error?: string;
    /** Scope validation to a field; service failures use `form`. Omitted retains amount-error behavior. */
    errorField?: FlareRedPacketField | "form";
    /** The create command is in flight: every field and the button are locked, with progress on the button. */
    busy?: boolean;
    /**
     * The original command's outcome is unknown and awaits reconciliation: the form is read-only and the
     * button cannot be pressed, without progress. The host usually explains why in a StatusBanner above.
     */
    locked?: boolean;
    submitLabel?: string;
    /**
     * The currency's ISO 4217 exponent from the plugin's limits (0 JPY, 2 CNY, 3 KWD): the amount field keeps at
     * most that many decimals (whole numbers at 0) and its placeholder has that many. The host turns the text into
     * minor units with `flareRedPacketAmountMinor(amount, currencyExponent)`.
     */
    currencyExponent?: number;
    /** Symbol drawn before the amount field ("¥"); none when absent. */
    currencySymbol?: string;
    /** The group's head count: redPacket.groupMembers under the count row (groups only, never 1:1). */
    memberCount?: number;
    conversationName?: string;
    conversationAvatar?: string;
  }>(),
  { busy: false, locked: false, currencyExponent: 2 },
);
const kind = defineModel<FlareRedPacketKind>("kind", { default: "lucky" });
const amount = defineModel<string>("amount", { default: "" });
/** Share count for lucky / normal packets in a group; 0 while the field is empty. */
const count = defineModel<number>("count", { default: 0 });
const greeting = defineModel<string>("greeting", { default: "" });
const emit = defineEmits<{ (e: "submit"): void }>();

const { t } = useFlareI18nOptional();
const uid = useId();
const amountId = `flare-rp-amount-${uid}`;
const amountLabelId = `flare-rp-amount-label-${uid}`;
const badgeId = `flare-rp-badge-${uid}`;
const errorId = `flare-rp-error-${uid}`;
const unavailable = computed(() => props.kinds.length === 0);
const countId = `flare-rp-count-${uid}`;
const recipientLabelId = `flare-rp-recipient-${uid}`;
const amountInput = ref<HTMLInputElement>();
const countInput = ref<HTMLInputElement>();
const greetingInput = ref<HTMLInputElement>();
const recipientInput = ref<HTMLFieldSetElement>();
const invalid = (field: FlareRedPacketField) => Boolean(props.error && (props.errorField ?? 'amount') === field);
// A service failure ('form') is a banner above the card; a field error is a caption under its own row.
const formError = computed(() => {
  const field = props.errorField ?? 'amount';
  const shown = field === 'count' ? showsCount.value : field === 'recipient' ? showsRecipient.value : field !== 'form';
  return Boolean(props.error && !shown);
});
function focusField(field: FlareRedPacketField): void {
  if (props.busy || props.locked || unavailable.value) return;
  if (field === 'recipient') recipientInput.value?.querySelector<HTMLButtonElement>('button:not(:disabled)')?.focus();
  else ({ amount: amountInput, count: countInput, greeting: greetingInput })[field].value?.focus();
}
defineExpose({ focusField });

// The model's type admits `undefined` on older TypeScript (5.6 types `defineModel` with a default that way),
// so every read goes through one narrowed value with the same fallback as the default.
const currentKind = computed<FlareRedPacketKind>(() => kind.value ?? "lucky");

// A kind the host no longer offers (a group became a 1:1 chat) snaps to the first one it does.
watch(
  () => [currentKind.value, props.kinds] as const,
  ([current, offered]) => {
    const first = offered[0];
    if (first !== undefined && !offered.includes(current)) kind.value = first;
  },
  { immediate: true },
);

// What the form draws while a stale kind is being snapped: never a kind the host does not offer.
const activeKind = computed<FlareRedPacketKind>(() => {
  const first = props.kinds[0];
  return first === undefined || props.kinds.includes(currentKind.value) ? currentKind.value : first;
});
const kindIndex = computed(() => Math.max(0, props.kinds.indexOf(activeKind.value)));
const kindLabels = computed(() => props.kinds.map((k) => t(`redPacket.segment.${k}`)));
// Only `normal` on offer is a 1:1 conversation: one packet for the one peer, so there is no count to
// ask for and the amount is simply the amount (spec/red-packet-vectors.json → composer).
const direct = computed(() => props.kinds.length === 1 && props.kinds[0] === "normal");
// The amount field means a different thing per kind: the pool, one share, or the one packet.
const amountLabel = computed(() =>
  activeKind.value === "lucky"
    ? t("redPacket.field.total")
    : activeKind.value === "normal" && !direct.value
      ? t("redPacket.field.each")
      : t("redPacket.field.amount"),
);
const showsCount = computed(() => activeKind.value !== "exclusive" && !direct.value);
const showsRecipient = computed(() => activeKind.value === "exclusive");
const countText = computed(() => ((count.value ?? 0) > 0 ? String(count.value) : ""));
const exponent = computed(() => flareRedPacketExponent(props.currencyExponent));
// "0", "0.00", "0.000": the amount the field asks for, in the currency's decimals.
const amountPlaceholder = computed(() => flareRedPacketAmountText("0", exponent.value) ?? "0");

// A currency with fewer decimals (the host switched currency) trims what was typed for the old one.
watch(exponent, (scale) => {
  const current = amount.value ?? "";
  const next = sanitizeRedPacketAmount(current, scale);
  if (next !== current) amount.value = next;
});

function selectKind(index: number): void {
  const next = props.kinds[index];
  if (next && !props.locked) kind.value = next;
}
// The filtered value is written back to the element as well: when filtering leaves the model unchanged
// (a letter typed after "8.88"), Vue has nothing to re-render and the letter would stay on screen.
function onAmountInput(event: Event): void {
  const el = event.target as HTMLInputElement;
  const next = sanitizeRedPacketAmount(el.value, exponent.value);
  if (el.value !== next) el.value = next;
  amount.value = next;
}
function onCountInput(event: Event): void {
  const el = event.target as HTMLInputElement;
  const next = sanitizeRedPacketCount(el.value);
  const text = next > 0 ? String(next) : "";
  if (el.value !== text) el.value = text;
  count.value = next;
}
function onGreetingInput(event: Event): void {
  greeting.value = (event.target as HTMLInputElement).value;
}
function onFieldKeydown(event: KeyboardEvent): void {
  // Let Enter finish Chinese/Japanese composition before it can submit money-related UI.
  if (event.key !== "Enter" || event.isComposing || event.keyCode === 229) return;
  event.preventDefault();
  requestSubmit();
}
// §4.2: no sending a zero total or past a field error. The total is the host's formatted text, so zero is read from
// the amount it is built from: empty or 0 makes every kind's total 0.
const blocked = computed(() => {
  const minor = flareRedPacketAmountMinor(amount.value ?? "", exponent.value);
  return minor === null || /^0+$/.test(minor) || Boolean(props.error && (props.errorField ?? "amount") !== "form");
});
function requestSubmit(): void {
  if (!props.busy && !props.locked && !unavailable.value && !blocked.value) emit("submit");
}
</script>

<template>
  <div
    class="flare-rp-composer"
    :class="{ 'is-locked': locked }"
    :aria-busy="busy || undefined"
    :data-kind="activeKind"
  >
    <div class="flare-rp-composer__body">
      <FlareStatusBanner v-if="formError" :id="errorId" class="flare-rp-composer__banner" role="alert" tone="danger" :text="error!" />
      <fieldset class="flare-rp-composer__fields" :disabled="busy || unavailable" :aria-describedby="error ? errorId : undefined">
      <fieldset v-if="kinds.length > 1" class="flare-rp-composer__set" :disabled="locked">
        <FlareSegmentedControl
          class="flare-rp-composer__kinds"
          :aria-label="t('redPacket.kindLabel')"
          :options="kindLabels"
          :model-value="kindIndex"
          accent="var(--flare-color-red-packet-accent)"
          @update:model-value="selectKind"
        />
      </fieldset>
      <div v-if="conversationName" class="flare-rp-composer__target">
        <FlareAvatar :name="conversationName" :avatar-url="conversationAvatar" :size="29" />
        <span>{{ t("redPacket.to", { name: conversationName }) }}</span>
      </div>
      <div v-if="showsRecipient" class="flare-rp-composer__group">
        <div class="flare-rp-composer__row" :class="{ 'is-invalid': invalid('recipient') }">
          <FlareIconTile icon="person" />
          <span :id="recipientLabelId" class="flare-rp-composer__label">{{ t("redPacket.recipient") }}</span>
          <fieldset ref="recipientInput" class="flare-rp-composer__set flare-rp-composer__recipient" :disabled="locked" :aria-labelledby="recipientLabelId" :aria-invalid="invalid('recipient') || undefined" :aria-describedby="invalid('recipient') ? errorId : undefined">
            <slot name="recipient" />
          </fieldset>
        </div>
        <p v-if="invalid('recipient')" :id="errorId" class="flare-rp-composer__field-error" role="alert">{{ error }}</p>
      </div>
      <div class="flare-rp-composer__group">
        <div class="flare-rp-composer__row flare-rp-composer__money" :class="{ 'is-invalid': invalid('amount'), 'has-currency': Boolean(currencySymbol) }">
          <span class="flare-rp-composer__label">
            <span v-if="activeKind === 'lucky'" :id="badgeId" class="flare-rp-composer__badge" data-lucky-badge="true">{{ t("redPacket.badge.luckyShort") }}</span>
            <label :id="amountLabelId" :for="amountId">{{ amountLabel }}</label>
          </span>
          <span v-if="currencySymbol" class="flare-rp-composer__currency" aria-hidden="true" data-currency-symbol="true">{{ currencySymbol }}</span>
          <input
            ref="amountInput"
            :id="amountId"
            class="flare-rp-composer__input flare-rp-composer__amount"
            type="text"
            :inputmode="exponent > 0 ? 'decimal' : 'numeric'"
            autocomplete="off"
            :placeholder="amountPlaceholder"
            :size="currencySymbol ? Math.max((amount ?? '').length, amountPlaceholder.length, 1) : undefined"
            :readonly="locked"
            :value="amount"
            :aria-labelledby="activeKind === 'lucky' ? `${badgeId} ${amountLabelId}` : undefined"
            :aria-invalid="invalid('amount') || undefined"
            :aria-describedby="invalid('amount') ? errorId : undefined"
            @input="onAmountInput"
            @keydown="onFieldKeydown"
          />
        </div>
        <p v-if="invalid('amount')" :id="errorId" class="flare-rp-composer__field-error" role="alert">{{ error }}</p>
        <div v-if="showsCount" class="flare-rp-composer__row" :class="{ 'is-invalid': invalid('count') }">
          <label class="flare-rp-composer__label" :for="countId">{{ t("redPacket.field.count") }}</label>
          <input
            ref="countInput"
            :id="countId"
            class="flare-rp-composer__input"
            type="text"
            inputmode="numeric"
            autocomplete="off"
            :placeholder="t('redPacket.countPlaceholder')"
            :readonly="locked"
            :value="countText"
            :aria-invalid="invalid('count') || undefined"
            :aria-describedby="invalid('count') ? errorId : undefined"
            @input="onCountInput"
            @keydown="onFieldKeydown"
          />
          <span v-if="t('redPacket.countUnit')" class="flare-rp-composer__unit" aria-hidden="true" data-count-unit="true">{{ t("redPacket.countUnit") }}</span>
        </div>
        <p v-if="showsCount && invalid('count')" :id="errorId" class="flare-rp-composer__field-error" role="alert">{{ error }}</p>
      </div>
      <p class="flare-rp-composer__members">
        {{ t(`redPacket.hint.${direct ? 'direct' : activeKind}`) }}
        <span v-if="showsCount && memberCount !== undefined" data-member-count="true">{{ t("redPacket.groupMembers", { count: memberCount }) }}</span>
      </p>
      <div class="flare-rp-composer__group flare-rp-composer__group--greeting" :class="{ 'is-invalid': invalid('greeting') }">
        <label class="flare-rp-composer__row">
          <span>{{ t("redPacket.field.greeting") }}</span>
          <input
          ref="greetingInput"
          class="flare-rp-composer__input flare-rp-composer__greeting"
          type="text"
          autocomplete="off"
          :aria-label="t('redPacket.field.greeting')"
          :placeholder="t('redPacket.defaultGreeting')"
          maxlength="128"
          :readonly="locked"
          :value="greeting"
          :aria-invalid="invalid('greeting') || undefined"
          :aria-describedby="invalid('greeting') ? errorId : undefined"
          @input="onGreetingInput"
          @keydown="onFieldKeydown"
        />
        </label>
        <p v-if="invalid('greeting')" :id="errorId" class="flare-rp-composer__field-error" role="alert">{{ error }}</p>
      </div>
    </fieldset>
    </div>
    <footer class="flare-rp-composer__footer">
      <div class="flare-rp-composer__summary">
        <span>{{ t("redPacket.sum") }}</span>
        <p class="flare-rp-composer__total" aria-live="polite">{{ total }}</p>
      </div>
      <div class="flare-rp-composer__submit">
        <FlareButton
          block
          size="lg"
          variant="primary"
          :label="submitLabel ?? t('redPacket.putMoneyIn')"
          :loading="busy"
          :disabled="locked || unavailable || blocked"
          @click="requestSubmit"
        />
        <p class="flare-rp-composer__notice"><FlareIcon name="lock" size="sm" /> {{ t("redPacket.next") }}</p>
      </div>
    </footer>
  </div>
</template>

<style scoped>
.flare-rp-composer {
  display: flex;
  flex-direction: column;
  flex: 1 1 auto;
  height: 100%;
  min-height: 0;
  width: 100%;
  max-width: 480px;
  min-width: 0;
  margin-inline: auto;
  color: var(--flare-color-text-primary);
  font-size: var(--flare-size-font-size-xl);
}
.flare-rp-composer__body {
  flex: 1 1 auto;
  min-height: 0;
  overflow-y: auto;
  -webkit-overflow-scrolling: touch;
  overscroll-behavior-y: contain;
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-md);
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) var(--flare-size-spacing-lg);
  box-sizing: border-box;
}
.flare-rp-composer__footer {
  flex: none;
  display: flex;
  flex-direction: column;
  gap: var(--flare-size-spacing-md);
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) calc(var(--flare-size-spacing-lg) + env(safe-area-inset-bottom, 0px));
  border-top: 1px solid var(--flare-color-border-primary);
  background: var(--flare-color-bg-primary);
  box-sizing: border-box;
}
.flare-rp-composer__fields, .flare-rp-composer__set {
  border: none;
  min-width: 0;
  margin: 0;
  padding: 0;
}
.flare-rp-composer__fields { display: flex; flex-direction: column; gap: var(--flare-size-spacing-lg); }
.flare-rp-composer__kinds {
  display: grid;
  min-height: 50px;
  width: 100%;
  box-sizing: border-box;
  background: var(--flare-color-bg-tertiary);
  --flare-size-font-size-md: var(--flare-size-font-size-xl);
}
.flare-rp-composer__group {
  border-radius: var(--flare-size-radius-2xl);
  background: var(--flare-color-bg-primary);

  overflow: hidden;
}
.flare-rp-composer__group:focus-within { outline: 2px solid var(--flare-color-border-selected); }
.flare-rp-composer__row, .flare-rp-composer__target, .flare-rp-composer__notice, .flare-rp-composer__summary {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  overflow-wrap: anywhere;
}
.flare-rp-composer__target, .flare-rp-composer__notice { justify-content: center; }
.flare-rp-composer__target :deep(.im-avatar) { flex: none; }
.flare-rp-composer__row {
  min-height: var(--flare-size-component-red-packet-form-row-height);
  padding-inline: var(--flare-size-spacing-lg);
}
.flare-rp-composer__row + .flare-rp-composer__row { border-top: 1px solid var(--flare-color-border-secondary); }
.flare-rp-composer__money { align-items: baseline; flex-wrap: wrap; padding-block: var(--flare-size-spacing-lg) var(--flare-size-spacing-md); }
.flare-rp-composer__money .flare-rp-composer__label { flex-basis: 100%; }
.flare-rp-composer__input {
  flex: 1 1 0;
  min-width: 0;
  min-height: var(--flare-size-layout-touch-target);
  padding: 0;
  border: none;
  outline: none;
  background: transparent;
  font: inherit;
  font-size: var(--flare-size-font-size-2xl);
  color: var(--flare-color-text-primary);
  text-align: end;
  font-variant-numeric: tabular-nums;
}
.flare-rp-composer__amount { font-size: clamp(1.875rem, 10cqi, 2.75rem); text-align: start; font-weight: var(--flare-size-font-weight-semibold); }
.flare-rp-composer__currency { font-size: var(--flare-size-font-size-auth-title); }
.flare-rp-composer__badge { position: absolute; width: 1px; height: 1px; clip-path: inset(50%); overflow: hidden; }
.flare-rp-composer__input::placeholder, .flare-rp-composer__unit, .flare-rp-composer.is-locked .flare-rp-composer__input { color: var(--flare-color-text-secondary); }
.flare-rp-composer__row.is-invalid, .flare-rp-composer__group--greeting.is-invalid { background: var(--flare-color-message-failed-background); }
.flare-rp-composer__field-error {
  margin: 0;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-lg);
  font-size: var(--flare-size-font-size-lg);
  color: var(--flare-color-error-text);
  overflow-wrap: anywhere;
}
.flare-rp-composer__members, .flare-rp-composer__notice {
  margin: 0;
  font-size: var(--flare-size-font-size-lg);
  color: var(--flare-color-text-secondary);
}
.flare-rp-composer__members { margin: calc(-1 * var(--flare-size-spacing-sm)) var(--flare-size-spacing-xs) 0; }
.flare-rp-composer__members span { margin-inline-start: var(--flare-size-spacing-sm); }
.flare-rp-composer__greeting { text-align: start; }
.flare-rp-composer__recipient { flex: 1; display: flex; align-items: center; justify-content: flex-end; }
.flare-rp-composer__summary { margin: 0; flex-wrap: wrap; justify-content: space-between; }
.flare-rp-composer__total {
  margin: 0;
  min-width: 0;
  font-size: var(--flare-size-font-size-5xl);
  font-weight: var(--flare-size-font-weight-semibold);
  font-variant-numeric: tabular-nums;
}
.flare-rp-composer__submit {
  --flare-color-primary: var(--flare-color-red-packet-end);
  --flare-color-primary-hover: var(--flare-color-red-packet-end-hover);
  --flare-color-primary-active: var(--flare-color-red-packet-end-active);
}
.flare-rp-composer__notice { margin-top: var(--flare-size-spacing-md); }
@media (max-width: 640px) {
  .flare-rp-composer__submit :deep(.flare-button) {
    height: auto;
    min-height: var(--flare-size-layout-touch-target);
  }
}
</style>
