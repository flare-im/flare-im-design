/** Plugin view text rules: time, countdown, money, format and vocabulary-2 block rules (see plugin-ui.ts). */

import { flareIdTail } from "./display-name";
import type { FlarePluginBannerTone, FlarePluginBlock, FlarePluginChartBlock, FlarePluginChartPoint, FlarePluginEntryGroup, FlarePluginFormIssue, FlarePluginFormat, FlarePluginHeroTone, FlarePluginInput, FlarePluginQrBlock, FlarePluginReference, FlarePluginRowsBlock, FlarePluginStepState, FlarePluginStrings, FlarePluginTrendDirection, FlarePluginUnavailableReason, FlarePluginViewModel } from "./plugin-ui-model";

const CURRENCY_PREFIX: Readonly<Record<string, string>> = {
  CNY: "¥",
  USD: "$",
  EUR: "€",
  GBP: "£",
  JPY: "JP¥",
  HKD: "HK$",
};
const PLAIN_DECIMAL = /^(\d+)(?:\.(\d{1,18}))?$/;

/**
 * Formats a decimal amount: the currency's symbol (or the code after the number), the integer part
 * grouped by three, the fraction exactly as written. Never a float. null: not a plain non-negative decimal.
 */
export function flareCurrencyAmountText(amount: string, currency: string): string | null {
  const match = PLAIN_DECIMAL.exec(amount);
  if (!match) return null;
  const whole = match[1].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  const number = match[2] === undefined ? whole : `${whole}.${match[2]}`;
  const code = currency.trim().toUpperCase();
  const prefix = CURRENCY_PREFIX[code];
  if (prefix) return `${prefix}${number}`;
  return code ? `${number} ${code}` : number;
}

/**
 * R11: an amount as a screen reader should say it — the number, then the currency's name from the platform
 * (`Intl.DisplayNames`, no string table), falling back to the code; a symbol is never left to the reader to guess.
 * `text` is the drawn amount ("¥1,000.00", "−¥5.00", "100.00 XYZ"); `currency` the code when the caller knows it,
 * else it is read from the kit's symbol or a trailing code. With no currency found the text is returned as it is.
 */
export function flareSpokenAmount(text: string, locale: string, currency?: string): string {
  const trimmed = text.trim();
  const sign = /^[+\-\u2212]/.exec(trimmed)?.[0] ?? "";
  let body = trimmed.slice(sign.length).trim();
  let code = currency?.trim().toUpperCase() || undefined;
  const symbol = Object.entries(CURRENCY_PREFIX).sort(([, a], [, b]) => b.length - a.length)
    .find(([key, prefix]) => body.startsWith(prefix) && (!code || key === code));
  const trailing = /^(.+?)\s+([A-Za-z]{3})$/.exec(body);
  if (symbol) { code ??= symbol[0]; body = body.slice(symbol[1].length).trim(); }
  else if (trailing && (!code || trailing[2].toUpperCase() === code)) { code ??= trailing[2].toUpperCase(); body = trailing[1]; }
  if (!code) return text;
  let name = code;
  try {
    name = new Intl.DisplayNames([locale], { type: "currency" }).of(code) ?? code;
  } catch {
    name = code;
  }
  return `${sign}${body} ${name}`;
}

const MONTHS = [
  "Jan",
  "Feb",
  "Mar",
  "Apr",
  "May",
  "Jun",
  "Jul",
  "Aug",
  "Sep",
  "Oct",
  "Nov",
  "Dec",
];
const pad2 = (n: number) => String(n).padStart(2, "0");

/** The widest instant a kit draws, in ms either side of the epoch: the `Date` range (spec blocks2.instants). */
export const FLARE_PLUGIN_MAX_INSTANT_MS = 8_640_000_000_000_000;

/** `ms` when it is a finite instant within the `Date` range, else undefined: plugin data never throws in a view. */
export function flarePluginInstant(ms: unknown): number | undefined {
  return typeof ms === "number" && Number.isFinite(ms) && Math.abs(ms) <= FLARE_PLUGIN_MAX_INSTANT_MS ? ms : undefined;
}

/** The `datetime` attribute of an instant, or undefined outside the `Date` range. */
export function flarePluginIsoTime(ms: unknown): string | undefined {
  const at = flarePluginInstant(ms);
  return at === undefined ? undefined : new Date(at).toISOString();
}

