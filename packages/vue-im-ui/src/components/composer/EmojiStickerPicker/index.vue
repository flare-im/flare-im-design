<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { HappyOutline } from "../../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import { COMPOSER_EMOJI_ITEMS, emojiAssetRuntimeLabel, type ComposerEmojiAssetItem } from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import { emojiPackLabel } from "../../../utils/emojiPackI18n";
import { currentFlareRuntimeLocale } from "../../../shared/i18n/messages";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import {
  COMPOSER_STICKER_PACKS,
  resolveStickerUrlByPackageAndId,
  type ComposerStickerPack,
  type ComposerStickerItem,
} from "../ComposerEmojiStickerPopover/composerStickers";
import FrozenStickerThumb from "../FrozenStickerThumb/index.vue";
import FlareSearchBar from "../../general/FlareSearchBar.vue";
import { flareVisibleRecentEmoji } from "../../../shared/contracts/emoji-recent";

export type ComposerStickerPick = {
  stickerId: string;
  packageId: string;
  url: string;
};

const props = withDefaults(
  defineProps<{
    /** 由父级工具栏决定Open表情还是贴纸 */
    activeTab: "emoji" | "sticker";
    /** 仅表情：隐藏底部贴纸包 / @ 切换条 */
    emojiOnly?: boolean;
    /** 仅贴纸：隐藏表情页签，直接停在贴纸包（用于独立贴纸选择器）。 */
    stickerOnly?: boolean;
    canSend?: boolean;
    sending?: boolean;
    disabled?: boolean;
    showSendButton?: boolean;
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
    canSend: false,
    sending: false,
    disabled: false,
    showSendButton: true,
    recentEmoji: () => [],
  },
);

const emit = defineEmits<{
  (event: "insertEmoji", key: string): void;
  (event: "sendSticker", payload: { picks: ComposerStickerPick[] }): void;
  (event: "sendText"): void;
  (event: "update:activeTab", tab: "emoji" | "sticker"): void;
}>();

const { t } = useFlareI18nOptional();

const RECENT_STICKER_KEY = "flare-im-ui-composer-recent-sticker-ids";
const MAX_RECENT = 20;

const stickerPackTab = ref("classic");

// The recent row as it was when the picker opened (P6-3): inserting keeps every cell where it is.
const recentEmojiAtOpen = [...props.recentEmoji];
const recentStickerIds = ref<string[]>([]);
const emojiQuery = ref("");

function loadRecent(key: string): string[] {
  if (typeof localStorage === "undefined") return [];
  try {
    const raw = localStorage.getItem(key);
    const parsed = raw ? (JSON.parse(raw) as unknown) : [];
    return Array.isArray(parsed) ? parsed.filter((u): u is string => typeof u === "string") : [];
  } catch {
    return [];
  }
}

function saveRecent(key: string, values: string[]): void {
  if (typeof localStorage === "undefined") return;
  try {
    localStorage.setItem(key, JSON.stringify(values.slice(0, MAX_RECENT)));
  } catch {
    /* quota */
  }
}

function pushRecentOne(key: string, current: string[], value: string): string[] {
  const next = [value, ...current.filter((u) => u !== value)].slice(0, MAX_RECENT);
  saveRecent(key, next);
  return next;
}

function refreshRecents(): void {
  recentStickerIds.value = loadRecent(RECENT_STICKER_KEY);
}

refreshRecents();

watch(() => props.activeTab, refreshRecents);

const emojiByKey = computed(() => {
  const map = new Map<string, ComposerEmojiAssetItem>();
  for (const item of COMPOSER_EMOJI_ITEMS) map.set(item.key, item);
  return map;
});

function stickerRecentId(item: ComposerStickerItem): string {
  return `${item.packageId}/${item.stickerId}`;
}

const stickerById = computed(() => {
  const map = new Map<string, ComposerStickerItem>();
  for (const item of COMPOSER_STICKER_PACKS.flatMap((pack) => pack.items)) {
    map.set(stickerRecentId(item), item);
  }
  return map;
});

const recentEmojiItems = computed(() => {
  const map = emojiByKey.value;
  return flareVisibleRecentEmoji(recentEmojiAtOpen, map.keys()).map((key) => map.get(key)!);
});

