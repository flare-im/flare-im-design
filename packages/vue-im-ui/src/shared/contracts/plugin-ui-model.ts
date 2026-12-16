/** The resolved plugin view shape the kit draws: blocks, inputs, view models and copy (see plugin-ui.ts). */

import type { FlarePluginLocationPrecision } from "./plugin-ui-rules";

export type FlarePluginTone =
  "neutral" | "info" | "success" | "warning" | "danger";
export type FlarePluginActionStyle = "primary" | "danger";

/** A resolved action. `target`, `input` and `hiddenWhen` may ride along in the JSON; the kit ignores them. */
export interface FlarePluginAction {
  id: string;
  label: string;
  style?: FlarePluginActionStyle;
  /** Asked first in the kit DangerConfirm. */
  confirm?: string;
  /** Input ids collected first in PluginForm. */
  form?: ReadonlyArray<string>;
  /** An admin page action's input bound over the page data; the view sends it as the payload's `input`. */
  values?: Record<string, unknown>;
  /** `menu`: the action lives in the card's ⋯ menu (it arrives in view.menuActions). */
  placement?: "menu";
  /**
   * Where the action goes, as the view gives it (flare-im-plugin-sdk-protocol UiActionTarget). The kit reads a native
   * target's `into`: a page action writing into one of the form's own inputs runs through that input's key
   * ({@link flarePluginNativeIntoKey}), so the host's answer lands in the form's current scope.
   */
  target?: FlarePluginActionTarget;
  /** Which list card a page destination joins (docs/plugin-experience.md R2.1); absent: one untitled card. */
  group?: "common" | "records";
  /** Kit icon name drawn in a list row's leading slot; none leaves no gap. */
  icon?: string;
  /** R2.5: why the action cannot run now — its key is disabled and the reason is written under it (a list row's detail). */
  disabledReason?: string;
}

/** An action's target (flare-im-plugin-sdk-protocol UiActionTarget); the kit only reads a native target. */
export type FlarePluginActionTarget =
  | { kind: "native"; capability: string; params?: Record<string, unknown>; into?: string }
  | { kind: "operation"; operation: string }
  | { kind: "page"; page: string; pluginId?: string }
  | { kind: "flow"; pluginId?: string; flow: string; input?: unknown }
  | { kind: "complete"; output?: unknown };

/** Host capabilities that write a file into an upload input (file, image, document). */
export const FLARE_PLUGIN_UPLOAD_CAPABILITIES: ReadonlyArray<string> = ["documentCapture", "selectImage", "camera", "selectFile"];

/**
 * Which key of `input` a native action target runs through when it names that input as `into`: the input's own
 * file key (`file`: a choose, or a replace when it already holds one) for an upload capability into an upload
 * input, its locate key (`location`) for `locationOnce` into a location input, and nothing otherwise (the action
 * goes out as itself).
 */
export function flarePluginNativeIntoKey(
  target: FlarePluginActionTarget | undefined,
  input: Pick<FlarePluginInput, "id" | "kind">,
): "file" | "location" | undefined {
  if (target?.kind !== "native" || !target.into || target.into !== input.id) return undefined;
  if (target.capability === "locationOnce") return input.kind === "location" ? "location" : undefined;
  return FLARE_PLUGIN_UPLOAD_CAPABILITIES.includes(target.capability) && flarePluginIsUpload(input.kind)
    ? "file"
    : undefined;
}

/**
 * What a resolved field or cell adds to its plain text (flare-im-plugin-sdk-protocol ResolvedUiFormat). The text alone is
 * always right to draw: a format from a newer protocol, or on a surface that has no use for it, falls back to it.
 */
export type FlarePluginFormat =
  /** `currency`: the code the amount is in (R10); with a known scale it is written as the payment formatter writes it. */
  | { kind: "money"; minor: string; scale?: number; assetId?: string; currency?: string }
  | { kind: "enum"; raw: string }
  | { kind: "person"; userId: string }
  | { kind: "reference"; id: string; labelled: boolean }
  | { kind: "time"; atMs: number }
  /** The value in percent (a ratio already multiplied by 100); the text is already "12.5%". */
  | { kind: "percent"; percent: number; decimals: number }
  /** Milliseconds: the kit writes them in the viewer's language (flarePluginDurationText). */
  | { kind: "duration"; ms: number }
  /** A count: the kit writes it compact in the viewer's language (flarePluginCompactCount). */
  | { kind: "count"; count: number }
  /** A size in bytes; the text is already "1.5 MB". */
  | { kind: "bytes"; bytes: number };

