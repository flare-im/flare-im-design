#!/usr/bin/env node
// Validates the L2 component contract: completeness + that the reference
// symbols actually exist in the realised packages (anti-drift, like sdk-spec's
// two-way coverage). Vue = flare-im-design/packages/vue-im-ui; Flutter = packages/flutter-im-ui.
// Run: node validate.mjs
import { readFileSync, existsSync, readdirSync, statSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { execSync } from "node:child_process";
import { PLATFORMS, vueExportMap, loadSurface, compareComponent } from "./signatures.mjs";
import { platformContractIssues } from "./platform-contracts.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const spec = JSON.parse(readFileSync(join(here, "components.json"), "utf8"));
const vueRoot = join(here, "../packages/vue-im-ui/src");
const flutterRoot = join(here, "../packages/flutter-im-ui/lib");
// Flutter components that carry native code live in workspace packages beside the kit (the plugin web bundle host).
const flutterRoots = [flutterRoot, join(here, "../packages/flutter-im-ui/packages/flare_plugin_bundle_host/flare_plugin_bundle_host/lib")];
const iosRoot = join(here, "../packages/ios-im-ui/Sources");
const composeRoot = join(here, "../packages/android-im-ui/src/main");

const errors = [];
const coverage = {}; // platform -> 未实现的组件名列表
const platforms = ["vue", "flutter", "ios", "compose"];
const vueExports = vueExportMap(vueRoot);
const signatureRoots = { vueExports, flutter: flutterRoots, ios: iosRoot, compose: composeRoot };

// ── Vue 事件面提取 ────────────────────────────────────────────────────────
// 契约里的 events 曾经声明过实现里根本不存在的事件（MessageActionSheet 声明
// 10 个、实际只有一个 build(op)；ConversationList 声明 3 个、实际是纯插槽容器
// 一个都没有）。照契约接线的人不会报错，只会静默收不到回调 —— 比红着的校验器
// 危险得多。所以把「声明的事件必须在 Vue 参考实现里找得到」做成门禁。
// 事件名在模板里可以是 kebab-case（toggle-panel ↔ togglePanel），两种都算同一个。
const normEvent = (n) => String(n).replace(/-([a-zA-Z])/g, (_, c) => c.toUpperCase());

/** 返回一个 .vue 文件真实声明的事件名集合（未归一化）。 */
function vueEmitSurface(src) {
  const names = new Set();
  // defineModel() 等价于声明 update:modelValue；具名 model 声明 update:<name>。
  for (const m of src.matchAll(/defineModel\s*(?:<[^<>]*>)?\s*\(\s*(?:["'`]([^"'`]+)["'`])?/g))
    names.add(m[1] ? `update:${m[1]}` : "update:modelValue");
  let i = 0;
  while ((i = src.indexOf("defineEmits", i)) !== -1) {
    i += "defineEmits".length;
    while (i < src.length && /\s/.test(src[i])) i++;
    let block = "";
    if (src[i] === "<") {
      // 类型字面量形式，可能横跨多行；注意 `) => void` 里的 ">" 不是闭合括号。
      let depth = 0;
      for (let j = i; j < src.length; j++) {
        if (src[j] === "<") depth++;
        else if (src[j] === ">") {
          if (src[j - 1] === "=") continue;
          if (--depth === 0) { block = src.slice(i + 1, j); i = j; break; }
        }
      }
    } else if (src[i] === "(") {
      // 运行时形式：defineEmits(["a", "b"]) / defineEmits({ a: null })
      let depth = 0;
      for (let j = i; j < src.length; j++) {
        if (src[j] === "(") depth++;
        else if (src[j] === ")") { if (--depth === 0) { block = src.slice(i + 1, j); i = j; break; } }
      }
    }
    if (!block) continue;
    // 调用签名写法：(e: "x", …): void —— 形参名不一定叫 e。
    for (const m of block.matchAll(/\(\s*[A-Za-z_$][\w$]*\s*:\s*["'`]([^"'`]+)["'`]/g)) names.add(m[1]);
    // 具名元组写法：x: [payload] / "x": [payload]
    for (const m of block.matchAll(
      /(?:^|[;,{\n])\s*(?:["'`]([^"'`]+)["'`]|([A-Za-z_$][\w$-]*))\s*:\s*\[/g,
    )) names.add(m[1] ?? m[2]);
    // 数组字面量写法：["a", "b"]
    if (/^\s*\[/.test(block)) for (const m of block.matchAll(/["'`]([^"'`]+)["'`]/g)) names.add(m[1]);
  }
  return names;
}

for (const c of spec.components) {
  const where = `component "${c.name}"`;
  // "planned" components are contract-only: their four-platform symbols need not
  // exist yet (they're being built out). Contract completeness is still enforced.
  const planned = c.status === "planned";
  if (!c.category) errors.push(`${where}: missing category`);
  // summary/dataSource are bilingual objects — both languages required
  for (const f of ["summary", "dataSource"]) {
    const v = c[f];
    if (!v || typeof v !== "object" || !v.en || !v.zh)
      errors.push(`${where}: ${f} must be bilingual { en, zh }`);
  }
  if (c.notes !== undefined && (!c.notes?.en || !c.notes?.zh))
    errors.push(`${where}: notes must be bilingual { en, zh }`);
  // props must be an array; it may be empty only for a component that takes no parameters on any platform
  // (checked against the signatures below). states/events optional (display-only components have none).
  if (!Array.isArray(c.props)) errors.push(`${where}: props must be an array`);
  for (const f of ["states", "events"])
    if (c[f] !== undefined && !Array.isArray(c[f])) errors.push(`${where}: ${f} must be an array`);
  // 平台覆盖分两类，性质完全不同，不能混为一谈：
  //   ① 声明了但字段残缺 → **契约撒谎**，是错误
  //   ② 整个平台缺失     → 该端尚未实现，是已知状态，计入覆盖率而非报错
  // 混在一起会让校验器长期红着，红久了就没人看了 —— 那才是真正的失效。
  const bindings = platformContractIssues(c, platforms);
  for (const issue of bindings.errors) errors.push(`${where}: ${issue}`);
  for (const p of bindings.missing) (coverage[p] ??= []).push(c.name);
  for (const pr of c.props ?? []) {
    if (!pr.name || !pr.type) errors.push(`${where}: prop missing name/type: ${JSON.stringify(pr)}`);
    else if (!pr.description?.en || !pr.description?.zh)
      errors.push(`${where}: prop "${pr.name}" missing bilingual description { en, zh }`);
    if (pr.name && !/^[a-z][A-Za-z0-9]*$/.test(pr.name))
      errors.push(`${where}: prop "${pr.name}" must be camelCase (v-model belongs in the "model" field)`);
    if (pr.platforms && pr.platforms.some((p) => !platforms.includes(p)))
      errors.push(`${where}: prop "${pr.name}" has unknown platforms ${JSON.stringify(pr.platforms)}`);
  }
  // 事件名：契约层统一 camelCase（Vue 模板按 kebab 派生、原生按 on+Pascal 派生）
  for (const e of c.events ?? []) {
    if (!/^(update:)?[a-z][A-Za-z0-9]*$/.test(String(e)))
      errors.push(`${where}: event "${e}" must be camelCase in the contract (implementations derive kebab / onXxx)`);
  }
  if (c.model && (!c.model.prop || !c.model.event))
    errors.push(`${where}: model must be { prop, event }`);

  // anti-drift: the Vue reference symbol must exist as a component file
  // 契约的 vue symbol 必须是 components/index.ts 的导出名——宿主照文档 import 的就是它，
  // 写成文件名（MessageBubble）而不是导出名（FlareMessageBubble）会直接编译失败。
  const sym = c.platforms?.vue?.symbol;
  if (sym && !planned) {
    const files = vueExports[sym] && existsSync(vueExports[sym]) ? [vueExports[sym]] : [];
    if (!files.length) errors.push(`${where}: Vue symbol ${sym} is not exported from packages/vue-im-ui/src/components/index.ts`);
    else {
      // 事件与 props 的实现一致性由下方「四端签名」段统一校验（含平台范围与别名）。
    }
  }

  // anti-drift: the Flutter symbol must exist as a Dart class in packages/flutter-im-ui
  const fsym = c.platforms?.flutter?.symbol;
  if (fsym && !planned) {
    let found = false;
    try {
      const out = execSync(
        `grep -rlE "class ${fsym}\\b" ${flutterRoots.map((r) => `"${r}"`).join(" ")} --include=*.dart`,
        { encoding: "utf8" },
      );
      found = out.trim().length > 0;
    } catch { /* grep found nothing → non-zero exit */ }
    if (!found) errors.push(`${where}: Flutter symbol class ${fsym} not found in packages/flutter-im-ui`);
  }

  // anti-drift: the iOS symbol must exist as a SwiftUI struct in packages/ios-im-ui
  const isym = c.platforms?.ios?.symbol;
  if (isym && !planned) {
    let found = false;
    try {
      const out = execSync(
        `grep -rlE "(struct|enum) ${isym}\\b" "${iosRoot}" --include=*.swift`,
        { encoding: "utf8" },
      );
      found = out.trim().length > 0;
    } catch { /* none */ }
    if (!found) errors.push(`${where}: iOS symbol ${isym} not found in packages/ios-im-ui`);
  }

  // anti-drift: the Compose symbol must exist as a @Composable fun in compose-im-ui
  const csym = c.platforms?.compose?.symbol;
  if (csym && !planned) {
    let found = false;
    try {
      const out = execSync(
        `grep -rlE "fun ${csym}\\b" "${composeRoot}" --include=*.kt`,
        { encoding: "utf8" },
      );
      found = out.trim().length > 0;
    } catch { /* none */ }
    if (!found) errors.push(`${where}: Compose symbol fun ${csym} not found in compose-im-ui`);
  }
}

// Message lifecycle is a cross-platform semantic contract, not another visual
// status enum. Exact dimensions are pinned so future edits cannot silently
// collapse transfer, send, delivery, read, mutation, or ephemeral state.
{
  const expected = {
    transfer: ["idle", "queued", "transferring", "paused", "completed", "failed", "cancelled"],
    send: ["draft", "sending", "sent", "failed"],
    delivery: ["serverAccepted", "delivered", "partiallyDelivered"],
    read: ["unread", "partiallyRead", "read"],
    mutation: ["normal", "edited", "recalled", "deleted"],
    ephemeral: ["none", "readOnce", "burnAfterRead", "expired"],
  };
  const actual = spec.messageLifecycle?.dimensions;
  if (!actual) errors.push("messageLifecycle.dimensions is required");
  for (const [dimension, values] of Object.entries(expected)) {
    if (JSON.stringify(actual?.[dimension]) !== JSON.stringify(values))
      errors.push(`messageLifecycle.${dimension} must be ${JSON.stringify(values)}`);
  }
  const lifecycleSources = [
    "packages/vue-im-ui/src/shared/contracts/message-lifecycle.ts",
    "packages/flutter-im-ui/lib/src/models/message_lifecycle.dart",
    "packages/android-im-ui/src/main/kotlin/com/flare/im/ui/MessageLifecycle.kt",
    "packages/ios-im-ui/Sources/FlareIMUI/Models/MessageLifecycle.swift",
  ];
  for (const rel of lifecycleSources)
    if (!existsSync(join(here, "..", rel))) errors.push(`message lifecycle implementation missing: ${rel}`);
}

// Host-level layout is distinct from conversation responsiveness. Pin the
// region and breakpoint namespaces so generic md/lg aliases cannot become the
// long-term contract again.
{
  const expectedRegions = ["navigation", "primaryPane", "contentPane", "detailPane", "overlayHost", "commandHost"];
  if (JSON.stringify(spec.desktopShell?.regions) !== JSON.stringify(expectedRegions))
    errors.push(`desktopShell.regions must be ${JSON.stringify(expectedRegions)}`);
  const requiredLayouts = ["AppLayout", "MobileAppShell", "DesktopAppShell"];
  for (const name of requiredLayouts)
    if (!spec.components.some((component) => component.name === name)) errors.push(`desktop shell component missing: ${name}`);
  const tokenSource = JSON.parse(readFileSync(join(here, "../tokens/tokens.json"), "utf8"));
  const expectedBreakpoints = {
    appShellCompact: "900px",
    appShellExpanded: "1500px",
  };
  for (const [name, value] of Object.entries(expectedBreakpoints))
    if (tokenSource.breakpoints?.[name] !== value) errors.push(`breakpoint token ${name} must be ${value}`);
  // How many panes fit is one content rule (spec/application-layout-vectors.json `panes`, FR-110), not a
  // width: a breakpoint or a size for it is a second answer to the same question, which is how 720 and 752
  // came to disagree. The pane columns have one name each (primaryPane*, detailPane*).
  const paneThresholds = [
    ...Object.keys(tokenSource.breakpoints ?? {}).filter((name) => /pane/i.test(name)),
    ...Object.keys(tokenSource.sizes?.layout ?? {}).filter((name) => /(dual|triple)Pane/i.test(name)),
  ];
  for (const name of paneThresholds) errors.push(`token ${name}: pane counts come from the pane rule, not a threshold token`);
  for (const name of Object.keys(tokenSource.sizes?.layout ?? {}).filter((name) => /Panel$/.test(name)))
    errors.push(`layout token ${name}: a pane column is primaryPane* or detailPane*, one name per column`);
  if (JSON.stringify(Object.keys(spec.desktopShell?.breakpoints ?? {})) !== JSON.stringify(["appShell"]))
    errors.push("desktopShell.breakpoints must name only the appShell namespace: pane counts come from the pane rule");
}

// ── 四端签名 vs 契约（棘轮）──────────────────────────────────────────────
// Accessibility contract completeness is ratcheted independently from public
// API signatures. Components with events are interactive by definition.
{
  const required = spec.accessibilityContract?.requiredFields ?? [];
  const missing = [];
  for (const c of spec.components) {
    if (!(c.events ?? []).length) continue;
    for (const field of required) {
      const value = c.accessibility?.[field];
      if (value === undefined || value === null || value === "" || (Array.isArray(value) && value.length === 0))
        missing.push(`${c.name}.${field}`);
    }
    const target = c.accessibility?.touchTarget;
    if ((target?.minWidth ?? 0) < 48 || (target?.minHeight ?? 0) < 48)
      missing.push(`${c.name}.touchTarget<48`);
  }
  const baselinePath = join(here, "accessibility-baseline.json");
  const baseline = existsSync(baselinePath)
    ? JSON.parse(readFileSync(baselinePath, "utf8")).missing ?? []
    : [];
  for (const item of missing)
    if (!baseline.includes(item)) errors.push(`accessibility contract missing: ${item}`);
  for (const item of baseline)
    if (!missing.includes(item)) errors.push(`accessibility-baseline.json is stale: ${item}`);
}

// ── 枚举成员四端等值 ────────────────────────────────────────────────────
// 上面那一关比的是 prop 的**名字**在不在实现签名里,不看类型。于是 Vue 给
// FlareButtonVariant 加了第六个成员 quiet、三端原生只有五个,契约还写着
// platforms: "all" —— 这种分裂对签名关完全隐形,只能靠人肉发现。
// 这里把「枚举型的 prop」补上:两端以上把它声明成枚举,就要求四端成员集合相等
// (大小写归一;数据模型类的 Flare* 自然落不进来,因为它们不是枚举)。
{
  const ENUM_ROOTS = {
    vue: { dir: "../packages/vue-im-ui/src", ext: [".ts"] },
    ios: { dir: "../packages/ios-im-ui/Sources", ext: [".swift"] },
    compose: { dir: "../packages/android-im-ui/src/main", ext: [".kt"] },
    flutter: { dir: "../packages/flutter-im-ui/lib", ext: [".dart"] },
  };
  // 登记在案的例外:不是漂移,是 web 侧真实多出来的能力。
  const ENUM_EXCEPTIONS = {
    FlareBrandTheme: "vue 的是 `FlareThemeName | FlareCustomTheme`,额外接一个自定义主题对象;原生三端只收内置那六个",
    FlareButtonVariant: "vue 先落地 warning(控制台的警示动作);原生三端还没有这一档,差异写在 Button 的 notes 里",
    FlareRedPacketField: "vue 的 errorField 是 `FlareRedPacketField | \"form\"`;原生三端没有联合类型,把 form 并进枚举(focusField 收到 form 不移焦点)",
  };
  const walkFiles = (dir, ext) => {
    const out = [];
    if (!existsSync(dir)) return out;
    for (const n of readdirSync(dir)) {
      const p = join(dir, n);
      if (statSync(p).isDirectory()) {
        if (/(^|\/)(build|\.build|\.gradle|node_modules|dist)$/.test(p)) continue;
        out.push(...walkFiles(p, ext));
      } else if (ext.some((e) => p.endsWith(e))) out.push(p);
    }
    return out;
  };
  const sources = Object.fromEntries(Object.entries(ENUM_ROOTS)
    .map(([p, c]) => [p, walkFiles(join(here, c.dir), c.ext).map((f) => readFileSync(f, "utf8"))]));
  // The entries of a Kotlin / Dart enum body: doc comments dropped (KDoc on an entry is not a member) and
  // everything after the `;` that ends the entry list (an enum with a constructor has members after it) cut off.
  const enumEntries = (body) => body
    .replace(/\/\*[\s\S]*?\*\//g, "")
    .replace(/\/\/[^\n]*/g, "")
    .split(";")[0]
    .split(",")
    .map((s) => s.trim());
  const parsers = {
    vue: (text, name) => {
      const m = text.match(new RegExp(`export type ${name}\\s*=\\s*([^;]+);`));
      if (!m || !/["']/.test(m[1])) return null;
      return [...m[1].matchAll(/["']([\w-]+)["']/g)].map((x) => x[1].toLowerCase());
    },
    ios: (text, name) => {
      const m = text.match(new RegExp(`enum ${name}\\b[^{]*\\{([\\s\\S]*?)\\n?\\}`));
      if (!m) return null;
      const cases = [...m[1].matchAll(/\bcase\s+([A-Za-z_][\w]*(?:\s*,\s*[A-Za-z_][\w]*)*)/g)]
        .flatMap((x) => x[1].split(",").map((s) => s.trim().toLowerCase()));
      return cases.length ? cases : null;
    },
    compose: (text, name) => {
      const m = text.match(new RegExp(`enum class ${name}\\b[^{]*\\{([^}]*)\\}`));
      if (!m) return null;
      const v = enumEntries(m[1]).map((s) => s.split(/[({\s]/)[0]).filter(Boolean);
      return v.length ? v.map((s) => s.toLowerCase()) : null;
    },
    flutter: (text, name) => {
      const m = text.match(new RegExp(`enum ${name}\\b[^{]*\\{([^}]*)\\}`));
      if (!m) return null;
      const v = enumEntries(m[1]).map((s) => s.split(/[({\s;]/)[0]).filter(Boolean);
      return v.length ? v.map((s) => s.toLowerCase()) : null;
    },
  };
  const membersOf = (platform, name) => {
    for (const candidate of name.startsWith("Flare") ? [name, name.slice(5)] : [name, `Flare${name}`])
      for (const text of sources[platform]) {
        const found = parsers[platform](text, candidate);
        if (found) return found;
      }
    return null;
  };
  const typeNames = new Set();
  for (const c of spec.components) {
    if (c.status === "planned") continue;
    for (const p of c.props ?? []) if (/^Flare[A-Za-z]+$/.test(p.type ?? "")) typeNames.add(p.type);
  }
  for (const name of [...typeNames].sort()) {
    if (ENUM_EXCEPTIONS[name]) continue;
    const got = Object.fromEntries(Object.keys(ENUM_ROOTS).map((p) => [p, membersOf(p, name)]));
    const declaring = Object.entries(got).filter(([, v]) => v);
    if (declaring.length < 2) continue;
    const absent = Object.entries(got).filter(([, v]) => !v).map(([p]) => p);
    if (absent.length) {
      errors.push(`enum "${name}": ${declaring.map(([p]) => p).join("/")} declare it as an enum but ${absent.join("/")} do not — one contract, four implementations`);
      continue;
    }
    const sets = Object.fromEntries(declaring.map(([p, v]) => [p, [...new Set(v)].sort()]));
    const ref = sets.vue ?? Object.values(sets)[0];
    for (const [p, v] of Object.entries(sets)) {
      const extra = v.filter((x) => !ref.includes(x));
      const missing = ref.filter((x) => !v.includes(x));
      if (extra.length) errors.push(`enum "${name}" [${p}]: member(s) ${extra.join(", ")} that vue does not have`);
      if (missing.length) errors.push(`enum "${name}" [${p}]: missing member(s) ${missing.join(", ")} that vue declares`);
    }
  }

  // ── 输入栏「+」面板与工具条：一份契约，四份实现 ──────────────────────
  // 签名关只比组件 props 的名字。composerActions 的内置默认集（id、顺序、图标）、
  // FlareComposerActionKind 的成员、capabilities 上的 availableToolIds 都落在数据
  // 类型和默认集里，签名关看不见：某一端还停在旧默认集（位置、联系人）或者少了
  // 工具名单，契约照样是绿的。这里逐端读出来与 composerActions 比对。
  {
    const composer = spec.composerActions ?? {};
    const read = (rel) => {
      const path = join(here, "..", rel);
      return existsSync(path) ? readFileSync(path, "utf8") : null;
    };
    const vueIcons = read("packages/vue-im-ui/src/shared/icons.ts") ?? "";
    const registry = new Set([...vueIcons.slice(vueIcons.indexOf("export const flareIcons")).matchAll(/^\s*["']?([a-z][a-z0-9-]*)["']?\s*:\s*\w+,?\s*$/gm)].map((m) => m[1]));
    const defaults = composer.defaults ?? [];
    for (const id of defaults) if (!composer.ids?.includes(id)) errors.push(`composerActions.defaults: "${id}" is not in composerActions.ids`);
    if (Object.keys(composer.defaultIcons ?? {}).join() !== defaults.join()) errors.push("composerActions.defaultIcons must name the defaults, in their order");
    if (Object.keys(composer.defaultLabels ?? {}).join() !== defaults.join()) errors.push("composerActions.defaultLabels must name the defaults, in their order");
    for (const icon of [...Object.values(composer.defaultIcons ?? {}), composer.pluginFallbackIcon]) {
      if (!registry.has(icon)) errors.push(`composerActions: icon "${icon}" is not a registry name (packages/vue-im-ui/src/shared/icons.ts)`);
    }
    // 原生三端的文案字段来自 strings/kit-native.json：每个内置 id 的字段要在三个 kit 里都声明。
    const nativeStrings = JSON.parse(read("strings/kit-native.json") ?? "{}").fields ?? {};
    // Flutter 有自己的字段名时记在 `flutter`（语音：composerVoice 在 Flutter 是「按住 说话」）。
    const kits = { flutter: "flutter", ios: "ios", compose: "android" };
    for (const [id, label] of Object.entries(composer.defaultLabels ?? {})) {
      for (const [platform, kit] of Object.entries(kits)) {
        const field = label[platform] ?? label.native;
        const entry = nativeStrings[field];
        if (!entry) errors.push(`composerActions.defaultLabels.${id}: strings/kit-native.json has no field "${field}" (${platform})`);
        else if (!entry.kits?.includes(kit)) errors.push(`composerActions.defaultLabels.${id}: "${field}" is not declared by ${platform} (strings/kit-native.json kits)`);
      }
    }

    // 默认集：每端一段源码，读出 (id, icon) 对，比顺序与图标。
    const DEFAULT_SETS = {
      vue: {
        file: "packages/vue-im-ui/src/shared/contracts/composer.ts",
        pairs(text) {
          const ids = text.match(/FLARE_DEFAULT_COMPOSER_ACTION_IDS[^=]*=\s*\[([^\]]*)\]/);
          const icons = text.match(/FLARE_COMPOSER_ACTION_ICONS[^=]*=\s*\{([^}]*)\}/);
          if (!ids || !icons) return null;
          const iconOf = new Map([...icons[1].matchAll(/(\w+):\s*["']([\w-]+)["']/g)].map((m) => [m[1], m[2]]));
          return [...ids[1].matchAll(/["'](\w+)["']/g)].map((m) => [m[1], iconOf.get(m[1])]);
        },
      },
      flutter: { file: "packages/flutter-im-ui/lib/src/components/composer/flare_composer_action_panel.dart", anchor: /static const List<FlareComposerAction> defaultActions\s*=\s*\[/ },
      ios: { file: "packages/ios-im-ui/Sources/FlareIMUI/Components/ComposerParts.swift", anchor: /static func actions\(for strings: FlareStrings\)[^{]*\{/ },
      compose: { file: "packages/android-im-ui/src/main/kotlin/com/flare/im/ui/ComposerActions.kt", anchor: /fun defaultComposerActions\([^)]*\)[^=]*=\s*listOf\(/ },
    };
    /** The (id, icon) pairs of the constructor calls in the bracket block the anchor opens. */
    const constructorPairs = (text, anchor) => {
      const m = anchor.exec(text);
      if (!m) return null;
      const open = text[m.index + m[0].length - 1];
      const close = { "[": "]", "{": "}", "(": ")" }[open];
      let depth = 0;
      let end = m.index + m[0].length - 1;
      for (; end < text.length; end += 1) {
        if (text[end] === open) depth += 1;
        else if (text[end] === close && --depth === 0) break;
      }
      const body = text.slice(m.index + m[0].length, end);
      const named = [...body.matchAll(/\bid\s*[:=]\s*["'](\w+)["'][^)]*?\bicon\s*[:=]\s*["']([\w-]+)["']/g)].map((x) => [x[1], x[2]]);
      if (named.length) return named;
      return [...body.matchAll(/FlareComposerAction\(\s*["'](\w+)["']\s*,\s*[^,]+?,\s*["']([\w-]+)["']/g)].map((x) => [x[1], x[2]]);
    };
    const expected = defaults.map((id) => `${id}:${composer.defaultIcons?.[id]}`).join(", ");
    for (const [platform, site] of Object.entries(DEFAULT_SETS)) {
      const text = read(site.file);
      const pairs = text === null ? null : site.pairs ? site.pairs(text) : constructorPairs(text, site.anchor);
      if (!pairs?.length) { errors.push(`composerActions [${platform}]: cannot read the default action set in ${site.file}`); continue; }
      const got = pairs.map(([id, icon]) => `${id}:${icon}`).join(", ");
      if (got !== expected) errors.push(`composerActions [${platform}]: default set is ${got}; the contract is ${expected}`);
    }

    // 「+」项的来源：feature / plugin，四端同一个枚举。
    const kinds = Object.fromEntries(Object.keys(ENUM_ROOTS).map((p) => [p, membersOf(p, "FlareComposerActionKind")]));
    const wantKinds = [...(composer.kinds ?? [])].map((k) => k.toLowerCase()).sort().join();
    for (const [platform, members] of Object.entries(kinds)) {
      if (!members) errors.push(`composerActions [${platform}]: no FlareComposerActionKind enum (${composer.kinds?.join(" | ")})`);
      else if ([...new Set(members)].sort().join() !== wantKinds) errors.push(`composerActions [${platform}]: FlareComposerActionKind is ${members.join(", ")}; the contract is ${composer.kinds?.join(", ")}`);
    }

    // 工具条工具名单：每端的 FlareComposerCapabilities 都要带 availableToolIds（SwiftUI 写作 IDs）。
    for (const platform of Object.keys(ENUM_ROOTS)) {
      const text = sources[platform].find((source) => /\b(?:interface|class|struct)\s+FlareComposerCapabilities\b/.test(source));
      if (!text) { errors.push(`composerActions [${platform}]: no FlareComposerCapabilities type`); continue; }
      const at = text.search(/\b(?:interface|class|struct)\s+FlareComposerCapabilities\b/);
      if (!/\bavailableToolI[dD]s\b/.test(text.slice(at, at + 2000))) errors.push(`composerActions [${platform}]: FlareComposerCapabilities has no availableToolIds (toolIds ${composer.toolIds?.join(", ")})`);
    }
  }
}

// 每个组件每个端：契约声明的 props/事件必须能在实现签名里找到（允许 lexicon /
// eventAliases / platformAliases 登记的平台惯用名），实现里的 onXxx 回调也必须在
// 契约里。历史差异记在 signature-baseline.json；这里只允许差异集合缩小：
//   · 出现基线里没有的差异 → 错（契约或实现漂移了）
//   · 基线里的差异已经消失 → 也错，提示重生成基线（否则基线自己会腐烂）
//   · 基线里的差异没有在组件 signatureDifferences 里登记 → 错（不能把差异偷偷塞进 baseline）
{
  const baselinePath = join(here, "signature-baseline.json");
  const baseline = existsSync(baselinePath) ? JSON.parse(readFileSync(baselinePath, "utf8")) : {};
  const registeredBaseline = (componentName, platform, kind, value) => {
    const comp = spec.components.find((c) => c.name === componentName);
    return !!comp?.signatureDifferences?.[platform]?.[kind]?.includes(value);
  };
  const current = {};
  for (const c of spec.components) {
    if (c.status === "planned") continue;
    for (const p of PLATFORMS) {
      if (!c.platforms?.[p]) continue;
      const surface = loadSurface(signatureRoots, c, p);
      if (!surface) continue; // 符号缺失已在上面报错
      const d = compareComponent(spec, c, p, surface);
      const params = [...surface.props].filter((n) => n !== "modifier" && !surface.events.has(n));
      if (Array.isArray(c.props) && c.props.length === 0 && params.length)
        errors.push(`component "${c.name}" [${p}]: declares no props but ${c.platforms[p].symbol} takes ${params.join(", ")} (declare them)`);
      const items = [
        ...d.missingProps.map((x) => `prop "${x}" declared but not implemented`),
        ...d.missingEvents.map((x) => `event "${x}" declared but not implemented`),
        ...d.extraEvents.map((x) => `callback "${x}" implemented but not in the contract`),
      ];
      if (items.length) (current[c.name] ??= {})[p] = { missingProps: d.missingProps, missingEvents: d.missingEvents, extraEvents: d.extraEvents };
      const base = baseline[c.name]?.[p] ?? { missingProps: [], missingEvents: [], extraEvents: [] };
      for (const k of ["missingProps", "missingEvents", "extraEvents"])
        for (const x of base[k] ?? []) if (!registeredBaseline(c.name, p, k, x)) errors.push(`signature-baseline.json has unregistered diff: "${c.name}" [${p}] ${k} "${x}" must be recorded in components.json signatureDifferences before it can be tolerated`);
      for (const x of d.missingProps) if (!base.missingProps?.includes(x)) errors.push(`component "${c.name}" [${p}]: prop "${x}" is declared in the contract but the ${c.platforms[p].symbol} signature has no such parameter (add it, scope the prop with "platforms", or register an alias)`);
      for (const x of d.missingEvents) if (!base.missingEvents?.includes(x)) errors.push(`component "${c.name}" [${p}]: event "${x}" is declared in the contract but ${c.platforms[p].symbol} has no matching callback`);
      for (const x of d.extraEvents) if (!base.extraEvents?.includes(x)) errors.push(`component "${c.name}" [${p}]: ${c.platforms[p].symbol} exposes callback "${x}" that the contract does not declare`);
      // 基线腐烂检测
      for (const k of ["missingProps", "missingEvents", "extraEvents"])
        for (const x of base[k] ?? []) if (!d[k].includes(x)) errors.push(`signature-baseline.json is stale: "${c.name}" [${p}] ${k} "${x}" no longer differs — run \`node spec/signature-report.mjs --baseline\` to shrink the baseline`);
    }
  }
  for (const name of Object.keys(baseline)) {
    if (name.startsWith("_")) continue;
    if (!spec.components.some((c) => c.name === name)) errors.push(`signature-baseline.json lists unknown component "${name}"`);
  }
}

// Public counts must come from the generated catalog, never hand-written page
// strings that drift when the contract grows.
{
  const total = spec.components.length;
  const cats = new Set(spec.components.map((c) => c.category)).size;
  for (const rel of ["website/index.md", "website/en/index.md"]) {
    const p = join(here, "..", rel);
    if (!existsSync(p)) continue;
    const text = readFileSync(p, "utf8");
    if (!text.includes("<CatalogSummary />")) errors.push(`${rel}: catalog summary must be generated from spec/component-catalog.json`);
  }
  const catalogPath = join(here, "component-catalog.json");
  if (existsSync(catalogPath)) {
    const catalog = JSON.parse(readFileSync(catalogPath, "utf8"));
    if (catalog.counts?.total !== total) errors.push(`component-catalog.json total is stale: ${catalog.counts?.total} != ${total}`);
    const catalogCats = new Set(catalog.components?.map((c) => c.category)).size;
    if (catalogCats !== cats) errors.push(`component-catalog.json categories are stale: ${catalogCats} != ${cats}`);
  }
}

// The iOS package cannot follow the symlink the other platforms use, so it carries
// a mirror of assets/emoji-sticker. Only the text contracts of that mirror are
// tracked (webp stays out of git) — and they must be tracked: without them a clean
// checkout has no Resources/emoji-sticker, SwiftPM emits no Bundle.module and the
// whole package fails to compile. Hold the mirror byte-identical to the source so
// a manifest edit cannot land on one side only.
{
  const src = join(here, "../assets/emoji-sticker");
  const mirror = join(here, "../packages/ios-im-ui/Sources/FlareIMUI/Resources/emoji-sticker");
  for (const rel of ["manifest.json", "emoji-locales.json", "stickers/classic/manifest.json"]) {
    const a = join(src, rel);
    const b = join(mirror, rel);
    if (!existsSync(b)) {
      errors.push(`packages/ios-im-ui resource mirror missing ${rel} — run packages/ios-im-ui/sync-resources.sh and commit it`);
      continue;
    }
    if (readFileSync(a, "utf8") !== readFileSync(b, "utf8")) {
      errors.push(`packages/ios-im-ui resource mirror ${rel} differs from assets/emoji-sticker — run packages/ios-im-ui/sync-resources.sh`);
    }
  }
}

if (errors.length) {
  console.error(`✗ spec invalid (${errors.length}):`);
  for (const e of errors) console.error("  - " + e);
  process.exit(1);
}
const byCat = {};
for (const c of spec.components) (byCat[c.category] ??= []).push(c);
const stableCount = spec.components.filter((c) => c.status !== "planned").length;
const plannedCount = spec.components.length - stableCount;
console.log(
  `✓ spec valid — ${spec.components.length} components in ${Object.keys(byCat).length} categories (${stableCount} stable · 4-platform symbols verified, ${plannedCount} planned · contract-only):\n`,
);
for (const [cat, list] of Object.entries(byCat)) {
  console.log(`  ${cat}`);
  for (const c of list)
    console.log(
      `    · ${c.name.padEnd(22)} ${String(c.props.length).padStart(2)}p ${String((c.states ?? []).length)}s ${String((c.events ?? []).length)}e  ${c.status === "planned" ? "⋯ planned" : "← " + (c.platforms?.compose?.symbol ?? "vue-only")}`,
    );
}

// ── 平台覆盖率 ────────────────────────────────────────────────────────────
// 「某端尚未实现」是已知状态而非错误，所以作为度量呈现。
// 把它和真错误混在一起会让校验器长期红着，红久了就没人看了。
const total = spec.components.length;
console.log("\n平台覆盖率：");
for (const p of ["vue", "flutter", "ios", "compose"]) {
  const missing = coverage[p] ?? [];
  const done = total - missing.length;
  const pct = ((done / total) * 100).toFixed(1);
  console.log(`  ${p.padEnd(8)} ${String(done).padStart(3)}/${total}  ${pct.padStart(5)}%`);
  if (missing.length && missing.length <= 8) console.log(`           未实现：${missing.join(" · ")}`);
  else if (missing.length) console.log(`           未实现 ${missing.length} 个（前 8：${missing.slice(0, 8).join(" · ")} …）`);
}