interface WallClock {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
}

/** Local wall clock of an instant: the device zone, or a fixed offset (tests). */
function wallClock(ms: number, utcOffsetMinutes?: number): WallClock {
  if (utcOffsetMinutes === undefined) {
    const d = new Date(ms);
    return {
      year: d.getFullYear(),
      month: d.getMonth() + 1,
      day: d.getDate(),
      hour: d.getHours(),
      minute: d.getMinutes(),
    };
  }
  const d = new Date(ms + utcOffsetMinutes * 60_000);
  return {
    year: d.getUTCFullYear(),
    month: d.getUTCMonth() + 1,
    day: d.getUTCDate(),
    hour: d.getUTCHours(),
    minute: d.getUTCMinutes(),
  };
}

/** Renders a date-time pattern: y year, M month, MMM Jan..Dec, d day, HH hour, mm minute; the rest is literal. */
export function flarePluginRenderPattern(
  pattern: string,
  at: WallClock,
): string {
  let out = "";
  for (let i = 0; i < pattern.length;) {
    const c = pattern[i];
    if ("yMdHm".includes(c)) {
      let j = i;
      while (j < pattern.length && pattern[j] === c) j += 1;
      const run = pattern.slice(i, j);
      out +=
        run === "y"
          ? String(at.year)
          : run === "M"
            ? String(at.month)
            : run === "MMM"
              ? MONTHS[at.month - 1]
              : run === "d"
                ? String(at.day)
                : run === "HH"
                  ? pad2(at.hour)
                  : run === "mm"
                    ? pad2(at.minute)
                    : run;
      i = j;
    } else {
      out += c;
      i += 1;
    }
  }
  return out;
}

/** One instant as the plugin time blocks write it (the year only outside the current one). */
export function flarePluginDateTime(
  ms: number,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  utcOffsetMinutes?: number,
): string {
  const at = wallClock(ms, utcOffsetMinutes);
  const now = wallClock(nowMs, utcOffsetMinutes);
  return flarePluginRenderPattern(
    at.year === now.year ? strings.dateTime : strings.dateTimeYear,
    at,
  );
}

/** What a hidden value reads as (a maskable hero). */
export const FLARE_PLUGIN_MASKED_VALUE = "••••";

/** The date part of a date-time pattern ("M月d日 HH:mm" → "M月d日"). */
function datePattern(pattern: string): string {
  return pattern.replace(/[\s,]*HH:mm[\s,]*/, " ").replace(/[\s,]+$/, "").trim();
}

/**
 * The day headings of a page list grouped by day (spec rules.rowsGroupByDay): one per row, present on the first row
 * of each day — "today", "yesterday", else the date (the year only outside the current one) — by the row's first
 * time column; a row without a time starts no group.
 */
export function flarePluginRowDayHeadings(
  block: Pick<FlarePluginRowsBlock, "columns" | "rows" | "groupByDay">,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  labels: { today: string; yesterday: string },
  utcOffsetMinutes?: number,
): ReadonlyArray<string | undefined> {
  const column = block.columns.findIndex((c) => c.format === "time");
  if (!block.groupByDay || column < 0) return block.rows.map(() => undefined);
  const key = (c: WallClock) => `${c.year}-${c.month}-${c.day}`;
  const now = wallClock(nowMs, utcOffsetMinutes);
  const today = key(now);
  const yesterday = key(wallClock(nowMs - 86_400_000, utcOffsetMinutes));
  let previous: string | undefined;
  return block.rows.map((row) => {
    const ms = row.cells[column]?.timeMs;
    if (typeof ms !== "number") return undefined;
    const at = wallClock(ms, utcOffsetMinutes);
    const day = key(at);
    if (day === previous) return undefined;
    previous = day;
    if (day === today) return labels.today;
    if (day === yesterday) return labels.yesterday;
    return flarePluginRenderPattern(
      datePattern(at.year === now.year ? strings.dateTime : strings.dateTimeYear),
      at,
    );
  });
}