export interface FlarePluginField {
  label: string;
  value: string;
  format?: FlarePluginFormat;
  user?: import("./user-identity").FlareUserIdentityValue;
  /** The plugin's value label declared a tone ({label, tone} values or an enum format): drawn as the kit Tag (R3). */
  tone?: FlarePluginTone | string;
  /** The plugin declared values and this one is not among them: drawn as pluginView.unknownStatus, never raw. */
  unmapped?: boolean;
}
/**
 * An entry's or a row's enumerated value as words and a tone (the plugin's valueLabels), such as a ledger line's
 * kind; drawn as the kit Tag. The tone may come from a newer protocol: draw it through flarePluginBadgeTone.
 */
export interface FlarePluginBadge {
  text: string;
  tone: FlarePluginTone;
  /** Not among the plugin's declared values: drawn as pluginView.unknownStatus (R3). */
  unmapped?: boolean;
}

export interface FlarePluginTextBlock {
  kind: "text";
  text: string;
  maxLines?: number;
  style?: "body" | "title" | "secondary";
}
export interface FlarePluginFieldsBlock {
  kind: "fields";
  fields: ReadonlyArray<FlarePluginField>;
}
export interface FlarePluginChoice {
  index: number;
  label: string;
  selected: boolean;
  count?: number;
  percent?: number;
}
export interface FlarePluginChoicesBlock {
  kind: "choices";
  options: ReadonlyArray<FlarePluginChoice>;
  multiple: boolean;
  voted: boolean;
  closed: boolean;
  showResults: boolean;
  total?: number;
  inputName: string;
  /** A multiple choice's cap (1..=option count): options outside the draft are disabled once it is full. */
  maxSelections?: number;
  /** The block's submit action, present while the viewer can choose. */
  action?: FlarePluginAction;
}
/** The group an entry opens in a grouped list (the first item of each group carries it). */
export interface FlarePluginEntryGroup {
  key: string;
  label: string;
  count?: number;
  total?: number;
  percent?: number;
}
export interface FlarePluginEntry {
  index: number;
  text: string;
  name?: string;
  userId?: string;
  group?: FlarePluginEntryGroup;
  /** Drawn after the name and the me tag, before the text. */
  badge?: FlarePluginBadge;
  /** When it happened (epoch ms), drawn after the text (flarePluginDateTime). */
  timeMs?: number;
}
export interface FlarePluginEntriesBlock {
  kind: "entries";
  items: ReadonlyArray<FlarePluginEntry>;
  numbered: boolean;
  /** One flat list in groups: an item with `group` is preceded by its group header. */
  grouped?: boolean;
  total: number;
  more: boolean;
  emptyText?: string;
}
export interface FlarePluginPeopleGroup {
  label: string;
  userIds: ReadonlyArray<string>;
  count: number;
  tone?: FlarePluginTone;
}
export interface FlarePluginPeopleBlock {
  kind: "people";
  groups: ReadonlyArray<FlarePluginPeopleGroup>;
}
export interface FlarePluginStatusBlock {
  kind: "status";
  label?: string;
  text: string;
  tone: FlarePluginTone;
  unmapped?: boolean;
}
export interface FlarePluginProgressBlock {
  kind: "progress";
  label?: string;
  value: number;
  total: number;
  percent: number;
}
export interface FlarePluginTimeBlock {
  kind: "time";
  label?: string;
  atMs: number;
  endMs?: number;
  countdown: boolean;
}
export interface FlarePluginDividerBlock {
  kind: "divider";
}
export interface FlarePluginNoteBlock {
  kind: "note";
  text: string;
  tone?: FlarePluginTone;
}
export interface FlarePluginRowCell {
  text: string;
  timeMs?: number;
  format?: FlarePluginFormat;
  /** A toned value label (a status column): drawn as the kit Tag under the row's amount (R3). */
  tone?: FlarePluginTone | string;
  unmapped?: boolean;
  /** Optional host-owned identity presentation; never sent back as plugin command input. */
  user?: import("./user-identity").FlareUserIdentityValue;
}
export interface FlarePluginRow {
  key: string;
  cells: ReadonlyArray<FlarePluginRowCell>;
  /** `values`: what the action's form starts from on this row, by input id. */
  actions: ReadonlyArray<{ id: string; input: unknown; values?: Record<string, unknown> }>;
  detailInput?: unknown;
  /** Leads the row: the first line of a list item, the first cell of a table row. */
  badge?: FlarePluginBadge;
}
/**
 * Rows: a plugin page's list (every kit; they page with the page, so nextCursor is absent there) or a Vue console
 * table (FlarePluginRowsLayout).
 */
