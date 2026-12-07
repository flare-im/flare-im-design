/** Plugin view list, page and form rules: badges, choices, rows, pages and the form check (see plugin-ui.ts). */

import type { FlarePluginActionPayload, FlarePluginChoicesBlock, FlarePluginFormError, FlarePluginFormIssue, FlarePluginInput, FlarePluginInputKind, FlarePluginMoneyValue, FlarePluginPageActionPayload, FlarePluginPageFilter, FlarePluginPageRef, FlarePluginPageState, FlarePluginPageViewModel, FlarePluginRow, FlarePluginRowCell, FlarePluginRowsBlock, FlarePluginStrings, FlarePluginTone, FlarePluginViewModel } from "./plugin-ui-model";
import { flarePluginFileValue, flarePluginInputVisible, flarePluginVisibleInputs } from "./plugin-ui-model";
import { flarePluginCheckMoney, flarePluginDateTime, flarePluginFilterInputs, flarePluginMoneyAmount } from "./plugin-ui-format";

// ── badges and the choices limit ─────────────────────────────────────────────

const TONES: ReadonlySet<string> = new Set<FlarePluginTone>([
  "neutral",
  "info",
  "success",
  "warning",
  "danger",
]);
/** A badge's tone as drawn: one of PluginTone, anything else neutral (spec rules.badge). */
export function flarePluginBadgeTone(tone: unknown): FlarePluginTone {
  if (tone === "brand") return "info";
  return typeof tone === "string" && TONES.has(tone)
    ? (tone as FlarePluginTone)
    : "neutral";
}

/** A multiple choice's cap, or undefined (single choice, absent or not a positive count). */
export function flarePluginChoiceCap(
  block: FlarePluginChoicesBlock,
): number | undefined {
  const max = block.maxSelections;
  return block.multiple &&
    typeof max === "number" &&
    Number.isInteger(max) &&
    max > 0
    ? max
    : undefined;
}

/** Whether option `index` is disabled by the cap: the draft is full and does not hold it (spec rules.maxSelections). */
export function flarePluginChoiceCapped(
  block: FlarePluginChoicesBlock,
  draft: ReadonlyArray<number>,
  index: number,
): boolean {
  const cap = flarePluginChoiceCap(block);
  return cap !== undefined && draft.length >= cap && !draft.includes(index);
}

/** Whether a draft fits the cap (always without one). */
export function flarePluginWithinCap(
  block: FlarePluginChoicesBlock,
  draft: ReadonlyArray<number>,
): boolean {
  const cap = flarePluginChoiceCap(block);
  return cap === undefined || draft.length <= cap;
}

// ── plugin pages ─────────────────────────────────────────────────────────────

/** The rows to draw: in order, each key once, the first kept (spec rules.pageRows). */
export function flarePluginRowsOnce(
  rows: ReadonlyArray<FlarePluginRow>,
): FlarePluginRow[] {
  const seen = new Set<string>();
  return rows.filter((row) =>
    seen.has(row.key) ? false : (seen.add(row.key), true),
  );
}

/**
 * A list item's two lines (spec rules.pageRows): the first cell, and the other cells in column order (time columns
 * formatted as in `time`, blank cells skipped) joined with " · ", or null when none is left.
 */
export function flarePluginRowTexts(
  block: Pick<FlarePluginRowsBlock, "columns">,
  row: FlarePluginRow,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  utcOffsetMinutes?: number,
  formatTime?: (ms: number) => string,
): string[] {
  return block.columns.map((column, index) => {
    const cell = row.cells[index];
    if (column.format === "time" && typeof cell?.timeMs === "number")
      return formatTime?.(cell.timeMs) ?? flarePluginDateTime(cell.timeMs, nowMs, strings, utcOffsetMinutes);
    // A person reads as their name (rules.rowsIcon), never the user id.
    if (cell?.format?.kind === "person" && cell.user?.name) return cell.user.name;
    return cell?.text ?? "";
  });
}
/**
 * A record row of a rows block with `icon` (spec rules.rowsIcon, the 5.8 ledger line): the second cell titles it, the
 * other cells but the first and the toned or unmapped ones make the line under it (" · ", null when empty), the first
 * cell is the value at the end and the toned cells its Tags.
 */
