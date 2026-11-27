#!/usr/bin/env node
/**
 * Generates the shared IM app copy for the four kits from `strings/app/*.json`, the single source.
 *
 * The app copy is the product wording every reference app shows (tab names, feature names, business failure
 * reasons). It lives here once, keyed exactly as the apps read it (`app.<key>` in Vue, `<keyInCamelCase>` natively),
 * so an app keeps only the copy no other app has.
 *
 *   strings/app/common.json   every app, the web app included
 *   strings/app/native.json   the apps besides the web app (transport settings, diagnostics, system permissions...)
 *
 * Each table is flat and bilingual, one entry per key: `{ "transport.mode.quic": { "zh-CN": "QUIC", "en-US": "QUIC" } }`.
 * A key is dotted lowerCamel and carries both languages; a key in two tables fails the build.
 *
 *   Flutter  packages/flutter-im-ui/lib/src/tokens/flare_app_strings.dart       FlareAppStrings + FlareAppStringsScope
 *   Compose  packages/android-im-ui/.../com/flare/im/ui/FlareAppStrings.kt      FlareAppStrings + LocalFlareAppStrings
 *   SwiftUI  packages/ios-im-ui/Sources/FlareIMUI/Tokens/FlareAppStrings.swift  FlareAppStrings + \.flareAppStrings
 *   Vue      packages/vue-im-ui/src/shared/i18n/app-messages.generated.ts       flareAppMessagesZhCN / flareAppMessagesEnUS (common)
 *            packages/vue-im-ui/src/shared/i18n/app-native-messages.generated.ts flareAppNativeMessagesZhCN / EnUS (native)
 * The native kits carry both tables in one class; Vue keeps them in two modules, so the web app registers only the
 * common one and its bundle carries no native copy.
 *
 * The apps' own copy goes through the same checks and emitters: this directory is the `@flare-im/strings` package,
 * and flare-im-examples/apps/scripts/generate-app-strings.mjs imports it by that name.
 *
 *   node strings/build-app.mjs            write the four tables
 *   node strings/build-app.mjs --check    fail if they are out of date
 */
import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..");
export const LOCALES = ["zh-CN", "en-US"];
const CJK = /[㐀-鿿豈-﫿]/;
const KEY = /^[a-z][A-Za-z0-9]*(\.[a-z][A-Za-z0-9]*)+$/;

export class AppStringsError extends Error {}
const fail = (message) => {
  throw new AppStringsError(message);
};

/** One flat bilingual table, checked: dotted lowerCamel keys, both languages present, no CJK in the English. */
export function readTable(file) {
  const name = relative(process.cwd(), file);
  const table = JSON.parse(readFileSync(file, "utf8"));
  for (const [key, entry] of Object.entries(table)) {
    if (!KEY.test(key)) fail(`${name}: "${key}" is not a dotted lowerCamel key`);
    for (const locale of LOCALES) {
      if (typeof entry?.[locale] !== "string" || entry[locale] === "") fail(`${name}: "${key}" has no ${locale} text`);
    }
    if (CJK.test(entry["en-US"])) fail(`${name}: "${key}" has CJK characters in its en-US text`);
  }
  return table;
}

/** Tables merged in order; a key two of them name fails, naming both. */
export function mergeTables(files, into = new Map()) {
  for (const file of files) {
    for (const [key, entry] of Object.entries(readTable(file))) {
      if (into.has(key)) fail(`${relative(process.cwd(), file)}: "${key}" already exists (${into.get(key).origin})`);
      into.set(key, { ...entry, origin: relative(process.cwd(), file) });
    }
  }
  return into;
}

/** The kit's shared app copy: every table in strings/app, by file name. */
export const kitAppTableFiles = () =>
  readdirSync(join(here, "app")).filter((n) => n.endsWith(".json")).sort().map((n) => join(here, "app", n));

const placeholders = (text) => [...new Set([...text.matchAll(/\{(\w+)\}/g)].map((m) => m[1]))];
const identifier = (key) => key.split(".").map((part, i) => (i ? part[0].toUpperCase() + part.slice(1) : part)).join("");

/**
 * The entries to emit, sorted by key so the output is stable. `context` holds keys that share the Vue tree with these
 * (the kit's, for an app table): they are checked for nesting but not emitted.
 */
