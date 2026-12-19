<script setup lang="ts">
// 开红包浮层 —— 遮罩上居中的红色信封:弧形封盖、发送人、祝福语、封盖接缝上的金色「开」。
//
// 它只画:能不能领、领到多少由插件服务端决定,宿主把结论换成 `state` 传进来。`open` 是可见性
// (与 FlareModal 同名同义),`@open` 是点了「开」—— 宿主据此调 claim 并把 state 置为 opening。
// 滚动锁、焦点陷阱、Escape、平台返回键与传送目标来自 useFlareModalSurface,与其它模态面共用一个栈。
//
// DOM 契约:面上有 role="dialog"、aria-modal、aria-label(「X的红包」)与 data-flare-presentation="dialog";
// 遮罩带共用类 `flare-overlay-scrim`。关闭键在信封下方,但仍在面内,Tab 够得着它。
import { NIcon } from "naive-ui";
import { computed, getCurrentInstance, nextTick, ref } from "vue";
import { vFlareLoop } from "../../composables/visible-loop";
import { useDismissibleOverlayMotion } from "../general/overlay-motion";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import { flareRedPacketOpenSheetKeys, type FlareRedPacketOpenState } from "../../shared/contracts/red-packet";
import { flareIcons } from "../../shared/icons";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareModalSurface } from "../../shared/useModalSurface";

const props = withDefaults(
  defineProps<{
    /** Whether the sheet is shown. */
    open: boolean;
    senderName: string;
    senderAvatar?: string;
    blessing: string;
    /** Packet kind under the sender, e.g. "拼手气红包". */
    kindLabel?: string;
    /**
     * `ready` offers 开; `opening` waits while the host claims; the others say why nothing opens (`refunded` for
     * PACKET_REFUNDED or the public status refunded — not `expired`).
     */
    state?: FlareRedPacketOpenState;
    /** Host notice that replaces the default copy of a non-ready state, e.g. "仅 TA 可领取". */
    message?: string;
    /**
     * From the viewer's personal layer: a finished, expired or refunded sheet offers the details key only when true. A
     * notEligible sheet never offers it — the server returns nothing to a non-designated viewer.
     */
    canViewDetails?: boolean;
    /** The host can re-read the result after an opening error without issuing another claim. */
    reviewOnError?: boolean;
  }>(),
  { state: "ready", canViewDetails: true },
);
const emit = defineEmits<{
  (e: "open"): void;
  (e: "viewDetails"): void;
  (e: "close"): void;
}>();

const { t } = useFlareI18nOptional();
const instance = getCurrentInstance();
const surfaceEl = ref<HTMLElement | null>(null);

const title = computed(() => t("redPacket.fromSender", { name: props.senderName }));
const opening = computed(() => props.state === "opening");
// 开 stays on the face while it can still be pressed (ready), is being pressed (opening) or can be
// pressed again after a failed attempt (error).
const keys = computed(() => flareRedPacketOpenSheetKeys(props.state, props.canViewDetails));
const checking = computed(() => props.reviewOnError && props.state === "error");
const showsCoin = computed(() => keys.value.coin && !checking.value);
const showsDetails = computed(() => keys.value.details || (props.reviewOnError === true && props.state === "error" && props.canViewDetails));
const notice = computed(() => {
  if (checking.value) return t("redPacket.waiting");
  switch (props.state) {
    case "finished":
      return props.message || t("redPacket.empty");
    case "expired":
      return props.message || t("redPacket.late");
    case "refunded":
      return props.message || t("redPacket.refundedNotice");
    case "notEligible":
      return props.message || t("redPacket.private");
    default:
      return t("redPacket.tap");
  }
});
const coinLabel = computed(() => t("redPacket.openAction"));
// One ideograph fills the coin; a word ("Open") is set smaller so it stays inside it.
const coinWord = computed(() => coinLabel.value.length > 2);

// §12.12: while the host claims, nothing closes the sheet (Esc, back, scrim, close key).
const motion = useDismissibleOverlayMotion("modal", () => emit("close"));
function requestClose(): void {
  if (props.open && !opening.value) motion.requestClose();
}
let claiming = false;
function pressCoin(): void {
  if (claiming || !props.open || !showsCoin.value || opening.value) return;
  claiming = true;
  emit("open");
  void nextTick(() => { claiming = false; });
}