/** A time block's text: an instant, a range on one day ("…14:00–15:00") or across days ("… – …"). */
export function flarePluginTimeText(
  atMs: number,
  endMs: number | undefined | null,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  utcOffsetMinutes?: number,
): string {
  const start = flarePluginDateTime(atMs, nowMs, strings, utcOffsetMinutes);
  if (endMs === undefined || endMs === null) return start;
  const a = wallClock(atMs, utcOffsetMinutes);
  const b = wallClock(endMs, utcOffsetMinutes);
  if (a.year === b.year && a.month === b.month && a.day === b.day)
    return `${start}–${pad2(b.hour)}:${pad2(b.minute)}`;
  return `${start} – ${flarePluginDateTime(endMs, nowMs, strings, utcOffsetMinutes)}`;
}

/** The countdown to `atMs` and when to draw it again (null once it has passed). */
export function flarePluginCountdown(
  atMs: number,
  nowMs: number,
  strings: FlarePluginStrings,
): { text: string; refreshMs: number | null } {
  const r = atMs - nowMs;
  if (r <= 0) return { text: strings.deadlinePassed, refreshMs: null };
  const unit = (template: string, n: number) =>
    template.replace("{n}", String(n));
  let time: string;
  if (r < 3_600_000) {
    const s = Math.floor(r / 1000);
    return {
      text: strings.remaining.replace(
        "{time}",
        `${pad2(Math.floor(s / 60))}:${pad2(s % 60)}`,
      ),
      refreshMs: 1000,
    };
  }
  if (r < 86_400_000) {
    const h = Math.floor(r / 3_600_000);
    const m = Math.floor((r % 3_600_000) / 60_000);
    time = unit(strings.hours, h) + (m ? ` ${unit(strings.minutes, m)}` : "");
  } else {
    const d = Math.floor(r / 86_400_000);
    const h = Math.floor((r % 86_400_000) / 3_600_000);
    time = unit(strings.days, d) + (h ? ` ${unit(strings.hours, h)}` : "");
  }
  return { text: strings.remaining.replace("{time}", time), refreshMs: 60_000 };
}

/**
 * An admin page's filter inputs, in the view's input order: the ones its rows block lists in `filters`, or every
 * input when the block lists none; the other inputs belong to row action forms (spec rules.rows, filterInputs).
 */
export function flarePluginFilterInputs(
  view: FlarePluginViewModel,
): FlarePluginInput[] {
  const inputs = [...(view.inputs ?? [])];
  const rows = (view.blocks ?? []).find(
    (block): block is FlarePluginRowsBlock => block.kind === "rows",
  );
  if (!rows?.filters) return inputs;
  const listed = new Set(rows.filters);
  return inputs.filter((input) => listed.has(input.id));
}

/**
 * Whether a card draws its own view details key (spec rules.detailKey): the view has a detail, is available and is
 * not embedded, no entries block shows its see all and it has no rows block (an admin page opens the detail from its
 * rows). The component also needs a host that handles openDetail.
 */
export function flarePluginShowsDetailKey(
  view: FlarePluginViewModel,
  embedded: boolean,
): boolean {
  if (!view.detail || !view.available || embedded) return false;
  return !(view.blocks ?? []).some(
    (block) =>
      block.kind === "rows" || (block.kind === "entries" && block.more),
  );
}

/**
 * The values of a reference's parents read through `value`, or null while one is empty: the control stays disabled
 * and nothing is asked for.
 */
export function flarePluginReferenceParents(
  reference: FlarePluginReference,
  value: (id: string) => unknown,
): Record<string, unknown> | null {
  const parents: Record<string, unknown> = {};
  for (const [name, id] of Object.entries(reference.parents ?? {})) {
    const parent = value(id);
    if (parent === undefined || parent === null || parent === "") return null;
    parents[name] = parent;
  }
  return parents;
}

/**
 * A Tauri desktop host's local file address, as `convertFileSrc` writes it: `asset://localhost/<path>` (macOS, Linux)
 * or `http://asset.localhost/<path>` (Windows). The webview serves these only inside the app's asset scope, so they
 * read a file the host chose; any other host, a port or credentials is not one.
 */
export function flareIsTauriAssetAddress(url: string): boolean {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return false;
  }
  if (parsed.username || parsed.password || parsed.port) return false;
  return (parsed.protocol === "asset:" && parsed.hostname === "localhost")
    || ((parsed.protocol === "http:" || parsed.protocol === "https:") && parsed.hostname === "asset.localhost");
}