/** The emoji a search shows: the Chinese name, the name in the current language or the English key holds the words. */
const searchedEmojiItems = computed(() => {
  const words = emojiQuery.value.trim().toLocaleLowerCase();
  if (!words) return null;
  const locale = currentFlareRuntimeLocale();
  return COMPOSER_EMOJI_ITEMS.filter((item) =>
    [item.key, emojiPackLabel(item.key, "zh-CN"), emojiLabel(item.key), emojiAssetRuntimeLabel(item.key, locale) ?? ""]
      .some((name) => name.toLocaleLowerCase().includes(words)));
});

const recentStickerItems = computed(() => {
  const map = stickerById.value;
  return recentStickerIds.value.map((id) => map.get(id)).filter((x): x is ComposerStickerItem => Boolean(x));
});

const currentStickerPackItems = computed((): ComposerStickerItem[] =>
  currentStickerPack.value?.items ?? [],
);

const currentStickerPack = computed((): ComposerStickerPack | undefined =>
  COMPOSER_STICKER_PACKS.find((pack) => pack.packageId === stickerPackTab.value) ?? COMPOSER_STICKER_PACKS[0],
);

const recentStickerItemsInPack = computed(() => {
  const allowed = new Set(currentStickerPackItems.value.map((item) => stickerRecentId(item)));
  return recentStickerItems.value.filter((item) => allowed.has(stickerRecentId(item)));
});

const stickerPackSectionTitle = computed(() =>
  currentStickerPack.value?.packageId === "classic"
    ? t("sticker.classicPack")
    : currentStickerPack.value?.packageId === "gifs"
      ? t("sticker.defaultPack")
      : currentStickerPack.value?.title ?? t("sticker.packs"),
);

function emojiLabel(key: string): string {
  return emojiAssetRuntimeLabel(key, currentFlareRuntimeLocale()) ?? emojiPackLabel(key, currentFlareRuntimeLocale());
}

function stickerLabel(item: ComposerStickerItem): string {
  return t("sticker.item", { id: item.stickerId });
}

function onPickEmoji(item: ComposerEmojiAssetItem): void {
  emit("insertEmoji", item.key);
}

async function onPickSticker(item: ComposerStickerItem): Promise<void> {
  if (props.disabled || props.sending) return;
  const url = await resolveStickerUrlByPackageAndId(item.packageId, item.stickerId);
  recentStickerIds.value = pushRecentOne(RECENT_STICKER_KEY, recentStickerIds.value, stickerRecentId(item));
  emit("sendSticker", {
    picks: [{ stickerId: item.stickerId, packageId: item.packageId, url: url ?? "" }],
  });
}

function setTab(tab: "emoji" | "sticker"): void {
  emit("update:activeTab", tab);
}

function setStickerPack(packageId: string): void {
  stickerPackTab.value = packageId;
  emit("update:activeTab", "sticker");
}

function onPanelSendClick(): void {
  if (!props.canSend || props.sending) return;
  emit("sendText");
}
</script>

