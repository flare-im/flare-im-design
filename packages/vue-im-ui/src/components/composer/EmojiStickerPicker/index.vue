<script setup lang="ts">
import { onScopeDispose, toRef, watch } from "vue";
import { COMPOSER_EMOJI_ITEMS, type ComposerEmojiAssetItem } from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import { COMPOSER_STICKER_PACKS, type ComposerStickerItem } from "../ComposerEmojiStickerPopover/composerStickers";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import FrozenStickerThumb from "../FrozenStickerThumb/index.vue";
import ComposerPickerPanel from "../ComposerPickerPanel.vue";
import { emojiLabel, useEmojiStickerCatalog, type ComposerStickerPick } from "./useEmojiStickerCatalog";

export type { ComposerStickerPick } from "./useEmojiStickerCatalog";

/**
 * The emoji and sticker picker (the prototype lab's version, the same on a phone and a desktop): a 表情 / 贴纸
 * segmented control and a close key on top, then a filled search over 全部表情 in eight 46×44 cells, or the sticker
 * packs by name with the "tap to send" hint over the pack's tiles.
 */
const props = withDefaults(
  defineProps<{
    /** 由父级工具栏决定打开表情还是贴纸 */
    activeTab: "emoji" | "sticker";
    /** Emoji only: no 贴纸 mode. */
    emojiOnly?: boolean;
    /** Stickers only: no 表情 mode (a standalone sticker picker). */
    stickerOnly?: boolean;
    sending?: boolean;
    disabled?: boolean;
    /** Explanation for disabled sticker cells. Emoji remain available. */
    disabledReason?: string;
    /**
     * The host's recently used emoji keys for this app and account, newest first (spec/emoji-recent-vectors.json).
     * Read once when the picker opens, so the row never reorders under the pointer; the host records each
     * `insertEmoji` and the next opening shows it. Keys the resources no longer have are skipped.
     */
    recentEmoji?: readonly string[];
  }>(),
  {
    activeTab: "emoji",
    emojiOnly: false,
    stickerOnly: false,
    sending: false,
    disabled: false,
    recentEmoji: () => [],
  },
);

const emit = defineEmits<{
  (event: "insertEmoji", key: string): void;
  (event: "sendSticker", payload: { picks: ComposerStickerPick[] }): void;
  (event: "update:activeTab", tab: "emoji" | "sticker"): void;
  (event: "close"): void;
}>();

const { t } = useFlareI18nOptional();
const {
  emojiQuery, stickerPackTab, recentEmojiItems, searchedEmojiItems,
  currentStickerPackItems, recentStickerItemsInPack, rememberSticker,
} = useEmojiStickerCatalog([...props.recentEmoji], toRef(props, "activeTab"));

function packLabel(packageId: string, title: string): string {
  return packageId === "classic" ? t("sticker.classicPack") : packageId === "gifs" ? t("sticker.defaultPack") : title;
}

function stickerLabel(item: ComposerStickerItem): string {
  return t("sticker.item", { id: item.stickerId });
}

function onPickEmoji(item: ComposerEmojiAssetItem): void {
  emit("insertEmoji", item.key);
}

let generation = 0;
watch(() => props.disabled || props.sending, () => { generation++; });
onScopeDispose(() => { generation++; });
async function onPickSticker(item: ComposerStickerItem): Promise<void> {
  if (props.disabled || props.sending) return;
  const mine = generation;
  const url = await item.loadUrl();
  if (mine !== generation || props.disabled || props.sending || !url) return;
  rememberSticker(item);
  emit("sendSticker", { picks: [{ stickerId: item.stickerId, packageId: item.packageId, url }] });
}

function setTab(tab: "emoji" | "sticker"): void {
  emit("update:activeTab", tab);
}
</script>