/**
 * The address of `url` the kit may draw: what the host fetched (blob:, https:, data:image) or a Tauri host's local
 * file address ({@link flareIsTauriAssetAddress}), never a page or a script.
 */
export function flarePluginProtectedMediaSource(
  url: string | undefined,
): string | undefined {
  if (!url) return undefined;
  return /^(blob:|https:|data:image\/)/.test(url) || flareIsTauriAssetAddress(url) ? url : undefined;
}

/** The address at `urlPath` (a JSON pointer) of a protected media action's result. */
export function flarePluginProtectedMediaUrl(
  result: unknown,
  urlPath: string,
): string | undefined {
  let value = result;
  for (const key of urlPath.split("/").slice(1)) {
    if (value === null || typeof value !== "object") return undefined;
    value = (value as Record<string, unknown>)[key];
  }
  return typeof value === "string" && value ? value : undefined;
}

/** A minor amount at `scale`: the text the protocol writes when the scale is in the data. */
export function flarePluginMoneyText(minor: string, scale: number): string {
  if (
    !/^[+-]?\d+$/.test(minor) ||
    !Number.isInteger(scale) ||
    scale < 0 ||
    scale > 18
  )
    return minor;
  if (scale === 0) return minor;
  // "-" money out, an explicit "+" money in (a ledger line): kept in front.
  const sign = /^[+-]/.test(minor) ? minor[0] : "";
  const digits = minor.slice(sign.length).padStart(scale + 1, "0");
  return `${sign}${digits.slice(0, -scale)}.${digits.slice(-scale)}`;
}

/**
 * A money value as drawn (spec formats2 money, R10): at its scale (the format's, else the one the host knows for its
 * asset), through the currency formatter when it names its currency ("¥1,234.56", "1,234 LABPOINT"), a leading minus
 * or a ledger line's explicit plus kept in front. While the scale is unknown, or for anything but money, the text as sent.
 */
export function flarePluginMoneyFormatted(
  text: string,
  format: FlarePluginFormat | undefined,
  assetScale?: (assetId: string) => number | undefined,
): string {
  if (format?.kind !== "money") return text;
  const scale = format.scale ?? (format.assetId ? assetScale?.(format.assetId) : undefined);
  if (scale === undefined) return text;
  const amount = format.scale === undefined ? flarePluginMoneyText(format.minor, scale) : text;
  if (!format.currency) return amount;
  const sign = /^[+-]/.test(amount) ? amount[0] : "";
  const written = flareCurrencyAmountText(amount.slice(sign.length), format.currency);
  return written === null ? amount : `${sign}${written}`;
}

/**
 * The text of a value with its format (spec of the console formats, docs/plugin-components.md): a time in the viewer's
 * zone, a money value by the scale the host knows for its asset, a reference without a label as `unavailable`
 * (a console does not show a bare id). Everything else, an unknown format included, is the plain text.
 */
export function flarePluginFormatText(
  text: string,
  format: FlarePluginFormat | undefined,
  context: {
    nowMs: number;
    strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear"> &
      Partial<Pick<FlarePluginStrings, "days" | "hours" | "minutes" | "seconds" | "countUnits">>;
    unavailable: string;
    assetScale?: (assetId: string) => number | undefined;
    utcOffsetMinutes?: number;
    formatTime?: (ms: number) => string;
  },
): string {
  switch (format?.kind) {
    case "time":
      return context.formatTime?.(format.atMs) ?? flarePluginDateTime(
        format.atMs,
        context.nowMs,
        context.strings,
        context.utcOffsetMinutes,
      );
    case "reference":
      return format.labelled ? text : context.unavailable;
    case "money":
      return flarePluginMoneyFormatted(text, format, context.assetScale);
    case "count":
      return context.strings.countUnits !== undefined && Number.isFinite(format.count)
        ? flarePluginCompactCount(format.count, context.strings.countUnits)
        : text;
    case "duration": {
      const { days, hours, minutes, seconds } = context.strings;
      return days && hours && minutes && seconds && Number.isFinite(format.ms)
        ? flarePluginDurationText(format.ms, { days, hours, minutes, seconds })
        : text;
    }
    default:
      return text;
  }
}