<template>
  <section
    class="composer-emoji-sticker-panel"
    :class="{
      'composer-emoji-sticker-panel--emoji-only': emojiOnly,
      'composer-emoji-sticker-panel--sticker-only': stickerOnly,
    }"
    :aria-label="t('emoji.panel')"
  >
    <div v-if="!stickerOnly && activeTab === 'emoji'" class="panel-search">
      <FlareSearchBar v-model="emojiQuery" :placeholder="t('emoji.search')" :debounce="0" appearance="quiet" density="compact" />
    </div>
    <p v-else class="panel-hint">{{ t("sticker.tapToSend") }}</p>
    <div class="panel-scroll">
      <template v-if="!stickerOnly && activeTab === 'emoji' && searchedEmojiItems">
        <section class="panel-section">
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
      </template>
      <template v-else-if="!stickerOnly && activeTab === 'emoji'">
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
      <template v-else>
        <section v-if="recentStickerItemsInPack.length > 0" class="panel-section">
          <h3 class="section-heading">{{ t("sticker.recent") }}</h3>
          <div class="asset-grid asset-grid--sticker">
            <button
              v-for="item in recentStickerItemsInPack"
              :key="'rs-' + item.id"
              type="button"
              class="asset-cell asset-cell--sticker"
              :disabled="disabled || sending"
              :title="stickerLabel(item)"
              :aria-label="stickerLabel(item)"
              @click="onPickSticker(item)"
            >
              <FrozenStickerThumb
                :load-src="item.loadPreviewUrl"
                alt=""
                object-fit="cover"
              />
            </button>
          </div>
        </section>
        <section v-if="currentStickerPackItems.length > 0" class="panel-section">
          <h3 class="section-heading">{{ stickerPackSectionTitle }}</h3>
          <div class="asset-grid asset-grid--sticker">
            <button
              v-for="item in currentStickerPackItems"
              :key="'p-' + item.id"
              type="button"
              class="asset-cell asset-cell--sticker"
              :disabled="disabled || sending"
              :title="stickerLabel(item)"
              :aria-label="stickerLabel(item)"
              @click="onPickSticker(item)"
            >
              <FrozenStickerThumb
                :load-src="item.loadPreviewUrl"
                alt=""
                object-fit="cover"
              />
            </button>
          </div>
        </section>
        <section v-else class="panel-section">
          <p class="section-empty">{{ t("sticker.empty") }}</p>
        </section>
      </template>
    </div>

    <div v-if="!emojiOnly" class="panel-tabbar">
      <div class="tabbar-row tabbar-row--main" role="group" :aria-label="t('emoji.panel')">
        <button
          v-if="!stickerOnly"
          type="button"
          class="tab-btn"
          :class="{ 'tab-btn--active': activeTab === 'emoji' }"
          :title="t('composer.emoji')"
          :aria-label="t('composer.emoji')"
          :aria-pressed="activeTab === 'emoji'"
          @click="setTab('emoji')"
        >
          <n-icon aria-hidden="true" size="var(--flare-size-icon-size-lg)">
            <HappyOutline />
          </n-icon>
        </button>
        <div
          v-if="COMPOSER_STICKER_PACKS.length"
          class="sticker-pack-tabs"
          role="group"
          :aria-label="t('sticker.packs')"
        >
          <button
            v-for="pack in COMPOSER_STICKER_PACKS"
            :key="pack.packageId"
            type="button"
            class="pack-tab pack-tab--thumb"
            :class="{ 'pack-tab--active': activeTab === 'sticker' && stickerPackTab === pack.packageId }"
            :aria-label="pack.packageId === 'classic' ? t('sticker.classicPack') : pack.packageId === 'gifs' ? t('sticker.defaultPack') : pack.title"
            :title="pack.packageId === 'classic' ? t('sticker.classicPack') : pack.packageId === 'gifs' ? t('sticker.defaultPack') : pack.title"
            :aria-pressed="activeTab === 'sticker' && stickerPackTab === pack.packageId"
            @click="setStickerPack(pack.packageId)"
          >
            <span class="pack-tab-thumb-shell">
              <FrozenStickerThumb
                class="pack-tab-frozen-thumb"
                :load-src="pack.loadIconUrl"
                alt=""
              />
            </span>
          </button>
        </div>
        <div class="tabbar-spacer" />
        <button
          type="button"
          v-if="showSendButton"
          class="panel-send-btn"
          :disabled="!canSend || sending"
          @click.stop="onPanelSendClick"
        >
          {{ sending ? t("composer.sending") : t("common.send") }}
        </button>
      </div>
    </div>
  </section>
</template>

<style scoped>
.composer-emoji-sticker-panel {
  display: flex;
  flex-direction: column;
  background: var(--composer-emoji-panel-bg, var(--flare-color-bg-tertiary));
  border-top: 1px solid var(--flare-color-border-primary);
}

/* The search stays above the scrolling grid, and the sticker page always says what a tap does (P6-3). */
.panel-search {
  flex: 0 0 auto;
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-2sm) 0;
}

.panel-hint {
  flex: 0 0 auto;
  margin: 0;
  padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-md) 0;
  color: var(--composer-emoji-section-muted, var(--flare-color-text-tertiary));
  font-size: var(--flare-size-font-size-xs);
}

.panel-scroll {
  max-height: min(36dvh, 320px);
  overflow-y: auto;
  overflow-x: hidden;
  padding: var(--flare-size-spacing-2sm) 12px 6px;
}

.composer-emoji-sticker-panel--emoji-only .panel-scroll {
  max-height: min(32dvh, 280px);
  padding-bottom: var(--flare-size-spacing-2sm);
}