export interface FlarePluginRowsBlock {
  kind: "rows";
  source: string;
  columns: ReadonlyArray<{ label: string; format: "text" | "time" }>;
  rows: ReadonlyArray<FlarePluginRow>;
  nextCursor?: string;
  actions: ReadonlyArray<FlarePluginAction>;
  emptyText?: string;
  /** Ids of the view's inputs the page shows as its filters; absent: every input (flarePluginFilterInputs). */
  filters?: ReadonlyArray<string>;
  /** `cards`: one card per row where the host draws the table layout; a plugin page's list ignores it. */
  presentation?: "table" | "cards";
  /** A page list puts its rows under day headings by the first time column (flarePluginRowDayHeadings). */
  groupByDay?: boolean;
  /** A kit icon name: every page row is a record (spec rules.rowsIcon, flarePluginRecordLine). */
  icon?: string;
}
/** One item of a protected media block; nothing about its content is in the view. */
export interface FlarePluginProtectedItem {
  id: string;
  label: string;
  mediaType?: string;
  input: unknown;
}
/**
 * Private material read one item at a time through `action`: with a stated reason when `reasonInput` is declared (a
 * console), with one tap on the owner's own page (no `reasonInput`; the operation is owner-scoped).
 */
export interface FlarePluginProtectedMediaBlock {
  kind: "protected-media";
  label?: string;
  items: ReadonlyArray<FlarePluginProtectedItem>;
  action?: FlarePluginAction;
  inputName: string;
  reasonInput?: string;
  /** Reads the action's result: the address the host fetches for the viewer. */
  urlPath: string;
  emptyText?: string;
}
/**
 * What the host has for an item. `url` is the read's address: the server's short-lived https address (`?grant=`), or
 * what the host fetched (blob:, data:image). The kit never caches it.
 */