/**
 * A count written compact (spec formats2.count): the largest unit of `units` ("4:万|8:亿", "3:K|6:M|9:B": exponent and
 * suffix pairs) the count reaches, with one decimal cut (never rounded up) and a trailing ".0" dropped; below every
 * unit, the count itself.
 */
export function flarePluginCompactCount(count: number, units: string): string {
  const whole = Math.trunc(count);
  const sign = whole < 0 ? "-" : "";
  const n = Math.abs(whole);
  const parsed = units
    .split("|")
    .map((pair) => {
      const at = pair.indexOf(":");
      return { exponent: Number(pair.slice(0, at)), suffix: pair.slice(at + 1) };
    })
    .filter((unit) => Number.isInteger(unit.exponent) && unit.exponent > 0 && unit.suffix)
    .sort((a, b) => b.exponent - a.exponent);
  const unit = parsed.find((candidate) => n >= 10 ** candidate.exponent);
  if (!unit) return `${sign}${n}`;
  const tenths = Math.floor((n * 10) / 10 ** unit.exponent);
  const text = tenths % 10 === 0 ? String(tenths / 10) : `${Math.floor(tenths / 10)}.${tenths % 10}`;
  return `${sign}${text}${unit.suffix}`;
}

/**
 * A duration in the viewer's words (spec formats2.duration): whole seconds; under a minute the seconds alone, else
 * the largest unit that is not zero and, when it is not zero, the next one ("2 小时 5 分钟", "1 天").
 */
export function flarePluginDurationText(
  ms: number,
  units: { days: string; hours: string; minutes: string; seconds: string },
): string {
  const total = Math.floor(Math.max(0, ms) / 1000);
  const unit = (template: string, n: number) => template.replace("{n}", String(n));
  if (total < 60) return unit(units.seconds, total);
  const parts: [number, string][] = [
    [Math.floor(total / 86_400), units.days],
    [Math.floor((total % 86_400) / 3_600), units.hours],
    [Math.floor((total % 3_600) / 60), units.minutes],
    [total % 60, units.seconds],
  ];
  const first = parts.findIndex(([n]) => n > 0);
  const [n, template] = parts[first];
  const next = parts[first + 1];
  return unit(template, n) + (next && next[0] > 0 ? ` ${unit(next[1], next[0])}` : "");
}

// ── vocabulary 2 blocks ─────────────────────────────────────────────────────

const STEP_STATES: ReadonlySet<string> = new Set(["pending", "current", "done", "failed"]);
/** A step's state as drawn: one of the four, anything else pending (spec blocks2.steps). */
export function flarePluginStepState(state: unknown): FlarePluginStepState {
  return typeof state === "string" && STEP_STATES.has(state) ? (state as FlarePluginStepState) : "pending";
}

/** A trend's direction as drawn: up, down, anything else flat. */
export function flarePluginTrendDirection(direction: unknown): FlarePluginTrendDirection {
  return direction === "up" || direction === "down" ? direction : "flat";
}

/** A banner's tone as drawn: one of the four, anything else info. */
export function flarePluginBannerTone(tone: unknown): FlarePluginBannerTone {
  return tone === "success" || tone === "warning" || tone === "danger" ? tone : "info";
}

/** A hero's tone as drawn: one of the four, anything else neutral. */
export function flarePluginHeroTone(tone: unknown): FlarePluginHeroTone {
  return tone === "positive" || tone === "warning" || tone === "brand" ? tone : "neutral";
}

/** Width over height of an image block's aspect; an unknown one is square. */
export function flarePluginImageRatio(aspect: unknown): number {
  switch (aspect) {
    case "4:3":
      return 4 / 3;
    case "16:9":
      return 16 / 9;
    case "3:4":
      return 3 / 4;
    default:
      return 1;
  }
}

/** Whether a QR code has expired: it names an expiry and that instant has come (spec blocks2.qr). */
export function flarePluginQrExpired(block: Pick<FlarePluginQrBlock, "expiresAtMs">, nowMs: number): boolean {
  return typeof block.expiresAtMs === "number" && block.expiresAtMs <= nowMs;
}

/** How long until the code expires, to draw it again then; null without an expiry or once expired. */
export function flarePluginQrRefreshMs(block: Pick<FlarePluginQrBlock, "expiresAtMs">, nowMs: number): number | null {
  return typeof block.expiresAtMs === "number" && block.expiresAtMs > nowMs ? block.expiresAtMs - nowMs : null;
}