<template>
  <ComposerPickerPanel
    v-model="emojiQuery"
    class="composer-emoji-sticker-panel"
    :label="t('emoji.panel')"
    :close-label="t('chat.closeEmojiPanel')"
    :search-placeholder="!stickerOnly && activeTab === 'emoji' ? t('emoji.search') : undefined"
    @close="emit('close')"
  >
    <template #header>
      <div v-if="!emojiOnly && !stickerOnly" class="panel-modes" role="group" :aria-label="t('emoji.panel')">
        <button type="button" class="mode-tab" :class="{ 'is-active': activeTab === 'emoji' }" :aria-pressed="activeTab === 'emoji'" @click="setTab('emoji')">
          {{ t("composer.emoji") }}
        </button>
        <button type="button" class="mode-tab" :class="{ 'is-active': activeTab === 'sticker' }" :aria-pressed="activeTab === 'sticker'" @click="setTab('sticker')">
          {{ t("composer.sticker") }}
        </button>
      </div>
    </template>

    <template v-if="!stickerOnly && activeTab === 'emoji'">
      <div class="panel-scroll">
        <section v-if="searchedEmojiItems" class="panel-section">
          <div v-if="searchedEmojiItems.length" class="asset-grid asset-grid--emoji">
            <button
              v-for="item in searchedEmojiItems"
              :key="'q-' + item.id"
              type="button"
              class="asset-cell"
              :title="emojiLabel(item.key)"
              :aria-label="emojiLabel(item.key)"
              @click="onPickEmoji(item)"
            >
              <FrozenStickerThumb :load-src="item.loadPreviewUrl" alt="" />
            </button>
          </div>
          <p v-else class="section-empty" role="status">{{ t("emoji.empty") }}</p>
        </section>
        <template v-else>
          <section v-if="recentEmojiItems.length > 0" class="panel-section panel-section--recent-emoji">
            <h3 class="section-heading">{{ t("emoji.recent") }}</h3>
            <div class="asset-grid asset-grid--emoji">
              <button
                v-for="item in recentEmojiItems"
                :key="'r-' + item.id"
                type="button"
                class="asset-cell"
                :title="emojiLabel(item.key)"
                :aria-label="emojiLabel(item.key)"
                @click="onPickEmoji(item)"
              >
                <FrozenStickerThumb :load-src="item.loadPreviewUrl" alt="" />
              </button>
            </div>
          </section>
          <section class="panel-section">
            <h3 class="section-heading">{{ t("emoji.all") }}</h3>
            <div class="asset-grid asset-grid--emoji">
              <button
                v-for="item in COMPOSER_EMOJI_ITEMS"
                :key="item.id"
                type="button"
                class="asset-cell"
                :title="emojiLabel(item.key)"
                :aria-label="emojiLabel(item.key)"
                @click="onPickEmoji(item)"
              >
                <FrozenStickerThumb :load-src="item.loadPreviewUrl" alt="" />
              </button>
            </div>
          </section>
        </template>
      </div>
    </template>

    <template v-else>
      <div class="panel-packs">
        <div v-if="COMPOSER_STICKER_PACKS.length > 1" class="panel-modes" role="group" :aria-label="t('sticker.packs')">
          <button
            v-for="pack in COMPOSER_STICKER_PACKS"
            :key="pack.packageId"
            type="button"
            class="mode-tab"
            :class="{ 'is-active': stickerPackTab === pack.packageId }"
            :aria-pressed="stickerPackTab === pack.packageId"
            @click="stickerPackTab = pack.packageId"
          >
            {{ packLabel(pack.packageId, pack.title) }}
          </button>
        </div>
        <p v-if="!disabled && !sending" class="panel-hint">{{ t("sticker.tapToSend") }}</p>
      </div>
      <div class="panel-scroll">
        <section v-if="recentStickerItemsInPack.length > 0" class="panel-section">
          <h3 class="section-heading">{{ t("sticker.recent") }}</h3>
          <div class="asset-grid asset-grid--sticker">
            <button
              v-for="item in recentStickerItemsInPack"
              :key="'rs-' + item.id"
              type="button"
              class="asset-cell asset-cell--sticker"
              :disabled="disabled || sending"
              :title="disabled && disabledReason || stickerLabel(item)"
              :aria-description="disabled ? disabledReason : undefined"
              :aria-label="stickerLabel(item)"
              @click="onPickSticker(item)"
            >
              <FrozenStickerThumb :load-src="item.loadPreviewUrl" alt="" object-fit="cover" />
            </button>
          </div>
        </section>
        <section class="panel-section">
          <div v-if="currentStickerPackItems.length > 0" class="asset-grid asset-grid--sticker">
            <button
              v-for="item in currentStickerPackItems"
              :key="'p-' + item.id"
              type="button"
              class="asset-cell asset-cell--sticker"
              :disabled="disabled || sending"
              :title="disabled && disabledReason || stickerLabel(item)"
              :aria-description="disabled ? disabledReason : undefined"
              :aria-label="stickerLabel(item)"
              @click="onPickSticker(item)"
            >
              <FrozenStickerThumb :load-src="item.loadPreviewUrl" alt="" object-fit="cover" />
            </button>
          </div>
          <p v-else class="section-empty">{{ t("sticker.empty") }}</p>
        </section>
      </div>
    </template>
  </ComposerPickerPanel>
</template>

<style scoped src="./emoji-sticker-picker.css"></style>