export function entriesOf(merged, context = new Map()) {
  const all = new Set([...merged.keys(), ...context.keys()]);
  // The Vue output is a nested tree: a key that is both a text and another key's parent would be silently overwritten.
  for (const key of all) {
    const parts = key.split(".");
    for (let n = 1; n < parts.length; n++) {
      const prefix = parts.slice(0, n).join(".");
      if (all.has(prefix)) fail(`"${prefix}" is both a text and the parent of "${key}"`);
    }
  }
  const seen = new Map();
  return [...merged.entries()].sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)).map(([key, entry]) => {
    const id = identifier(key);
    if (seen.has(id)) fail(`"${key}" and "${seen.get(id)}" both become the identifier ${id}`);
    seen.set(id, key);
    const params = placeholders(entry["zh-CN"]);
    const english = placeholders(entry["en-US"]);
    if ([...params].sort().join() !== [...english].sort().join()) fail(`"${key}" uses different placeholders in zh-CN and en-US`);
    return { key, id, params, zh: entry["zh-CN"], en: entry["en-US"] };
  });
}

// A placeholder becomes a parameter name; one that is a language keyword (the copy has `{where}`) is renamed per language.
const SWIFT_KEYWORDS = new Set("as break case catch class continue default defer do else enum extension fallthrough false for func guard if import in init inout internal is let nil operator private protocol public repeat rethrows return self static struct subscript super switch throw throws true try typealias var where while".split(" "));
const KOTLIN_KEYWORDS = new Set("as break class continue do else false for fun if in interface is null object package return super this throw true try typealias typeof val var when while".split(" "));
const DART_KEYWORDS = new Set("assert break case catch class const continue default do else enum extends false final finally for if in is new null rethrow return super switch this throw true try var void while with".split(" "));

const oneLine = (text) => text.replace(/\s+/g, " ").trim();
const lowerFirst = (s) => s[0].toLowerCase() + s.slice(1);

/**
 * `names`: { cls, header, source, summary } plus per-language fields —
 * Dart `scope`; Kotlin `pkg`, `local`; Swift `envVar`, `access` ("public " or ""); TS `zhName`, `enName`, `treeType`.
 */
export function emitDart(entries, { cls, scope, header, source, summary }) {
  const q = (s) => `'${s.replace(/\\/g, "\\\\").replace(/'/g, "\\'").replace(/\$/g, "\\$").replace(/\n/g, "\\n")}'`;
  const table = (name, pick) => `const Map<String, String> ${name} = {\n${entries.map((e) => `  ${q(e.key)}: ${q(pick(e))},`).join("\n")}\n};`;
  const accessors = entries.map((e) => {
    const doc = `  /// ${oneLine(e.zh)} · ${oneLine(e.en)}`;
    if (!e.params.length) return `${doc}\n  String get ${e.id} => _text(${q(e.key)});`;
    const local = (p) => (DART_KEYWORDS.has(p) ? `${p}Value` : p);
    const sig = e.params.map((p) => `required Object ${local(p)}`).join(", ");
    const map = e.params.map((p) => `${q(p)}: ${local(p)}`).join(", ");
    return `${doc}\n  String ${e.id}({${sig}}) => _format(${q(e.key)}, {${map}});`;
  });
  return `// ${header}
// Source of truth: ${source}
// ignore_for_file: lines_longer_than_80_chars
// dart format off

import 'package:flutter/widgets.dart';

/// ${summary}
class ${cls} {
  const ${cls}._(this.localeTag, this._table);

  /// BCP 47 tag, written as the server profile writes a locale.
  final String localeTag;
  final Map<String, String> _table;

  static const ${cls} zhCN = ${cls}._('zh-CN', _zhCN);
  static const ${cls} enUS = ${cls}._('en-US', _enUS);

  /// The app language preference (\`zh\` / \`en\`) to its table.
  static ${cls} forLanguageCode(String code) => code == 'en' ? enUS : zhCN;

  /// The nearest [${scope}]; without one, the Chinese default the kit also defaults to.
  static ${cls} of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<${scope}>()?.strings ?? zhCN;

  /// Every key, for alignment tests.
  Iterable<String> get keys => _table.keys;

  /// The text of [key], placeholders included.
  String raw(String key) => _table[key] ?? key;

  /// The text of [key], or null when the table has no such key: a resource pack may only replace what is here.
  String? lookup(String key) => _table[key];

  /// This table with the texts of [entries]; unknown keys are ignored. [entries] must pass the kit overlay rules first.
  ${cls} applying(Map<String, String> entries) {
    final known = {
      for (final entry in entries.entries)
        if (_table.containsKey(entry.key)) entry.key: entry.value,
    };
    return known.isEmpty ? this : ${cls}._(localeTag, {..._table, ...known});
  }

  String _text(String key) => _table[key] ?? key;

  String _format(String key, Map<String, Object> args) {
    var text = _text(key);
    args.forEach((name, value) => text = text.replaceAll('{\$name}', '\$value'));
    return text;
  }

${accessors.join("\n\n")}
}

/// Puts the current language's [${cls}] in the tree; replacing [strings] rebuilds everything under it.
class ${scope} extends InheritedWidget {
  const ${scope}({super.key, required this.strings, required super.child});

  final ${cls} strings;

  @override
  bool updateShouldNotify(${scope} oldWidget) => oldWidget.strings != strings;
}

${table("_zhCN", (e) => e.zh)}

${table("_enUS", (e) => e.en)}
`;
}