/**
 * A donut's slices (spec blocks2.donut): every point with a positive finite value, its start and sweep as fractions
 * of the sum of those values, in point order; nothing when no value is positive.
 */
export function flarePluginDonutSlices(
  points: ReadonlyArray<Pick<FlarePluginChartPoint, "value">>,
): { index: number; start: number; sweep: number }[] {
  const shown = points
    .map((point, index) => ({ index, value: point.value }))
    .filter((point) => Number.isFinite(point.value) && point.value > 0);
  const total = shown.reduce((sum, point) => sum + point.value, 0);
  if (!(total > 0)) return [];
  let start = 0;
  return shown.map((point) => {
    const sweep = point.value / total;
    const slice = { index: point.index, start, sweep };
    start += sweep;
    return slice;
  });
}

/** Whether a chart has anything to draw: some series has a point. */
export function flarePluginChartHasPoints(block: Pick<FlarePluginChartBlock, "series">): boolean {
  return block.series.some((series) => series.points.length > 0);
}

/**
 * The blocks in reading order with every section's children after it (spec blocks2.flatten): what the kit walks to
 * find users, rows and the first rows block. `section` is the index of the section a child belongs to.
 */
export function flarePluginFlatBlocks(
  blocks: ReadonlyArray<FlarePluginBlock>,
): { block: FlarePluginBlock; section?: number }[] {
  const out: { block: FlarePluginBlock; section?: number }[] = [];
  for (const block of blocks) {
    out.push({ block });
    if (block.kind === "section") {
      const at = out.length - 1;
      for (const child of block.blocks ?? []) if (child.kind !== "section") out.push({ block: child, section: at });
    }
  }
  return out;
}

// ── the upgrade notice ──────────────────────────────────────────────────────

/** What the engine's update.plugin_upgrade_status answers for a placeholder's minBuild. */
export interface FlarePluginUpgradeStatus {
  /** A build at least `minBuild` is offered to this device. */
  available: boolean;
  build?: number;
}
/** Where an upgrade notice sits: a message card's line, a "+" or "Me" entry's mark, or a whole page. */
export type FlarePluginUpgradeVariant = "card" | "entry" | "page";
/**
 * What an upgrade notice offers (spec upgradeNotice): `update` — the host has a newer build for this device and an
 * update handler, so the notice shows the update key; `notAvailable` — no build for this device yet (also while it is
 * still rolling out elsewhere), only the copy; `description` — the status is not known yet, or there is no handler.
 */
export function flarePluginUpgradeMode(
  status: FlarePluginUpgradeStatus | null | undefined,
  canUpdate: boolean,
): "update" | "notAvailable" | "description" {
  if (status?.available) return canUpdate ? "update" : "description";
  return status ? "notAvailable" : "description";
}

// ── money input ─────────────────────────────────────────────────────────────

/** Fraction digits of a money input: its scale, 2 when absent. */
export function flarePluginMoneyScale(input: Pick<FlarePluginInput, "money">): number {
  const scale = input.money?.scale;
  return typeof scale === "number" && Number.isInteger(scale) && scale >= 0 && scale <= 18 ? scale : 2;
}

/**
 * What a money field holds once typed (spec moneyInput.typed): the locale's decimal separator, when it is not ".",
 * becomes "." so a comma-decimal keypad (de-DE, fr-FR) enters fractions; the protocol only reads ".".
 */
export function flarePluginMoneyTyped(text: string, decimalSeparator: string): string {
  return !decimalSeparator || decimalSeparator === "." ? text : text.split(decimalSeparator).join(".");
}

/** The decimal separator of `locale` (the runtime's when absent; "." when it cannot be read). */
export function flarePluginDecimalSeparator(locale?: string): string {
  try {
    return new Intl.NumberFormat(locale).formatToParts(1.5).find((part) => part.type === "decimal")?.value ?? ".";
  } catch {
    return ".";
  }
}

/**
 * The amount typed, as the protocol writes decimals (spec moneyInput.normalize): spaces gone, leading zeros of the
 * whole part dropped (one kept), a leading "." gets a "0", a trailing "." goes. Anything else is left as typed for
 * the check to refuse.
 */