// 平台返回键只在宿主真的接了 close 时才接管。
const { overlayContainer } = useFlareModalSurface({
  open: () => props.open,
  surface: surfaceEl,
  nativeBack: () => Boolean(instance?.vnode.props?.onClose),
  dismissible: () => !opening.value,
  onRequestClose: requestClose,
});
</script>

<template>
  <Teleport :to="overlayContainer">
    <transition appear :css="false" @enter="motion.enter" @leave="motion.leave">
      <div v-if="open" class="flare-overlay-scrim flare-rp-open-scrim" @click="requestClose">
        <div
          ref="surfaceEl"
          class="flare-rp-open"
          :class="`is-${state}`"
          role="dialog"
          aria-modal="true"
          :aria-label="title"
          :aria-busy="opening || undefined"
          tabindex="-1"
          data-flare-presentation="dialog"
          :data-state="state"
          @click.stop
          @keydown.enter.self.prevent="showsCoin && pressCoin()"
        >
          <div class="flare-rp-open__envelope">
            <div class="flare-rp-open__cover">
              <div class="flare-rp-open__sender">
                <FlareAvatar :name="senderName" :avatar-url="senderAvatar" :size="34" />
                <span class="flare-rp-open__sender-name">{{ kindLabel ? t("redPacket.issued", { name: senderName, kind: kindLabel }) : title }}</span>
              </div>
              <p class="flare-rp-open__headline">{{ blessing }}</p>
            </div>
            <button
              v-if="showsCoin"
              type="button"
              class="flare-rp-open__coin"
              :class="{ 'is-word': coinWord }"
              :disabled="opening"
              :aria-busy="opening"
              :aria-label="opening ? t('redPacket.busy') : coinLabel"
              @click="pressCoin"
            >
              <template v-if="opening">
                <n-icon class="flare-rp-open__coin-clock" size="var(--flare-size-icon-size-xl)" aria-hidden="true" :component="flareIcons.clock" />
                <span v-flare-loop="true" class="flare-rp-open__coin-spinner" aria-hidden="true" />
              </template>
              <span v-else class="flare-rp-open__coin-glyph" aria-hidden="true">{{ coinLabel }}</span>
            </button>
            <span v-else class="flare-rp-open__seal" data-static-seal aria-hidden="true">
              <n-icon :size="33" aria-hidden="true" :component="state === 'notEligible' ? flareIcons.lock : flareIcons.clock" />
            </span>
            <div class="flare-rp-open__foot" aria-live="polite">
              <span v-if="opening" role="status">{{ t("redPacket.busy") }}</span>
              <span v-else-if="state === 'error' && !checking" role="alert">{{ message || t("redPacket.openFailed") }}</span>
              <span v-else>{{ notice }}</span>
            </div>
          </div>
          <button v-if="showsDetails" type="button" class="flare-rp-open__details" @click="emit('viewDetails')">
            {{ checking ? t("redPacket.checkClaim") : t("redPacket.viewDetails") }}
          </button>
            <FlareIconButton
              class="flare-rp-open__close"
              data-flare-overlay-chrome
              :icon="flareIcons.close"
              :ariaLabel="t('common.close')"
              :disabled="opening"
              tint="var(--flare-color-red-packet-on-surface)"
              background="transparent"
              @click="requestClose"
            />
        </div>
      </div>
    </transition>
  </Teleport>
</template>

<style scoped>
.flare-rp-open-scrim {
  position: fixed;
  inset: 0;
  z-index: var(--flare-z-index-modal);
  display: flex;
  align-items: center;
  justify-content: center;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-xl) var(--flare-size-spacing-lg);
  background: var(--flare-color-scrim);
  overflow-y: auto;
}