export function emitKotlin(entries, { cls, pkg, local, header, source, summary }) {
  const q = (s) => `"${s.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\$/g, "\\$").replace(/\n/g, "\\n")}"`;
  // Hundreds of puts in one method approach the JVM's 64 KB method limit: fill the table in chunks.
  const chunk = 150;
  const table = (name, pick) => {
    const parts = [];
    for (let i = 0; i < entries.length; i += chunk) {
      const body = entries.slice(i, i + chunk).map((e) => `    table[${q(e.key)}] = ${q(pick(e))}`).join("\n");
      parts.push(`private fun ${name}Part${i / chunk}(table: MutableMap<String, String>) {\n${body}\n}`);
    }
    const calls = parts.map((_, i) => `    ${name}Part${i}(table)`).join("\n");
    return `${parts.join("\n\n")}\n\nprivate fun ${name}Table(): Map<String, String> {\n    val table = HashMap<String, String>(${Math.max(entries.length * 2, 16)})\n${calls}\n    return table\n}`;
  };
  const accessors = entries.map((e) => {
    const doc = `    /** ${oneLine(e.zh).replace(/\*\//g, "* /")} · ${oneLine(e.en).replace(/\*\//g, "* /")} */`;
    if (!e.params.length) return `${doc}\n    val ${e.id}: String get() = text(${q(e.key)})`;
    const name = (p) => (KOTLIN_KEYWORDS.has(p) ? `\`${p}\`` : p);
    const sig = e.params.map((p) => `${name(p)}: Any`).join(", ");
    const pairs = e.params.map((p) => `${q(p)} to ${name(p)}`).join(", ");
    return `${doc}\n    fun ${e.id}(${sig}): String = format(${q(e.key)}, ${pairs})`;
  });
  const prefix = lowerFirst(cls);
  return `// ${header}
// Source of truth: ${source}
@file:Suppress("MaxLineLength", "LargeClass", "LongMethod", "unused")

package ${pkg}

import androidx.compose.runtime.staticCompositionLocalOf

/** ${summary} */
class ${cls} private constructor(
    /** BCP 47 tag, written as the server profile writes a locale. */
    val localeTag: String,
    private val table: Map<String, String>,
) {
    /** Every key, for alignment tests. */
    val keys: Set<String> get() = table.keys

    /** The text of [key], placeholders included. */
    fun raw(key: String): String = table[key] ?: key

    /** The text of [key], or null when the table has no such key: a resource pack may only replace what is here. */
    fun lookup(key: String): String? = table[key]

    /** This table with the texts of [entries]; unknown keys are ignored. [entries] must pass the kit overlay rules first. */
    fun applying(entries: Map<String, String>): ${cls} {
        val known = entries.filterKeys { it in table }
        return if (known.isEmpty()) this else ${cls}(localeTag, table + known)
    }

    private fun text(key: String): String = table[key] ?: key

    private fun format(key: String, vararg args: Pair<String, Any>): String =
        args.fold(text(key)) { acc, (name, value) -> acc.replace("{\$name}", value.toString()) }

${accessors.join("\n\n")}

    companion object {
        val zhCN: ${cls} by lazy { ${cls}("zh-CN", ${prefix}ZhCNTable()) }
        val enUS: ${cls} by lazy { ${cls}("en-US", ${prefix}EnUSTable()) }

        /** The app language preference to its table. */
        fun forEnglish(english: Boolean): ${cls} = if (english) enUS else zhCN
    }
}

/** The current language's [${cls}]; the root switches it with the language preference, next to \`LocalFlareStrings\`. */
val ${local} = staticCompositionLocalOf { ${cls}.zhCN }

${table(`${prefix}ZhCN`, (e) => e.zh)}

${table(`${prefix}EnUS`, (e) => e.en)}
`;
}