export interface FlarePluginProtectedMediaState {
  url?: string;
  loading?: boolean;
  error?: string;
}
/** What `protectedMediaRead` carries: the action request and the reason, for the host to run and audit. */
export interface FlarePluginProtectedMediaRead {
  action: FlarePluginAction;
  item: FlarePluginProtectedItem;
  reason: string;
  urlPath: string;
  /** The action's form values: the item and, when the operation takes it as input, the reason. */
  formValues: Record<string, unknown>;
}
/** Blocks under a heading, collapsible (vocabulary 2). Never holds a section, rows or protected media. */
export interface FlarePluginSectionBlock {
  kind: "section";
  label?: string;
  collapsed: boolean;
  blocks: ReadonlyArray<FlarePluginBlock>;
}
export type FlarePluginTrendDirection = "up" | "down" | "flat";
/** How a figure moved: the text as sent and its direction. */
export interface FlarePluginTrend {
  text: string;
  direction: FlarePluginTrendDirection;
}
export interface FlarePluginStat {
  label: string;
  /** The plain text, whatever `format` says. */
  value: string;
  format?: FlarePluginFormat;
  trend?: FlarePluginTrend;
  tone?: FlarePluginTone;
}
/** 2 to 6 figures side by side. */
export interface FlarePluginStatsBlock {
  kind: "stats";
  items: ReadonlyArray<FlarePluginStat>;
}
export type FlarePluginChartKind = "bar" | "line" | "donut";
export interface FlarePluginChartPoint {
  label: string;
  value: number;
  /** The value as text, through the block's format. */
  text: string;
}
export interface FlarePluginChartSeries {
  label?: string;
  points: ReadonlyArray<FlarePluginChartPoint>;
}
/** Up to 3 series (one for a donut) of up to 60 points, drawn from kit tokens with no chart library. */
export interface FlarePluginChartBlock {
  kind: "chart";
  chartKind: FlarePluginChartKind;
  series: ReadonlyArray<FlarePluginChartSeries>;
  /** Shown instead of a chart when no series has a point. */
  emptyText?: string;
}
export type FlarePluginImageAspect = "1:1" | "4:3" | "16:9" | "3:4";
/** A picture: a package asset, or a privately uploaded file of the plugin. The host turns either into an address. */
export interface FlarePluginImageBlock {
  kind: "image";
  asset?: string;
  fileId?: string;
  aspect: FlarePluginImageAspect;
  alt: string;
}
/** What `resolveImage` is asked for. */
export interface FlarePluginImageSource {
  asset?: string;
  fileId?: string;
}
/** A QR code of `value`; `refreshOperation` (a query) returns a fresh one, read at the block's own paths. */
export interface FlarePluginQrBlock {
  kind: "qr";
  value: string;
  label?: string;
  caption?: string;
  refreshOperation?: string;
  valuePath: string;
  expiresAtPath?: string;
  expiresAtMs?: number;
}
/** What `qrRefresh` carries: the host runs the query and passes back a view with the fresh code. */
export interface FlarePluginQrRefresh {
  operation: string;
  valuePath: string;
  expiresAtPath?: string;
}
export type FlarePluginHeroTone = "neutral" | "positive" | "warning" | "brand";
/** The page's lead figure (one per document): a balance, an amount, with up to 3 owned actions. */
export interface FlarePluginHeroBlock {
  kind: "hero";
  label?: string;
  value: string;
  /** The value is an amount. */
  amount: boolean;
  format?: FlarePluginFormat;
  subtitle?: string;
  tone: FlarePluginHeroTone;
  actions?: ReadonlyArray<FlarePluginAction>;
  /** The viewer may hide the value: the hero offers an eye toggle and draws dots while hidden. */
  maskable?: boolean;
}
export type FlarePluginStepState = "pending" | "current" | "done" | "failed";
export interface FlarePluginStepsBlock {
  kind: "steps";
  items: ReadonlyArray<{ label: string; state: FlarePluginStepState }>;
}
export type FlarePluginBannerTone = "info" | "success" | "warning" | "danger";
/** A prominent notice (at most 2 per document) with an optional owned action. */
export interface FlarePluginBannerBlock {
  kind: "banner";
  tone: FlarePluginBannerTone;
  text: string;
  action?: FlarePluginAction;
}
export interface FlarePluginTimelineItem {
  atMs: number;
  title: string;
  detail?: string;
  status?: FlarePluginBadge;
}
/** Up to 50 dated items, newest as the plugin ordered them. */
export interface FlarePluginTimelineBlock {
  kind: "timeline";
  items: ReadonlyArray<FlarePluginTimelineItem>;
  emptyText?: string;
}
/** The outcome of a fund action, a submission or a send (docs/plugin-experience.md R7): drawn as FlareResultView. */
export interface FlarePluginResultBlock {
  kind: "result";
  state: string;
  /** The state's label (pluginView.unknownStatus is drawn instead when unmapped). */
  title: string;
  tone: FlarePluginTone | string;
  unmapped?: boolean;
  amount?: string;
  format?: FlarePluginFormat;
  description?: string;
}
export type FlarePluginBlock =
  | FlarePluginResultBlock
  | FlarePluginTextBlock
  | FlarePluginFieldsBlock
  | FlarePluginChoicesBlock
  | FlarePluginEntriesBlock
  | FlarePluginPeopleBlock
  | FlarePluginStatusBlock
  | FlarePluginProgressBlock
  | FlarePluginTimeBlock
  | FlarePluginDividerBlock
  | FlarePluginNoteBlock
  | FlarePluginRowsBlock
  | FlarePluginProtectedMediaBlock
  | FlarePluginSectionBlock
  | FlarePluginStatsBlock
  | FlarePluginChartBlock
  | FlarePluginImageBlock
  | FlarePluginQrBlock
  | FlarePluginHeroBlock
  | FlarePluginStepsBlock
  | FlarePluginBannerBlock
  | FlarePluginTimelineBlock;

export type FlarePluginInputKind =
  | "file"
  | "text"
  | "password"
  | "textarea"
  | "number"
  | "toggle"
  | "select"
  | "datetime"
  | "options"
  | "members"
  | "money"
  | "image"
  | "document"
  | "location";