export function flarePluginRecordLine(
  block: Pick<FlarePluginRowsBlock, "columns">,
  row: FlarePluginRow,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  utcOffsetMinutes?: number,
  formatTime?: (ms: number) => string,
): { title: string; line: string | null; value: string; tags: FlarePluginRowCell[] } {
  const texts = flarePluginRowTexts(block, row, nowMs, strings, utcOffsetMinutes, formatTime);
  const toned = (index: number) => Boolean(row.cells[index] && (row.cells[index].tone !== undefined || row.cells[index].unmapped));
  const rest = texts.filter((text, index) => index > 1 && !toned(index) && text.trim());
  return {
    title: texts[1] ?? "",
    line: rest.length ? rest.join(" · ") : null,
    value: texts[0] ?? "",
    tags: row.cells.filter((_, index) => index > 0 && toned(index)),
  };
}
export function flarePluginRowLines(
  block: Pick<FlarePluginRowsBlock, "columns">,
  row: FlarePluginRow,
  nowMs: number,
  strings: Pick<FlarePluginStrings, "dateTime" | "dateTimeYear">,
  utcOffsetMinutes?: number,
  formatTime?: (ms: number) => string,
): { primary: string; secondary: string | null } {
  const texts = flarePluginRowTexts(
    block,
    row,
    nowMs,
    strings,
    utcOffsetMinutes,
    formatTime,
  );
  const rest = texts.slice(1).filter((text) => text.trim());
  return {
    primary: texts[0] ?? "",
    secondary: rest.length ? rest.join(" · ") : null,
  };
}

/** A page's state from what the host passes (spec rules.page). */
export function flarePluginPageState(
  view: FlarePluginViewModel | undefined,
  loading: boolean,
  error: string | undefined,
): FlarePluginPageState {
  if (view) return view.available ? "loaded" : "unavailable";
  return error && !loading ? "error" : "loading";
}

/**
 * A page's select filters (spec rules.pageFilters): with a rows block, the filter inputs of kind select, each with
 * all (value null, labelled `all`) and its choices; selected is the host's value when it is a choice, else null.
 */
export function flarePluginPageFilters(
  view: FlarePluginViewModel,
  filters: Record<string, unknown> | undefined,
  all: string,
): FlarePluginPageFilter[] {
  if (!(view.blocks ?? []).some((block) => block.kind === "rows")) return [];
  return flarePluginFilterInputs(view)
    .filter((input) => input.kind === "select" && input.choices?.length)
    .map((input) => {
      const choices = input.choices ?? [];
      const value = filters?.[input.id];
      const selected =
        typeof value === "string" &&
        choices.some((choice) => choice.value === value)
          ? value
          : null;
      return {
        input,
        tabs: [
          { value: null, label: all },
          ...choices.map((choice) => ({
            value: choice.value,
            label: choice.label,
          })),
        ],
        selected,
      };
    });
}

/** The host's filters with one input set to `value`, or without it for all (null). */
export function flarePluginPageFilterValues(
  filters: Record<string, unknown> | undefined,
  inputId: string,
  value: string | null,
): Record<string, unknown> {
  const next = { ...(filters ?? {}) };
  if (value === null) delete next[inputId];
  else next[inputId] = value;
  return next;
}

/** The payload of an action run on a page: the page, the view's data when it has one, and what the action carries. */
export function flarePluginPagePayload(
  page: FlarePluginPageRef,
  view: FlarePluginPageViewModel | undefined,
  payload: FlarePluginActionPayload,
): FlarePluginPageActionPayload {
  return {
    page: { pluginId: page.pluginId, page: page.page },
    ...(view?.data ? { data: view.data } : {}),
    ...payload,
  };
}

// ── forms ──────────────────────────────────────────────────────────────────

/** Characters as the core SDK counts them: Unicode code points. */
const codePoints = (s: string) => [...s].length;
const DEFAULT_MAX_LENGTH: Partial<Record<FlarePluginInputKind, number>> = {
  text: 256,
  password: 256,
  textarea: 2000,
  options: 100,
};
const DEFAULT_MAX_ITEMS: Partial<Record<FlarePluginInputKind, number>> = {
  options: 50,
  members: 500,
};

export function flarePluginMaxLength(
  input: FlarePluginInput,
): number | undefined {
  return input.maxLength ?? DEFAULT_MAX_LENGTH[input.kind];
}

/** Most option rows / members of an input. */
export function flarePluginMaxItems(input: FlarePluginInput): number {
  return input.max ?? DEFAULT_MAX_ITEMS[input.kind] ?? 1;
}

/** Fewest option rows the editor keeps. */
export function flarePluginMinRows(input: FlarePluginInput): number {
  return Math.max(input.min ?? 1, 1);
}

/** The editable draft of one input: `values[id]`, else its default. */
export type FlarePluginLocationPrecision = "coarse" | "fine";
/**
 * A location input's value (flare-im-plugin-sdk-protocol UiLocationValue): what the engine writes into the input when the
 * viewer's one-time location (locationOnce) completes, already truncated to the input's precision.
 */