export function flarePluginMoneyAmount(typed: string): string {
  let text = typed.replace(/\s+/g, "");
  if (text.startsWith(".")) text = `0${text}`;
  if (text.endsWith(".")) text = text.slice(0, -1);
  const at = text.indexOf(".");
  const whole = at < 0 ? text : text.slice(0, at);
  const rest = at < 0 ? "" : text.slice(at);
  const trimmed = /^\d+$/.test(whole) ? whole.replace(/^0+(?=\d)/, "") : whole;
  return `${trimmed}${rest}`;
}

/** A decimal the protocol accepts: no sign or exponent, no leading zero, ≤30 whole and ≤`scale` fraction digits. */
export function flarePluginIsDecimal(amount: string, scale: number): boolean {
  const match = /^(\d+)(?:\.(\d+))?$/.exec(amount);
  if (!match) return false;
  const [, whole, fraction] = match;
  return whole.length <= 30 && (whole === "0" || !whole.startsWith("0")) && (fraction === undefined || fraction.length <= scale);
}

/** The order of two decimals {@link flarePluginIsDecimal} accepts: -1, 0 or 1. */
export function flarePluginCompareDecimal(a: string, b: string): number {
  const split = (s: string) => {
    const at = s.indexOf(".");
    return at < 0 ? [s, ""] : [s.slice(0, at), s.slice(at + 1).replace(/0+$/, "")];
  };
  const [aw, af] = split(a);
  const [bw, bf] = split(b);
  if (aw.length !== bw.length) return aw.length < bw.length ? -1 : 1;
  if (aw !== bw) return aw < bw ? -1 : 1;
  const width = Math.max(af.length, bf.length);
  const ap = af.padEnd(width, "0");
  const bp = bf.padEnd(width, "0");
  return ap === bp ? 0 : ap < bp ? -1 : 1;
}

/** The light check of a money draft (spec moneyInput.check): what the core SDK will say about the amount. */
export function flarePluginCheckMoney(input: FlarePluginInput, draft: unknown): FlarePluginFormIssue | null {
  const amount = flarePluginMoneyAmount(typeof draft === "string" ? draft : "");
  if (!amount) return input.required ? "required" : null;
  if (!flarePluginIsDecimal(amount, flarePluginMoneyScale(input)) || !input.money?.currency) return "invalidType";
  const { min, max } = input.money;
  if (min !== undefined && flarePluginCompareDecimal(amount, min) < 0) return "outOfRange";
  if (max !== undefined && flarePluginCompareDecimal(amount, max) > 0) return "outOfRange";
  return null;
}

/** The next page's cursor of a detail view, or undefined on the last page (absent or blank). */
export function flarePluginNextCursor(
  view: FlarePluginViewModel | undefined,
): string | undefined {
  const cursor = view?.nextCursor;
  return typeof cursor === "string" && cursor.trim() ? cursor : undefined;
}

/**
 * A grouped list's header row (spec rules.entriesGrouped, entryGroupHeaders): the label, then the votes ("{count}
 * votes", in the plural form for the count) and "{percent}%" when present, joined with " · ".
 */
export function flarePluginEntryGroupHeader(
  group: FlarePluginEntryGroup,
  votes: (count: number) => string,
): string {
  const parts = [group.label];
  if (typeof group.count === "number") parts.push(votes(group.count));
  if (typeof group.percent === "number") parts.push(`${group.percent}%`);
  return parts.join(" · ");
}

/** The kit copy key of an unavailable reason: `pluginView.unavailable.<reason in camel case>`. */
export function flarePluginUnavailableKey(
  reason: FlarePluginUnavailableReason,
): string {
  return `pluginView.unavailable.${reason.replace(/_(\w)/g, (_, c: string) => c.toUpperCase())}`;
}

/** The reason line: the reason's copy, led by the envelope's displayName when the host has one. */
export function flarePluginReasonLine(
  reasonText: string,
  displayName?: string,
): string {
  const name = displayName?.trim();
  return name ? `${name} · ${reasonText}` : reasonText;
}

/** The name drawn for a user id the host could not resolve: the id's tail, {@link flareIdTail} (its last 4 scalars). */
export function flarePluginFallbackName(userId: string): string {
  return flareIdTail(userId);
}