export function emitSwift(entries, { cls, envVar, access, header, source, summary }) {
  const q = (s) => `"${s.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n")}"`;
  const prefix = lowerFirst(cls);
  const table = (name, pick) => `private let ${name}: [String: String] = [\n${entries.map((e) => `    ${q(e.key)}: ${q(pick(e))},`).join("\n")}\n]`;
  const accessors = entries.map((e) => {
    const doc = `    /// ${oneLine(e.zh)} · ${oneLine(e.en)}`;
    if (!e.params.length) return `${doc}\n    ${access}var ${e.id}: String { text(${q(e.key)}) }`;
    const local = (p) => (SWIFT_KEYWORDS.has(p) ? `${p}Value` : p);
    const sig = e.params.map((p) => (SWIFT_KEYWORDS.has(p) ? `${p} ${local(p)}: Any` : `${p}: Any`)).join(", ");
    const pairs = e.params.map((p) => `(${q(p)}, ${local(p)})`).join(", ");
    return `${doc}\n    ${access}func ${e.id}(${sig}) -> String { format(${q(e.key)}, [${pairs}]) }`;
  });
  return `// ${header}
// Source of truth: ${source}
// swiftlint:disable all

import SwiftUI

/// ${summary}
${access}struct ${cls}: Sendable, Equatable {
    /// BCP 47 tag, written as the server profile writes a locale.
    ${access}let localeTag: String
    private let table: [String: String]
    /// The replaced texts. The environment compares with \`==\` to decide whether to redraw; these are enough to compare.
    private var overrides: [String: String] = [:]

    ${access}static let zhCN = ${cls}(localeTag: "zh-CN", table: ${prefix}ZhCN)
    ${access}static let enUS = ${cls}(localeTag: "en-US", table: ${prefix}EnUS)

    /// The app language preference to its table.
    ${access}static func forEnglish(_ english: Bool) -> ${cls} { english ? enUS : zhCN }

    /// Every key, for alignment tests.
    ${access}var keys: Set<String> { Set(table.keys) }

    /// The text of \`key\`, placeholders included.
    ${access}func raw(_ key: String) -> String { table[key] ?? key }

    /// The text of \`key\`, or nil when the table has no such key: a resource pack may only replace what is here.
    ${access}func lookup(_ key: String) -> String? { table[key] }

    /// This table with the texts of \`entries\`; unknown keys are ignored. \`entries\` must pass the kit overlay rules first.
    ${access}func applying(_ entries: [String: String]) -> ${cls} {
        let known = entries.filter { table[$0.key] != nil }
        guard !known.isEmpty else { return self }
        return ${cls}(
            localeTag: localeTag,
            table: table.merging(known) { $1 },
            overrides: overrides.merging(known) { $1 }
        )
    }

    ${access}static func == (lhs: ${cls}, rhs: ${cls}) -> Bool {
        lhs.localeTag == rhs.localeTag && lhs.overrides == rhs.overrides
    }

    private func text(_ key: String) -> String { table[key] ?? key }

    private func format(_ key: String, _ args: [(String, Any)]) -> String {
        args.reduce(text(key)) { $0.replacingOccurrences(of: "{\\($1.0)}", with: String(describing: $1.1)) }
    }

${accessors.join("\n\n")}
}

private struct ${cls}Key: EnvironmentKey {
    static let defaultValue = ${cls}.zhCN
}

${access}extension EnvironmentValues {
    /// The current language's \`${cls}\`; the root switches it with the language preference, next to \`.flareStrings(_:)\`.
    var ${envVar}: ${cls} {
        get { self[${cls}Key.self] }
        set { self[${cls}Key.self] = newValue }
    }
}

${table(`${prefix}ZhCN`, (e) => e.zh)}

${table(`${prefix}EnUS`, (e) => e.en)}
`;
}