/** The amount rules of a money input, read by the core SDK: no paths are left. */
export interface FlarePluginMoneyRules {
  currency?: string;
  /** Fraction digits the amount may have; 2 when absent. */
  scale?: number;
  /** Bounds as decimal strings. */
  min?: string;
  max?: string;
}
/** A money input's value: a decimal string without sign or exponent, and the currency. */
export interface FlarePluginMoneyValue {
  amount: string;
  currency: string;
}
export type FlarePluginDocumentSide = "front" | "back" | "holding";
export interface FlarePluginInput {
  id: string;
  kind: FlarePluginInputKind;
  label: string;
  required?: boolean;
  placeholder?: string;
  maxLength?: number;
  min?: number;
  max?: number;
  default?: unknown;
  /** select: what it picks from. options: when present, the items are picked from these. */
  choices?: ReadonlyArray<{ value: string; label: string }>;
  /** Already translated help, drawn under the field (R6); absent: none. */
  help?: string;
  /** The host loads the choices, with the viewer's own permission, on `referenceLoad`. */
  reference?: FlarePluginReference;
  /** file, image and document: what may be uploaded and how. */
  file?: FlarePluginFilePolicy;
  /** money only. */
  money?: FlarePluginMoneyRules;
  /** document only: which side of the document. */
  side?: FlarePluginDocumentSide;
  /** location only: how precise a fix the input takes (its locationOnce writes one of this precision). */
  precision?: FlarePluginLocationPrecision;
  showWhen?: FlarePluginInputCondition;
}
/** Inputs whose value is an uploaded file's `{fileId}`: file, image and document. */
export function flarePluginIsUpload(kind: FlarePluginInputKind | string): boolean {
  return kind === "file" || kind === "image" || kind === "document";
}
/** Declarative form dependency; only an earlier unconditional select controls it. */
export interface FlarePluginInputCondition { field: string; anyOf: ReadonlyArray<string> }
export interface FlarePluginFilePolicy {
  accept: ReadonlyArray<string>;
  maxBytes: number;
  upload: { prepareOperation: string; completeOperation: string; purpose: string };
}
/** The only file value that may enter a plugin command. Never bytes, URLs or read grants. */
export interface FlarePluginFileValue { fileId: string }
export type FlarePluginFilePhase = "empty" | "selected" | "uploading" | "uploaded" | "failed";
/** Host-only state. Both tickets must match the current form field. */
export interface FlarePluginFileState {
  scope: string;
  generation: number;
  phase: FlarePluginFilePhase;
  value?: FlarePluginFileValue;
  fileName?: string;
  progress?: number;
  error?: string;
  /** Offers a host-owned private preview. */
  preview?: boolean;
  previewLoading?: boolean;
  /**
   * The picked or captured photo as an object URL (`URL.createObjectURL`), drawn in a document slot (§6.3). The host
   * owns it: revoked on remove, replace or when the form closes; never stored or sent anywhere.
   */
  previewUrl?: string;
}
export type FlarePluginFileActionKind = "choose" | "retry" | "cancel" | "replace" | "remove" | "preview" | "invalidate";
export interface FlarePluginFileAction {
  action: FlarePluginFileActionKind;
  inputId: string;
  input: FlarePluginInput;
  scope: string;
  generation: number;
  formValues: Record<string, unknown>;
}
let fileScopeSequence = 0;
export function flarePluginNewFileScope(): string {
  return `plugin-form-${Date.now().toString(36)}-${++fileScopeSequence}`;
}
export function flarePluginFileValue(value: unknown): value is FlarePluginFileValue {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const object = value as Record<string, unknown>;
  return Object.keys(object).length === 1 && typeof object.fileId === "string" &&
    /^[A-Za-z0-9_:-]{1,128}$/.test(object.fileId) && object.fileId === object.fileId.trim();
}
export function flarePluginInputVisible(input: FlarePluginInput, inputs: ReadonlyArray<FlarePluginInput>, draft: Record<string, unknown>): boolean {
  const condition = input.showWhen;
  if (!condition) return true;
  const index = inputs.indexOf(input);
  const controller = inputs.findIndex((item) => item.id === condition.field);
  return controller >= 0 && controller < index && inputs[controller].kind === "select" &&
    !inputs[controller].showWhen && Array.isArray(condition.anyOf) &&
    typeof draft[condition.field] === "string" && condition.anyOf.includes(draft[condition.field] as string);
}
export function flarePluginVisibleInputs(inputs: ReadonlyArray<FlarePluginInput>, draft: Record<string, unknown>): FlarePluginInput[] {
  return inputs.filter((input) => flarePluginInputVisible(input, inputs, draft));
}
/** A declared source of choices (flare-im-plugin-sdk-protocol UiReference). The kit reads only `parents`. */
export interface FlarePluginReference {
  /** The owning plugin; this plugin when absent (the wire may send null). */
  plugin?: string | null;
  operation: string;
  valuePath: string;
  labelPath: string;
  search?: string | null;
  params?: Record<string, unknown>;
  /** Operation input name to the sibling control that holds its value. */
  parents?: Record<string, string>;
}
/** A reference request or current-selection update; hosts may reuse options for the same directory. */
export interface FlarePluginReferenceRequest {
  /** The input id, or the absolute pointer of a configuration field. */
  id: string;
  reference: FlarePluginReference;
  /** The values of the reference's parents, by operation input name. */
  parents: Record<string, unknown>;
  /** The value already chosen, so the host can have it named. */
  selected?: string;
}
export type FlarePluginFormIssue =
  | "required"
  | "unknown"
  | "invalidType"
  | "tooLong"
  | "outOfRange"
  | "notAChoice"
  | "tooFewItems"
  | "tooManyItems"
  | "invalidItem"
  | "duplicateItem";
