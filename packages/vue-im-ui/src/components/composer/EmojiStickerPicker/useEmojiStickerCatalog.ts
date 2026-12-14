/**
 * What the emoji / sticker picker lists: the emoji catalog with its search and the recent row frozen at opening
 * (P6-3), and the sticker packs with the recently sent stickers kept in localStorage.
 */
import { computed, ref, watch, type Ref } from "vue";
import { COMPOSER_EMOJI_ITEMS, emojiAssetRuntimeLabel, type ComposerEmojiAssetItem } from "../ComposerEmojiStickerPopover/composerEmojiAssets";
import {
  COMPOSER_STICKER_PACKS,
  resolveStickerUrlByPackageAndId,
  type ComposerStickerItem,
  type ComposerStickerPack,
} from "../ComposerEmojiStickerPopover/composerStickers";
import { emojiPackLabel } from "../../../utils/emojiPackI18n";
import { currentFlareRuntimeLocale } from "../../../shared/i18n/messages";
import { flareVisibleRecentEmoji } from "../../../shared/contracts/emoji-recent";

export type ComposerStickerPick = {
  stickerId: string;
  packageId: string;
  url: string;
};

const RECENT_STICKER_KEY = "flare-im-ui-composer-recent-sticker-ids";
const MAX_RECENT = 20;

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

function stickerRecentId(item: ComposerStickerItem): string {
  return `${item.packageId}/${item.stickerId}`;
}

export function emojiLabel(key: string): string {
  return emojiAssetRuntimeLabel(key, currentFlareRuntimeLocale()) ?? emojiPackLabel(key, currentFlareRuntimeLocale());
}

export function useEmojiStickerCatalog(recentEmojiAtOpen: readonly string[], activeTab: Ref<"emoji" | "sticker">) {
  const emojiQuery = ref("");
  const stickerPackTab = ref("classic");
  const recentStickerIds = ref<string[]>(loadRecent(RECENT_STICKER_KEY));
  watch(activeTab, () => { recentStickerIds.value = loadRecent(RECENT_STICKER_KEY); });

  const emojiByKey = computed(() => new Map(COMPOSER_EMOJI_ITEMS.map((item) => [item.key, item] as const)));
  const stickerById = computed(() =>
    new Map(COMPOSER_STICKER_PACKS.flatMap((pack) => pack.items).map((item) => [stickerRecentId(item), item] as const)));

  const recentEmojiItems = computed<ComposerEmojiAssetItem[]>(() => {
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

  const currentStickerPack = computed((): ComposerStickerPack | undefined =>
    COMPOSER_STICKER_PACKS.find((pack) => pack.packageId === stickerPackTab.value) ?? COMPOSER_STICKER_PACKS[0]);
  const currentStickerPackItems = computed((): ComposerStickerItem[] => currentStickerPack.value?.items ?? []);
  const recentStickerItemsInPack = computed(() => {
    const allowed = new Set(currentStickerPackItems.value.map(stickerRecentId));
    return recentStickerIds.value
      .map((id) => stickerById.value.get(id))
      .filter((item): item is ComposerStickerItem => Boolean(item) && allowed.has(stickerRecentId(item!)));
  });

  /** Records the sticker as recently sent and resolves the pick the host sends. */
  async function pickSticker(item: ComposerStickerItem): Promise<ComposerStickerPick> {
    const url = await resolveStickerUrlByPackageAndId(item.packageId, item.stickerId);
    const id = stickerRecentId(item);
    recentStickerIds.value = [id, ...recentStickerIds.value.filter((value) => value !== id)].slice(0, MAX_RECENT);
    saveRecent(RECENT_STICKER_KEY, recentStickerIds.value);
    return { stickerId: item.stickerId, packageId: item.packageId, url: url ?? "" };
  }

  return {
    emojiQuery,
    stickerPackTab,
    recentEmojiItems,
    searchedEmojiItems,

    currentStickerPackItems,
    recentStickerItemsInPack,
    pickSticker,
  };
}
