/**
 * The 我 page below the identity row (spec/me-page-vectors.json): the IM SDK's menu goes in as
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

export type FlareServiceGroup = "assets" | "collaboration" | "activity" | "identity" | "other";
export type FlareServiceAction = "pin" | "unpin" | "movePinUp" | "movePinDown" | "hide" | "restore";

/** The SDK supplies this projection. An empty pin list is intentional. */
export interface FlareServiceLayout {
  visible: readonly { id: string; category: FlareServiceGroup }[];
  hidden: readonly { id: string; category: FlareServiceGroup }[];
  pinnedIds: readonly string[];
}

/** One projection shared by the profile, service center and management list. */
export interface FlareMeServices {
  /** Pinned services in display order. */
  items: FlareSettingsItem[];
  /** Every visible service in the SDK's directory order. */
  catalog: FlareSettingsItem[];
  /** Loaded only when the row enters a displayed directory batch, never on quick tiles. */
  summaries?: ReadonlyMap<string, () => Promise<string | undefined>>;
  hidden: FlareSettingsItem[];
  groups: ReadonlyMap<string, FlareServiceGroup>;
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

export const FLARE_SERVICE_PIN_LIMIT = 4;
const GROUP_COPY: Record<FlareServiceGroup, string> = {
  assets: "me.serviceAssets", collaboration: "me.serviceCollaboration", activity: "me.serviceActivity",
  identity: "me.serviceIdentity", other: "me.serviceOther",
};

export function flareServiceGroupLabel(locale: FlareLocale, group: FlareServiceGroup): string {
  return flareMeAppCopy(locale, GROUP_COPY[group]);
}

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
 * upgrade tag when the SDK says it needs one. Only records read `summaries[id]`: service summaries belong only to FlareServiceCenter.
 * Icons go through {@link flareIconNameOrFallback} (no name draws the fallback too). Unknown kinds and built-in ids
 * are dropped, and of two items with one id the first is kept. Every row is keyed by the item id.
 */
export function flareMePage(
  menu: FlareMeMenu | null | undefined,
  labels?: Partial<Record<FlareMeMenuBuiltinId, string>>,
  summaries?: FlareMeMenuSummaries,
  locale: FlareLocale = currentFlareRuntimeLocale(),
  layout?: FlareServiceLayout,
): FlareMePage {
  const groups = new Map<string, FlareServiceGroup>();
  for (const entry of layout?.visible ?? []) groups.set(entry.id, entry.category);
  for (const entry of layout?.hidden ?? []) groups.set(entry.id, entry.category);
  const hiddenIds = new Set(layout?.hidden.map(entry => entry.id));
  const hidden: FlareSettingsItem[] = [];
  const catalog: FlareSettingsItem[] = [];
  const records: FlareSettingsItem[] = [];
  let settings: FlareSettingsItem | null = null;
  const seen = new Set<string>();
  for (const item of menu?.items ?? []) {
    if (!item || typeof item.id !== "string" || seen.has(item.id)) continue;
    const icon = flareIconNameOrFallback(item.icon) ?? FLARE_ICON_FALLBACK;
    if (item.kind === "plugin") {
      if (layout && !groups.has(item.id)) continue;
      const row: FlareSettingsItem = { key: item.id, label: item.title?.trim() || resolveFlareMessage(locale, "meMenu.pluginFallback"), icon };
      if (item.upgrade) row.tag = resolveFlareMessage(locale, "pluginUpgrade.badge");
      if (hiddenIds.has(item.id)) hidden.push(row);
      else catalog.push(row);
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
  const visible = new Map(catalog.map(item => [item.key, item]));
  const items: FlareSettingsItem[] = [];
  for (const id of layout ? new Set(layout.pinnedIds) : visible.keys()) {
    const item = visible.get(id);
    if (item) items.push(item);
    if (items.length === FLARE_SERVICE_PIN_LIMIT) break;
  }
  const count = catalog.length + hidden.length;
  return {
    services: count
      ? { items, catalog, hidden, groups, heading: count > 1 && items.length > 0, all: count > 1 && catalog.length > 0 }
      : null,
    records,
    settings,
  };
}
