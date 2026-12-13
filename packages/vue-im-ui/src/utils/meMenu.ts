/**
 * The 我 page below the identity row (spec/me-page-vectors.json): the IM SDK's `features.meMenu` result goes in as
 * given, with the host's labels for built-in items and its own line for built-in records; the kit owns the copy, the
 * icon fallback, the split into services, records and settings, and what to drop. Order is the SDK's.
 */
import type { FlareSettingsItem } from "../shared/contracts";
import { FLARE_ICON_FALLBACK, flareIconNameOrFallback } from "../shared/icons";
import { flareAppMessagesEnUS, flareAppMessagesZhCN } from "../shared/i18n/app-messages.generated";
import { currentFlareRuntimeLocale, resolveFlareLocale, resolveFlareMessage, type FlareLocale } from "../shared/i18n/messages";

/** A built-in 我 page destination; its id is also the host's route name. */
export type FlareMeMenuBuiltinId = "moments" | "reports" | "invite" | "settings";

/** One item of `features.meMenu` as the kit reads it (the SDK's MeMenuItem fits it). */
export interface FlareMeMenuItem {
  kind: "builtin" | "plugin" | (string & {});
  id: string;
  icon?: string | null;
  /** A plugin item's title. */
  title?: string | null;
  order?: number;
  /**
   * The SDK's upgrade placeholder: this build cannot open the plugin's page yet (`minBuild` is the first build that
   * can). The row keeps its place and label and carries the 「需更新」 tag; the host opens its upgrade notice.
   */
  upgrade?: { minBuild?: number | null } | null;
}

/** The `features.meMenu` result. */
export interface FlareMeMenu {
  items: ReadonlyArray<FlareMeMenuItem>;
  complete?: boolean;
}

/** Built-in record details by item id (the host's line, such as 处理进度): a record or a Map. */
export type FlareMeMenuSummaries = Readonly<Record<string, string>> | ReadonlyMap<string, string>;

/** The 我 page's services: one is a single row with its own name; two or more get the heading and the link. */
export interface FlareMeServices {
  /** What the 我 page shows: the one service, or the first three in the SDK's order. */
  items: FlareSettingsItem[];
  /** Every service in the SDK's order, for the 全部服务 page. */
  catalog: FlareSettingsItem[];
  /** Draw the 常用服务 heading. */
  heading: boolean;
  /** Draw the 全部服务 › link. */
  all: boolean;
}

/** The 我 page below the identity row. */
export interface FlareMePage {
  /** The plugin items, or null when there are none (the section is left out). */
  services: FlareMeServices | null;
  /** The built-in items other than settings, in the SDK's order. */
  records: FlareSettingsItem[];
  /** The settings item, drawn last as the plain 设置 row, or null. */
  settings: FlareSettingsItem | null;
}

const SHORTCUT_LIMIT = 3;
const BUILTIN_COPY: Readonly<Record<FlareMeMenuBuiltinId, (locale: FlareLocale) => string>> = {
  moments: (locale) => flareMeAppCopy(locale, "me.myMoments"),
  reports: (locale) => resolveFlareMessage(locale, "meMenu.reports"),
  invite: (locale) => resolveFlareMessage(locale, "meMenu.invite"),
  settings: (locale) => resolveFlareMessage(locale, "common.settings"),
};

const isBuiltin = (id: string): id is FlareMeMenuBuiltinId => Object.prototype.hasOwnProperty.call(BUILTIN_COPY, id);

/**
 * App copy (strings/app/common.json) the kit draws on the 我 page: the host's registered `app.*` tree first, so a
 * resource pack can change it, else the copy generated into the kit.
 */
export function flareMeAppCopy(locale: FlareLocale, key: string): string {
  const full = `app.${key}`;
  const registered = resolveFlareMessage(locale, full);
  if (registered !== full) return registered;
  let cursor: unknown = resolveFlareLocale(locale).startsWith("en") ? flareAppMessagesEnUS : flareAppMessagesZhCN;
  for (const part of full.split(".")) cursor = (cursor as Record<string, unknown> | undefined)?.[part];
  return typeof cursor === "string" ? cursor : full;
}

function summaryOf(summaries: FlareMeMenuSummaries | undefined, id: string): string | undefined {
  const raw = summaries instanceof Map
    ? summaries.get(id)
    : (summaries as Readonly<Record<string, string>> | undefined)?.[id];
  const text = typeof raw === "string" ? raw.trim() : "";
  return text || undefined;
}

/**
 * The page from the SDK's menu. A built-in item reads `labels[id]`, else the kit copy in `locale` (the runtime locale
 * by default; moments reads 我的动态); a plugin item reads its title, else `meMenu.pluginFallback`, and carries the
 * upgrade tag when the SDK says it needs one. Only records read `summaries[id]`: a service never shows a summary.
 * Icons go through {@link flareIconNameOrFallback} (no name draws the fallback too). Unknown kinds and built-in ids
 * are dropped, and of two items with one id the first is kept. Every row is keyed by the item id.
 */
export function flareMePage(
  menu: FlareMeMenu | null | undefined,
  labels?: Partial<Record<FlareMeMenuBuiltinId, string>>,
  summaries?: FlareMeMenuSummaries,
  locale: FlareLocale = currentFlareRuntimeLocale(),
): FlareMePage {
  const catalog: FlareSettingsItem[] = [];
  const records: FlareSettingsItem[] = [];
  let settings: FlareSettingsItem | null = null;
  const seen = new Set<string>();
  for (const item of menu?.items ?? []) {
    if (!item || typeof item.id !== "string" || seen.has(item.id)) continue;
    const icon = flareIconNameOrFallback(item.icon) ?? FLARE_ICON_FALLBACK;
    if (item.kind === "plugin") {
      const row: FlareSettingsItem = { key: item.id, label: item.title?.trim() || resolveFlareMessage(locale, "meMenu.pluginFallback"), icon };
      if (item.upgrade) row.tag = resolveFlareMessage(locale, "pluginUpgrade.badge");
      catalog.push(row);
    } else if (item.kind === "builtin" && isBuiltin(item.id)) {
      const row: FlareSettingsItem = { key: item.id, label: labels?.[item.id]?.trim() || BUILTIN_COPY[item.id](locale), icon };
      if (item.id === "settings") settings = row;
      else {
        const detail = summaryOf(summaries, item.id);
        if (detail) row.detail = detail;
        records.push(row);
      }
    } else continue;
    seen.add(item.id);
  }
  const several = catalog.length > 1;
  return {
    services: catalog.length
      ? { items: catalog.slice(0, SHORTCUT_LIMIT), catalog, heading: several, all: several }
      : null,
    records,
    settings,
  };
}
