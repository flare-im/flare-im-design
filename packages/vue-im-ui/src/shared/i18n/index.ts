export {
  FLARE_DEFAULT_LOCALE,
  flareMessages,
  registerFlareMessages,
  listFlareLocales,
  resolveFlareLocale,
  resolveFlareMessage,
  translateFlare,
  setFlareRuntimeLocale,
  currentFlareRuntimeLocale,
  flarePluralCategory,
  flarePluralForm,
  isFlarePluralMessage,
  type FlareBuiltinLocale,
  type FlarePluralCategory,
  type FlarePluralMessage,
  type FlareLocale,
  type FlareMessageTree,
} from "./messages";
export { flareAppMessagesZhCN, flareAppMessagesEnUS } from "./app-messages.generated";
export { flareAppNativeMessagesZhCN, flareAppNativeMessagesEnUS } from "./app-native-messages.generated";
export { useFlareI18n, useFlareI18nProvider, listI18nKeys, flareTextDirection, readStoredLocale, type FlareI18nContext } from "./useFlareI18n";
export { applyFlareResourceOverlay, type FlareResourceOverlayResult } from "./applyFlareResourceOverlay";
export type { FlareResourcePack } from "../../utils/resourceOverlay";
export { registerFlarePluginJapanese } from "./plugin-ja-JP";