export interface FlarePluginLocationValue {
  latitude: number;
  longitude: number;
  accuracyM: number;
  precision: FlarePluginLocationPrecision;
}
/** What a location input shows while the host locates: the host's state by input id. */
export interface FlarePluginLocationState {
  /** The fix the engine wrote (`{kind: "input", input, value}`). */
  value?: FlarePluginLocationValue;
  locating?: boolean;
  error?: string;
}
/** A location input's key: `locate` asks the host to run the page's locationOnce action into this input. */
export interface FlarePluginLocationAction {
  action: "locate" | "clear";
  inputId: string;
  input: FlarePluginInput;
  formValues: Record<string, unknown>;
}

const LOCATION_RULES: Record<FlarePluginLocationPrecision, { places: number; floorM: number }> = {
  coarse: { places: 2, floorM: 1000 },
  fine: { places: 5, floorM: 1 },
};
const placesOf = (n: number) => {
  const text = String(Math.abs(n));
  if (/e/i.test(text)) return 99;
  const dot = text.indexOf(".");
  return dot < 0 ? 0 : text.length - dot - 1;
};
/**
 * `value` as a location of `precision` (UiLocationValue::fits): the same precision, a point on the globe, no more
 * decimal places than the precision allows (2 coarse, 5 fine) and a whole accuracy of at least its floor (1000 m
 * coarse, 1 m fine). Anything else is null.
 */
export function flarePluginLocationValue(value: unknown, precision: FlarePluginLocationPrecision | undefined): FlarePluginLocationValue | null {
  if (!value || typeof value !== "object" || Array.isArray(value) || !precision) return null;
  const v = value as Record<string, unknown>;
  const { latitude, longitude, accuracyM } = v;
  if (v.precision !== precision) return null;
  if (typeof latitude !== "number" || typeof longitude !== "number" || typeof accuracyM !== "number") return null;
  if (![latitude, longitude, accuracyM].every(Number.isFinite)) return null;
  if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return null;
  const rules = LOCATION_RULES[precision];
  if (placesOf(latitude) > rules.places || placesOf(longitude) > rules.places) return null;
  if (!Number.isInteger(accuracyM) || accuracyM < rules.floorM) return null;
  return { latitude, longitude, accuracyM, precision };
}
/** The fix as a location input shows it: "31.23°N, 121.47°E" with the hemisphere letters, the digits as given. */
export function flarePluginLocationText(value: FlarePluginLocationValue): string {
  const lat = `${Math.abs(value.latitude)}°${value.latitude < 0 ? "S" : "N"}`;
  const lng = `${Math.abs(value.longitude)}°${value.longitude < 0 ? "W" : "E"}`;
  return `${lat}, ${lng}`;
}

export function flarePluginDraftValue(
  input: FlarePluginInput,
  values: Record<string, unknown> | undefined,
): unknown {
  const raw = values && input.id in values ? values[input.id] : input.default;
  switch (input.kind) {
    case "file":
    case "image":
    case "document":
      return flarePluginFileValue(raw) ? { fileId: raw.fileId } : null;
    case "location":
      return flarePluginLocationValue(raw, input.precision);
    case "money":
      // The draft is the amount as typed; the currency comes from the input.
      if (typeof raw === "string") return raw;
      return raw && typeof raw === "object" && typeof (raw as FlarePluginMoneyValue).amount === "string"
        ? (raw as FlarePluginMoneyValue).amount
        : "";
    case "password":
      return "";
    case "toggle":
      return raw === undefined || raw === null ? false : Boolean(raw);
    case "options":
      return Array.isArray(raw)
        ? raw.map((x) => (typeof x === "string" ? x : String(x ?? "")))
        : Array.from({ length: flarePluginMinRows(input) }, () => "");
    case "members":
      return Array.isArray(raw)
        ? raw.filter((x): x is string => typeof x === "string")
        : [];
    case "text":
    case "textarea":
      return typeof raw === "string" ? raw : "";
    case "select":
      return typeof raw === "string" ? raw : "";
    case "number":
    case "datetime":
      return typeof raw === "number" && Number.isFinite(raw) ? raw : null;
  }
  return raw;
}

export function flarePluginDraft(
  inputs: ReadonlyArray<FlarePluginInput>,
  values: Record<string, unknown> | undefined,
): Record<string, unknown> {
  const draft = Object.fromEntries(
    inputs.map((input) => [input.id, flarePluginDraftValue(input, values)]),
  );
  // Defaults seed once at initialization. A later discriminator change never
  // falls back to these defaults, including ali -> wechat while still visible.
  for (const input of inputs) if (!flarePluginInputVisible(input, inputs, draft)) delete draft[input.id];
  return draft;
}

