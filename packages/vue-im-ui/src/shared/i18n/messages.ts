import { shallowRef, triggerRef } from "vue";
import { flareAppMessagesEnUS, flareAppMessagesZhCN } from "./app-messages.generated";
import { flareMessagesEnUS, flareMessagesZhCN } from "./messages.generated";

/** Locales shipped with the kit. */
export type FlareBuiltinLocale = "zh-CN" | "en-US";
/**
 * Any BCP 47 tag. The two built-ins stay as literal hints for autocompletion;
 * hosts add more (including RTL languages) with {@link registerFlareMessages}.
 */
export type FlareLocale = FlareBuiltinLocale | (string & {});

export type FlareMessageTree = {
  [key: string]: string | FlareMessageTree;
};

/** Fallback for every lookup miss and the locale used when nothing is stored. */
export const FLARE_DEFAULT_LOCALE: FlareLocale = "zh-CN";

// Task components also render outside the reference app. Keep host overrides
// separate from the generated copy shared by the native and web apps.
function taskMessages(catalog: FlareMessageTree): FlareMessageTree {
  return { task: structuredClone((catalog.app as FlareMessageTree).task) };
}

/**
 * The built-in locales. Their trees are generated (messages.generated.ts, from strings/kit-vue.json);
 * hosts add or extend locales with {@link registerFlareMessages}.
 */
export const flareMessages: Record<string, FlareMessageTree> = {
  "zh-CN": {
    ...flareMessagesZhCN,
    app: taskMessages(flareAppMessagesZhCN),
    voicePress: {
      phone: "按住说话，松开发送", pointer: "按住鼠标左键说话",
      keyboard: "键盘或读屏激活可免按录音。满 65 秒自动发送。",
      slide: "上滑取消", move: "上移取消", slideBack: "滑回继续录音", moveBack: "移回继续录音",
      keep: "松开保留", cancel: "松开取消", send: "松开发送", cancelled: "已取消录音",
      short: "说话时间太短，未发送", finish: "请先完成当前编辑或回复",
      countdown: "{count} 秒后自动发送", paused: "录音已暂停", full: "已录满 65 秒",
      tryAgain: "已允许使用麦克风，请重新按住说话", failed: "发送失败，录音已保留",
      draftsFull: "请先发送或丢弃其他会话中保留的录音",
    },
  },
  "en-US": {
    ...flareMessagesEnUS,
    app: taskMessages(flareAppMessagesEnUS),
    voicePress: {
      phone: "Hold to talk, release to send", pointer: "Hold the left mouse button to talk",
      keyboard: "Press Enter or Space, or activate with a screen reader to record hands-free. Sends automatically after 65 seconds.",
      slide: "Slide up to cancel", move: "Move up to cancel", slideBack: "Slide back to continue", moveBack: "Move back to continue",
      keep: "Release to keep", cancel: "Release to cancel", send: "Release to send", cancelled: "Recording cancelled",
      short: "Recording too short. Nothing sent.", finish: "Finish your edit or reply first",
      countdown: { one: "Sending in 1 second", other: "Sending in {count} seconds" },
      paused: "Recording paused", full: "65-second limit reached",
      tryAgain: "Microphone access granted. Hold to talk again.", failed: "Couldn’t send. Your recording is saved.",
      draftsFull: "Send or discard a recording in another chat first",
    },
  },
};

/** The CLDR plural categories a message value may carry forms for. */
export type FlarePluralCategory = "zero" | "one" | "two" | "few" | "many" | "other";
/** A message with plural forms: `other` always, any other CLDR category the language needs. */
export type FlarePluralMessage = Partial<Record<FlarePluralCategory, string>> & { other: string };

const PLURAL_CATEGORIES: ReadonlySet<string> = new Set(["zero", "one", "two", "few", "many", "other"]);

/** Whether a message tree value is a set of plural forms rather than a namespace. */
export function isFlarePluralMessage(value: unknown): value is FlarePluralMessage {
  if (!value || typeof value !== "object") return false;
  const entries = Object.entries(value);
  return typeof (value as { other?: unknown }).other === "string"
    && entries.every(([category, form]) => PLURAL_CATEGORIES.has(category) && typeof form === "string");
}

const pluralRules = new Map<string, Intl.PluralRules>();
/**
 * The CLDR cardinal category of `count` in `locale` (spec/plural-vectors.json), from the platform's
 * Intl.PluralRules. A tag the runtime cannot read counts as the default locale.
 */
export function flarePluralCategory(locale: FlareLocale | string, count: number): FlarePluralCategory {
  const tag = String(locale || FLARE_DEFAULT_LOCALE);
  let rules = pluralRules.get(tag);
  if (!rules) {
    try {
      rules = new Intl.PluralRules(tag);
    } catch {
      rules = new Intl.PluralRules(FLARE_DEFAULT_LOCALE);
    }
    pluralRules.set(tag, rules);
  }
  return rules.select(count) as FlarePluralCategory;
}

/** The form of a plural message for `count`; a category the message has no form for reads `other`. */
export function flarePluralForm(message: FlarePluralMessage, locale: FlareLocale | string, count: number): string {
  return message[flarePluralCategory(locale, count)] ?? message.other;
}