.panel-section + .panel-section {
  margin-top: 4px;
}

.section-heading {
  margin: 0 0 8px;
  padding: 0 2px;
  font-size: 12px;
  font-weight: 600;
  color: var(--composer-emoji-section-muted, var(--flare-color-text-tertiary));
  line-height: 1.3;
}

.section-empty {
  margin: 0;
  padding: 8px 2px;
  font-size: 12px;
  color: var(--composer-emoji-section-muted, var(--flare-color-text-tertiary));
}

.asset-grid {
  display: grid;
  align-items: start;
  justify-content: start;
  gap: 8px var(--flare-size-spacing-2sm);
}

.asset-grid--emoji {
  grid-template-columns: repeat(auto-fill, minmax(52px, 52px));
}

.asset-grid--sticker {
  grid-template-columns: repeat(auto-fill, minmax(72px, 72px));
}

.asset-cell {
  width: 52px;
  height: 52px;
  min-width: 0;
  min-height: 0;
  padding: 4px;
  border: none;
  border-radius: 10px;
  background: transparent;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: background 0.12s ease;
}

.asset-cell :deep(.frozen-sticker-thumb-root--fill) {
  width: 36px;
  height: 36px;
}

.asset-cell:hover {
  background: var(--flare-color-bg-hover);
}

.asset-cell--sticker {
  width: 72px;
  height: 72px;
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
  padding: 6px;
}

.asset-cell--sticker :deep(.frozen-sticker-thumb-root--fill) {
  width: 60px;
  height: 60px;
  border-radius: 8px;
  overflow: hidden;
}

/* 标签栏原来 6/8 的上下内距把这一条撑到 59px —— 面板本来就嫌高,这一条又几乎等于一排表情。
   缩到 4/6 后是 51px,仍然是 40px 的触达区加一圈呼吸。 */
.panel-tabbar {
  padding: 4px var(--flare-size-spacing-2sm) calc(6px + env(safe-area-inset-bottom, 0px));
  background: var(--composer-emoji-tabbar-bg, var(--flare-color-bg-primary));
  border-top: 1px solid var(--composer-emoji-tabbar-border, var(--flare-color-border-primary));
}

.tabbar-row--main {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 6px;
}

.tabbar-spacer {
  flex: 1 1 auto;
  min-width: 8px;
}

.sticker-pack-tabs {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 6px;
}

.pack-tab {
  flex: 0 0 auto;
  border: none;
  border-radius: 50%;
  padding: 0;
  background: transparent;
  cursor: pointer;
}

.pack-tab--thumb {
  width: 40px;
  height: 40px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
}

.pack-tab-thumb-shell {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--flare-color-bg-secondary);
  border: 2px solid transparent;
  transition: border-color 0.15s ease, background 0.15s ease;
}

.pack-tab--thumb.pack-tab--active .pack-tab-thumb-shell {
  background: var(--flare-color-bg-selected);
  border-color: var(--flare-color-border-selected);
}

.pack-tab-frozen-thumb :deep(.frozen-sticker-thumb-root--fill) {
  width: 30px;
  height: 30px;
  border-radius: 50%;
  overflow: hidden;
}

.tab-btn {
  flex: 0 0 auto;
  width: 40px;
  height: 40px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border: none;
  border-radius: 50%;
  background: transparent;
  color: var(--composer-icon-default, var(--flare-color-text-secondary));
  cursor: pointer;
  transition: background 0.12s ease, color 0.12s ease;
}

.tab-btn:hover {
  background: var(--flare-color-bg-hover);
}

.tab-btn--active {
  background: var(--flare-color-bg-selected);
  color: var(--flare-color-primary-text);
}

.asset-cell:focus-visible,
.tab-btn:focus-visible,
.pack-tab:focus-visible,
.panel-send-btn:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: 2px;
}

.panel-send-btn {
  flex: 0 0 auto;
  min-width: 64px;
  height: 36px;
  padding: 0 16px;
  border: none;
  border-radius: 18px;
  background: var(--flare-color-primary);
  color: #ffffff;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: opacity 0.12s ease, background 0.12s ease;
}

.panel-send-btn:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.panel-send-btn:not(:disabled):hover {
  background: var(--flare-color-primary-hover);
}
</style>