export function emitTs(entries, { zhName, enName, treeType, header, source }) {
  const nest = (pick) => {
    const tree = {};
    for (const e of entries) {
      const parts = e.key.split(".");
      let node = tree;
      for (const part of parts.slice(0, -1)) node = node[part] ??= {};
      node[parts.at(-1)] = pick(e);
    }
    return JSON.stringify({ app: tree }, null, 2);
  };
  return `// ${header}
// Source of truth: ${source}
${treeType}

export const ${zhName}: FlareMessageTree = ${nest((e) => e.zh)};

export const ${enName}: FlareMessageTree = ${nest((e) => e.en)};
`;
}

/** Writes or checks each `{ file, output }`; returns how many were stale. */
export function writeTargets(targets, { check, base }) {
  let stale = 0;
  for (const { label, file, output, count } of targets) {
    const rel = relative(base, file);
    const current = existsSync(file) ? readFileSync(file, "utf8") : null;
    if (current === output) console.log(`${label}: up to date (${count} keys)`);
    else if (check) {
      stale++;
      console.error(`${label}: ${rel} is ${current === null ? "missing" : "stale"}`);
    } else {
      writeFileSync(file, output);
      console.log(`${label}: wrote ${rel} (${count} keys)`);
    }
  }
  return stale;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const header = "GENERATED by strings/build-app.mjs — do not edit.";
  const source = "strings/app/*.json";
  const summary = "The IM app copy every reference app shares. The kit's component copy stays in `FlareStrings`.";
  let entries;
  try {
    entries = entriesOf(mergeTables(kitAppTableFiles()));
    const nativeKeys = readTable(join(here, "app/native.json"));
    // Every key checked together above; each Vue module holds one table's keys.
    for (const e of entries) e.native = e.key in nativeKeys;
  } catch (error) {
    if (!(error instanceof AppStringsError)) throw error;
    console.error(`build-app: ${error.message}`);
    process.exit(1);
  }
  const names = { cls: "FlareAppStrings", header, source, summary };
  const vue = { header, treeType: 'import type { FlareMessageTree } from "./messages";' };
  const common = entries.filter((e) => !e.native);
  const native = entries.filter((e) => e.native);
  const targets = [
    ["flutter", "packages/flutter-im-ui/lib/src/tokens/flare_app_strings.dart", emitDart(entries, { ...names, scope: "FlareAppStringsScope" })],
    ["android", "packages/android-im-ui/src/main/kotlin/com/flare/im/ui/FlareAppStrings.kt", emitKotlin(entries, { ...names, pkg: "com.flare.im.ui", local: "LocalFlareAppStrings" })],
    ["ios", "packages/ios-im-ui/Sources/FlareIMUI/Tokens/FlareAppStrings.swift", emitSwift(entries, { ...names, envVar: "flareAppStrings", access: "public " })],
    ["vue", "packages/vue-im-ui/src/shared/i18n/app-messages.generated.ts", emitTs(common, { ...vue, source: "strings/app/common.json", zhName: "flareAppMessagesZhCN", enName: "flareAppMessagesEnUS" }), common.length],
    ["vue native", "packages/vue-im-ui/src/shared/i18n/app-native-messages.generated.ts", emitTs(native, { ...vue, source: "strings/app/native.json", zhName: "flareAppNativeMessagesZhCN", enName: "flareAppNativeMessagesEnUS" }), native.length],
  ].map(([label, path, output, count = entries.length]) => ({ label, file: join(root, path), output, count }));
  const stale = writeTargets(targets, { check: process.argv.includes("--check"), base: root });
  if (stale) console.error("build-app: run `node strings/build-app.mjs`");
  process.exit(stale ? 1 : 0);
}