function lookupMessage(
  tree: Record<string, unknown>,
  key: string,
): string | FlarePluralMessage | undefined {
  let cursor: unknown = tree;
  for (const part of key.split(".")) {
    if (
      !cursor ||
      typeof cursor !== "object" ||
      !(part in (cursor as Record<string, unknown>))
    ) {
      return undefined;
    }
    cursor = (cursor as Record<string, unknown>)[part];
  }
  return typeof cursor === "string" || isFlarePluralMessage(cursor) ? cursor : undefined;
}

/**
 * A plural message's form for the count it is given (`count`, else `n`; not a number reads `other`).
 */
function selectPluralForm(
  hit: string | FlarePluralMessage,
  locale: FlareLocale,
  params?: Record<string, string | number>,
): string {
  if (typeof hit === "string") return hit;
  const count = Number(params?.count ?? params?.n);
  return Number.isFinite(count) ? flarePluralForm(hit, locale, Math.abs(count)) : hit.other;
}

function interpolateMessage(
  template: string,
  params?: Record<string, string | number>,
): string {
  if (!params) return template;
  return template.replace(/\{(\w+)\}/g, (_, name: string) =>
    String(params[name] ?? `{${name}}`),
  );
}

/**
 * Fires on every {@link registerFlareMessages}. {@link resolveFlareMessage} reads it, so a render or a computed that
 * translated runs again when copy arrives after it, as a resource pack does after first paint.
 */
const messagesChanged = shallowRef(0);

/**
 * Deep-merge `patch` into `target`, copying every subtree it adds: the kit's tree never holds a reference to
 * the host's object, so a host editing its tree later does not change the kit's messages (and registering
 * the same tree for two locales does not tie them together).
 */
function mergeTree(target: FlareMessageTree, patch: FlareMessageTree): void {
  for (const [key, value] of Object.entries(patch)) {
    const existing = target[key];
    if (typeof value === "string") target[key] = value;
    // Plural forms are one message: a host's set replaces the kit's whole, never mixes with it.
    else if (typeof existing !== "object" || existing == null || isFlarePluralMessage(value)) target[key] = structuredClone(value);
    else mergeTree(existing, value);
  }
}

/**
 * Register (or extend) the message tree for a locale. Unknown locales are
 * created; known ones are deep-merged so a host can add a language or patch a
 * few keys of a built-in one. Lookups for a registered locale still fall back
 * to {@link FLARE_DEFAULT_LOCALE} for keys the host has not translated.
 */
export function registerFlareMessages(
  locale: FlareLocale,
  tree: FlareMessageTree,
): void {
  const existing = flareMessages[locale];
  if (existing) mergeTree(existing, tree);
  else flareMessages[locale] = structuredClone(tree);
  triggerRef(messagesChanged);
}

/** Registered locale tags, built-ins first. */
export function listFlareLocales(): FlareLocale[] {
  return Object.keys(flareMessages);
}

/**
 * Map a requested tag to a registered locale: exact match, then the first
 * registered locale sharing the language subtag ("en-GB" → "en-US"), then the
 * default locale.
 */
export function resolveFlareLocale(
  locale: FlareLocale | string | undefined,
): FlareLocale {
  const wanted = String(locale ?? "").trim();
  if (!wanted) return FLARE_DEFAULT_LOCALE;
  if (flareMessages[wanted]) return wanted;
  const lang = wanted.toLowerCase().split(/[-_]/)[0];
  const sibling = Object.keys(flareMessages).find(
    (tag) => tag.toLowerCase().split(/[-_]/)[0] === lang,
  );
  return sibling ?? FLARE_DEFAULT_LOCALE;
}

/**
 * Locale-explicit message resolver over {@link flareMessages}. Pure (no Vue
 * context), so plain modules that already thread a `locale` can localize
 * without the `useFlareI18n` provider. Falls back to the default locale, then the key.
 */
export function resolveFlareMessage(
  locale: FlareLocale | string | undefined,
  key: string,
  params?: Record<string, string | number>,
): string {
  void messagesChanged.value;
  const loc = resolveFlareLocale(locale);
  const own = lookupMessage(flareMessages[loc] as Record<string, unknown>, key);
  // A plural message picks its form by the rules of the language it is written in.
  const [hit, language] = own !== undefined
    ? [own, loc]
    : [lookupMessage(flareMessages[FLARE_DEFAULT_LOCALE] as Record<string, unknown>, key), FLARE_DEFAULT_LOCALE];
  return interpolateMessage(hit === undefined ? key : selectPluralForm(hit, language, params), params);
}

// The provider also supplies modules outside setup(). Their computed values
// must update on a language change even when the underlying rows are unchanged.
const runtimeLocale = shallowRef<FlareLocale>(FLARE_DEFAULT_LOCALE);

export function setFlareRuntimeLocale(locale: FlareLocale): void {
  runtimeLocale.value = locale;
}

export function currentFlareRuntimeLocale(): FlareLocale {
  return runtimeLocale.value;
}

/** Translate against the current runtime locale (see {@link setFlareRuntimeLocale}). */
export function translateFlare(
  key: string,
  params?: Record<string, string | number>,
): string {
  return resolveFlareMessage(runtimeLocale.value, key, params);
}