export interface FlarePluginFormError {
  input: string;
  issue: FlarePluginFormIssue;
}
/** Host-owned form layout; field names and submitted values remain the plugin's typed contract. */
export interface FlarePluginFormSection {
  id: string;
  title: string;
  fields: readonly string[];
}

/** What the host's resolveUser answers for a user id. */
export interface FlarePluginUser {
  name: string;
  avatarUrl?: string;
}
export type FlarePluginResolveUser = (
  userId: string,
) => FlarePluginUser | Promise<FlarePluginUser | undefined> | undefined;
/** A candidate for a members input. */
export interface FlarePluginMember {
  userId: string;
  name: string;
  avatarUrl?: string;
}
/**
 * Where the view sits (spec rules.inset): none (the host's surface pads it); sheet — straight in a kit sheet (md / lg /
 * xl); sheetTop — at the top of a sheet with more under it, e.g. a preface above PluginForm (md / lg / 0).
 */
export type FlarePluginViewInset = "none" | "sheet" | "sheetTop";
/** What `action(id, payload)` carries. */
export interface FlarePluginActionPayload {
  /** Chosen option indices of a choices block, ascending. */
  selection?: number[];
  /** Submitted form values by input id. */
  formValues?: Record<string, unknown>;
  /** The row of a rows action. */
  row?: { key: string; input: unknown };
  /** A page action's `values`: its input bound over the page data. */
  input?: Record<string, unknown>;
}
/** How a Vue PluginView draws a rows block: the kit DataTable (console admin lists) or a list (plugin pages). */
/** Explicit account layouts: wallet cards use row display amounts, flow fields are labeled data, and legacy/ledger fields keep their headline semantics. */
export type FlarePluginPageAppearance = "document" | "account";
export type FlarePluginRowsLayout = "table" | "list";

/** Why a view is unavailable, or (unbound_copy) read-only (ResolvedPluginView.unavailableReason). */
export type FlarePluginUnavailableReason =
  | "disabled"
  | "not_installed"
  | "no_permission"
  | "unsupported_platform"
  | "incompatible_version"
  | "catalog_unreachable"
  | "unbound_copy"
  /** This build cannot draw it; `minBuild` names the first one that can, when known (FlarePluginUpgradeNotice). */
  | "upgrade_required";

export interface FlarePluginPresentation {
  renderer: string;
  props: Record<string, unknown>;
  actions: Record<string, string>;
}