.flare-rp-open {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-xl);
  width: min(320px, 100%);
  margin: auto;
  outline: none;
}
.flare-rp-open__envelope {
  --coin: 88px;
  position: relative;
  box-sizing: border-box;
  width: 100%;

  display: flex;
  flex-direction: column;
  border-radius: var(--flare-size-radius-2xl);
  overflow: hidden;
  color: var(--flare-color-red-packet-on-surface);
  background: var(--flare-color-red-packet-end-hover);
  box-shadow: var(--flare-shadow-xl);
}
.flare-rp-open__close { border: 1px solid currentColor; border-radius: 50%; }
.flare-rp-open__cover {
  position: relative;
  isolation: isolate;
  padding: 42px var(--flare-size-spacing-xl) 72px;
  text-align: center;
}
.flare-rp-open__cover::before {
  content: "";
  position: absolute;
  inset: 0 -35%;
  border-radius: 0 0 50% 50% / 0 0 42% 42%;
  background: var(--flare-color-red-packet-end);
  border-bottom: 1px solid var(--flare-color-red-packet-gold-deep);
  z-index: -1;
}
.flare-rp-open__envelope:has([data-static-seal]), .flare-rp-open__envelope:has([data-static-seal]) .flare-rp-open__cover::before {
  background: color-mix(in srgb, var(--flare-color-red-packet-end) 64%, var(--flare-color-text-primary));
}
.flare-rp-open__sender {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: var(--flare-size-spacing-sm);
}
.flare-rp-open__sender-name {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: var(--flare-size-font-size-xl);
  font-weight: var(--flare-size-font-weight-semibold);
  color: var(--flare-color-red-packet-on-surface);
}
.flare-rp-open__headline {
  margin: 28px 0 0;
  font-size: var(--flare-size-font-size-5xl);
  line-height: var(--flare-size-line-height-normal);
  font-weight: var(--flare-size-font-weight-semibold);
  overflow-wrap: anywhere;
  text-wrap: balance;
}
.flare-rp-open__coin, .flare-rp-open__seal {
  position: relative;
  z-index: 2;
  flex: 0 0 auto;
  align-self: center;
  width: var(--coin);
  height: var(--coin);
  margin-top: calc(var(--coin) / -2);
  padding: 0;
  border: none;
  border-radius: 50%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--flare-color-red-packet-end);
  background: var(--flare-color-red-packet-gold);
  box-shadow: inset 0 0 0 4px var(--flare-color-red-packet-gold), inset 0 0 0 5px var(--flare-color-red-packet-gold-deep);
}
.flare-rp-open button { cursor: pointer; }
.flare-rp-open__coin:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 4px; }
.flare-rp-open__coin:disabled { cursor: default; }
.flare-rp-open__coin-glyph {
  font-size: calc(var(--coin) * 0.42);
  font-weight: var(--flare-size-font-weight-bold);
  line-height: 1;
}
.flare-rp-open__coin.is-word .flare-rp-open__coin-glyph { font-size: var(--flare-size-font-size-3xl); }
/* Reduced motion's progress: a ring in place of the flip (§7). */
.flare-rp-open__coin-spinner {
  display: none;
  width: calc(var(--coin) * 0.3);
  height: calc(var(--coin) * 0.3);
  border-radius: 50%;
  border: 2px solid currentColor;
  border-top-color: transparent;
}
@keyframes flare-rp-coin-spin { to { transform: rotate(360deg); } }
.flare-rp-open__busy { color: var(--flare-color-red-packet-gold); }
@media (prefers-reduced-motion: no-preference) {
  .flare-rp-open__coin { transition: transform var(--flare-transition-fast); }
  .flare-rp-open__coin:hover:not(:disabled) { transform: scale(1.04); }
  .flare-rp-open__coin:active:not(:disabled) { transform: scale(0.96); }
  .flare-rp-open__coin .flare-rp-open__coin-clock { display: none; }
  .flare-rp-open__coin-spinner {
    display: inline-block;
    animation: flare-rp-coin-spin var(--flare-transition-refresh-loop) infinite;
    animation-play-state: var(--flare-loop-state, paused);
  }
}
.flare-rp-open__foot { padding: var(--flare-size-spacing-xl) var(--flare-size-spacing-lg) 35px; text-align: center; overflow-wrap: anywhere; }
.flare-rp-open__details {
  width: 100%;
  min-height: var(--flare-size-layout-touch-target);
  border: none;
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
  color: var(--flare-color-text-primary);
  font-size: var(--flare-size-font-size-xl);
}
.flare-rp-open__details:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
</style>