const optionItems = (value: unknown) =>
  (Array.isArray(value) ? value : [])
    .map((x) => String(x ?? "").trim())
    .filter(Boolean);

/** The client's light check of one input: required and length. */
export function flarePluginCheckInput(
  input: FlarePluginInput,
  draft: unknown,
): FlarePluginFormIssue | null {
  const limit = flarePluginMaxLength(input);
  switch (input.kind) {
    case "file":
    case "image":
    case "document":
      return draft == null ? (input.required ? "required" : null) : flarePluginFileValue(draft) ? null : "invalidType";
    case "location":
      return draft == null ? (input.required ? "required" : null) : flarePluginLocationValue(draft, input.precision) ? null : "invalidType";
    case "money":
      return flarePluginCheckMoney(input, draft);
    case "password":
    case "text":
    case "textarea": {
      const text = String(draft ?? "").trim();
      if (input.required && !text) return "required";
      if (limit !== undefined && codePoints(text) > limit) return "tooLong";
      return null;
    }
    case "number":
    case "datetime":
      return input.required && (draft === null || draft === undefined)
        ? "required"
        : null;
    case "select":
      return input.required && !draft ? "required" : null;
    case "options": {
      const items = optionItems(draft);
      if (input.required && !items.length) return "required";
      if (limit !== undefined && items.some((item) => codePoints(item) > limit))
        return "tooLong";
      return null;
    }
    case "members":
      return input.required && !(Array.isArray(draft) && draft.length)
        ? "required"
        : null;
    default:
      return null;
  }
}

export function flarePluginCheckForm(
  inputs: ReadonlyArray<FlarePluginInput>,
  draft: Record<string, unknown>,
): FlarePluginFormError[] {
  const errors: FlarePluginFormError[] = [];
  for (const input of flarePluginVisibleInputs(inputs, draft)) {
    const issue = flarePluginCheckInput(input, draft[input.id]);
    if (issue) errors.push({ input: input.id, issue });
  }
  return errors;
}

/** What submit hands over: trimmed text, cleaned option rows, only the inputs with a value. */
export function flarePluginFormValues(
  inputs: ReadonlyArray<FlarePluginInput>,
  draft: Record<string, unknown>,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const input of flarePluginVisibleInputs(inputs, draft)) {
    const value = draft[input.id];
    switch (input.kind) {
      case "file":
      case "image":
      case "document":
        if (flarePluginFileValue(value)) out[input.id] = { fileId: value.fileId };
        break;
      case "location": {
        const fix = flarePluginLocationValue(value, input.precision);
        if (fix) out[input.id] = fix;
        break;
      }
      case "money": {
        const amount = flarePluginMoneyAmount(typeof value === "string" ? value : "");
        const currency = input.money?.currency;
        if (amount && currency) out[input.id] = { amount, currency } satisfies FlarePluginMoneyValue;
        break;
      }
      case "password":
        if (typeof value === "string" && value) out[input.id] = value;
        break;
      case "text":
      case "textarea": {
        const text = String(value ?? "").trim();
        if (text) out[input.id] = text;
        break;
      }
      case "number":
      case "datetime":
        if (typeof value === "number" && Number.isFinite(value))
          out[input.id] = value;
        break;
      case "toggle":
        out[input.id] = Boolean(value);
        break;
      case "select":
        if (typeof value === "string" && value) out[input.id] = value;
        break;
      case "options": {
        const items = optionItems(value);
        if (items.length) out[input.id] = items;
        break;
      }
      case "members":
        if (Array.isArray(value) && value.length) out[input.id] = [...value];
        break;
    }
  }
  return out;
}

/** The words for one form error under its input. */
export function flarePluginIssueText(
  issue: FlarePluginFormIssue,
  input: FlarePluginInput | undefined,
  strings: FlarePluginStrings,
): string {
  switch (issue) {
    case "required":
      return strings.required;
    case "tooLong":
      return strings.tooLong;
    case "outOfRange":
      return strings.outOfRange;
    case "duplicateItem":
      return strings.duplicateItem;
    case "tooFewItems":
      return strings.tooFewItems.replace("{n}", String(input?.min ?? 1));
    case "tooManyItems":
      return strings.tooManyItems.replace(
        "{n}",
        String(input ? flarePluginMaxItems(input) : 1),
      );
    default:
      return strings.invalid;
  }
}

/** "{length}/{max}" under a text or textarea: what was typed, in code points. */
export function flarePluginCounter(
  input: FlarePluginInput,
  draft: unknown,
): string | null {
  if (input.kind !== "text" && input.kind !== "textarea") return null;
  const limit = flarePluginMaxLength(input);
  return limit === undefined
    ? null
    : `${codePoints(String(draft ?? ""))}/${limit}`;
}