export interface FlarePluginViewModel {
  presentation?: FlarePluginPresentation;
  available: boolean;
  /** Why it is unavailable; unbound_copy keeps it available but read-only (a forwarded or forged copy). */
  unavailableReason?: FlarePluginUnavailableReason;
  /** upgrade_required: the first build that draws it, when the plugin declared one. */
  minBuild?: number;
  title: string;
  fields: ReadonlyArray<FlarePluginField>;
  actions: ReadonlyArray<FlarePluginAction>;
  /** Actions of the card's ⋯ menu, in order (spec rules.menuActions); absent when there are none. */
  menuActions?: ReadonlyArray<FlarePluginAction>;
  blocks?: ReadonlyArray<FlarePluginBlock>;
  inputs?: ReadonlyArray<FlarePluginInput>;
  /** The contribution has a detail view ("see all"). */
  detail?: boolean;
  /**
   * Detail views only: the cursor of the next page. While it is set PluginDetailSheet offers load more; the host
   * fetches that page and passes back the merged view (the core SDK appends pages).
   */
  nextCursor?: string;
}

/**
 * A forwarded preview of a card: readable, with every action binding stripped (unbound_copy), even when the host
 * resolves a live view for it. Text blocks lose their expand key. An unavailable view stays as it is.
 */
export function flarePluginReadOnlyCopy(view: FlarePluginViewModel): FlarePluginViewModel {
  if (!view.available) return view;
  return {
    available: true,
    title: view.title,
    fields: view.fields,
    actions: [],
    ...(view.blocks ? { blocks: view.blocks.map((block) => (block.kind === "text" ? { kind: "text", text: block.text, ...(block.style ? { style: block.style } : {}) } : block)) } : {}),
    ...(view.presentation ? { presentation: view.presentation } : {}),
    unavailableReason: "unbound_copy",
  };
}

/** Page data-entry only. Passwords, confirmations and incomplete bindings retain their guarded sheet. */
export function flarePluginInlineFormAction(
  view: FlarePluginViewModel,
  actionId?: string,
): FlarePluginAction | undefined {
  if (!view.available || view.unavailableReason === "unbound_copy" || !actionId)
    return undefined;
  const action = view.actions.find((candidate) => candidate.id === actionId);
  if (!action?.form?.length || action.confirm) return undefined;
  const inputs = action.form.map((id) =>
    view.inputs?.find((input) => input.id === id),
  );
  return inputs.every((input) => input && input.kind !== "password")
    ? action
    : undefined;
}

/** The page a PluginPage shows, as invokePageAction names it. */
export interface FlarePluginPageRef {
  pluginId: string;
  page: string;
}
/**
 * A resolved plugin page (the core SDK's pluginPage result): a view plus `data`, what the page was resolved against
 * (the first page's source result, or a source-less page's arguments; only while available). An unavailable page is
 * `{available: false, title: "", unavailableReason}`.
 */
export interface FlarePluginPageViewModel extends FlarePluginViewModel {
  refreshMs?: number;
  data?: Record<string, unknown>;
  /** Sibling pages drawn as a segmented control (spec rules.pageTabs); absent: none. */
  tabs?: ReadonlyArray<FlarePluginPageTab>;
}
export interface FlarePluginPageTab { page: string; label: string; selected: boolean }
/** What PluginPage's action(id, payload) carries: the request invokePageAction takes, without platform and gesture. */
export interface FlarePluginPageActionPayload extends FlarePluginActionPayload {
  page: FlarePluginPageRef;
  /** view.data, when the view has it. */
  data?: Record<string, unknown>;
}
/** A page's state (spec rules.page). */
export type FlarePluginPageState =
  "loading" | "error" | "unavailable" | "loaded";
/** One select filter of a page (spec rules.pageFilters): its tabs, all first (value null), and the selected value. */
export interface FlarePluginPageFilter {
  input: FlarePluginInput;
  tabs: ReadonlyArray<{ value: string | null; label: string }>;
  selected: string | null;
}

/** The copy the pure rules need; the components fill it from the active locale. */
export interface FlarePluginStrings {
  deadlinePassed: string;
  remaining: string;
  dateTime: string;
  dateTimeYear: string;
  days: string;
  hours: string;
  minutes: string;
  required: string;
  tooLong: string;
  outOfRange: string;
  tooFewItems: string;
  tooManyItems: string;
  duplicateItem: string;
  invalid: string;
  /** "{n} 秒": the smallest unit of a duration. */
  seconds?: string;
  /** The count format's compact units, `exponent:suffix` pairs joined by `|` ("4:万|8:亿"). */
  countUnits?: string;
}
