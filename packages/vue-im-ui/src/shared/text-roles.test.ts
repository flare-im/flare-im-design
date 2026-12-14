import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import tokens from "../../../../tokens/tokens.json";

// FR-051: a title, a section header, body text, a caption and a message are named once, in the token
// source, and generated for every kit. Before this, apps reached for SwiftUI fonts, Material text
// styles and TextStyle literals, and no two agreed.

const roles = tokens.sizes.textRole as Record<string, { fontSize: string; lineHeight: string; weight: string }>;
const read = (path: string) => readFileSync(new URL(path, import.meta.url), "utf8");
const kebab = (name: string) => name.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`);
const repo = fileURLToPath(new URL("../../../../", import.meta.url));

describe("text roles", () => {
  it("names the roles a screen needs", () => {
    expect(Object.keys(roles)).toEqual([
      "title", "section", "body", "caption", "message",
      "screenTitleMobile", "screenTitle", "subPageTitleMobile", "stateTitle", "listRowMobile", "listRow", "messageMobile",
    ]);
  });

  it("reaches the web as three custom properties per role", () => {
    const css = read("../../../../tokens/dist/tokens.css");
    for (const [name, role] of Object.entries(roles)) {
      expect(css, name).toContain(`--flare-text-${kebab(name)}-font-size: ${role.fontSize};`);
      expect(css).toContain(`--flare-text-${kebab(name)}-line-height: ${role.lineHeight};`);
      expect(css).toContain(`--flare-text-${kebab(name)}-weight: ${role.weight};`);
    }
  });

  it("reaches all three native kits with the same numbers", () => {
    const dart = read("../../../../packages/flutter-im-ui/lib/src/tokens/flare_tokens.dart");
    const swift = read("../../../../packages/ios-im-ui/Sources/FlareIMUI/Tokens/FlareTokens.swift");
    const kotlin = read("../../../../packages/android-im-ui/src/main/kotlin/com/flare/im/ui/FlareTokens.kt");
    for (const [name, role] of Object.entries(roles)) {
      const size = parseFloat(role.fontSize);
      const height = parseFloat(role.lineHeight);
      const weight = parseInt(role.weight, 10);
      expect(dart, name).toContain(`static const FlareTextRole ${name} = FlareTextRole(fontSize: ${size.toFixed(1)}, lineHeight: ${height}, weight: ${weight});`);
      expect(swift, name).toContain(`public static let ${name} = FlareTextRole(fontSize: ${size}, lineHeight: ${height}, weight: ${weight})`);
      const pascal = name[0].toUpperCase() + name.slice(1);
      expect(kotlin, name).toContain(`val ${pascal} = FlareTextRole(${size}.sp, ${height}f, ${weight})`);
    }
  });
});

/**
 * 上面三条只证明 token **生成到了**每个平台 —— 它们读的全是 build.mjs 的产物,所以无论
 * 组件引用了 500 次还是 0 次,都一样是绿的。这个层曾经就是 0:四端全都生成了 FlareTextRole,
 * 四端的组件一次都没引用过,而每个平台各自手写字号字重,于是「没有两端一致」这句注释
 * 写在测试里,测试本身却看不见它描述的问题。
 *
 * 下面这条改成读**组件源码**:每个角色在每端被引用了多少次,只许涨不许跌。
 */
const PLATFORMS = [
  { name: "vue", dir: "packages/vue-im-ui/src", ext: [".vue", ".css", ".ts"], ref: (r: string) => `--flare-text-${kebab(r)}-`,
    skip: ["/dist/", ".test.", "/theme/"] },
  { name: "ios", dir: "packages/ios-im-ui/Sources", ext: [".swift"], ref: (r: string) => `FlareTextRoles.${r}`,
    skip: ["Tokens/FlareTokens.swift", ".build"] },
  { name: "compose", dir: "packages/android-im-ui/src", ext: [".kt"], ref: (r: string) => `FlareTextRoles.${r[0].toUpperCase()}${r.slice(1)}`,
    skip: ["FlareTokens.kt", "/build/"] },
  { name: "flutter", dir: "packages/flutter-im-ui/lib", ext: [".dart"], ref: (r: string) => `FlareTextRoles.${r}`,
    skip: ["tokens/flare_tokens.dart", "/build/"] },
] as const;

/**
 * 今天的采用率(2026-12-14,五端 UI 对齐第三轮之后)。只许涨不许跌 —— 这张表就是进度本身。
 * 计数是子串匹配:message 也数到 messageMobile。合并到一个 helper 会让数变小,那时把底线跟着降并写明原因。
 */
const ADOPTION_FLOOR: Record<string, Record<string, number>> = {
  title: { vue: 0, ios: 2, compose: 6, flutter: 5 },
  section: { vue: 17, ios: 8, compose: 13, flutter: 6 },
  body: { vue: 30, ios: 17, compose: 8, flutter: 11 },
  // b7c6c8d7 合并两处提交提示到 _submitControls，共用一个 caption。下方单独检查两种呈现。
  caption: { vue: 56, ios: 24, compose: 26, flutter: 27 },
  message: { vue: 7, ios: 4, compose: 2, flutter: 2 },
  messageMobile: { vue: 2, ios: 2, compose: 1, flutter: 1 },
  screenTitle: { vue: 16, ios: 4, compose: 4, flutter: 6 },
  screenTitleMobile: { vue: 7, ios: 1, compose: 2, flutter: 3 },
  subPageTitleMobile: { vue: 7, ios: 4, compose: 5, flutter: 3 },
  stateTitle: { vue: 6, ios: 2, compose: 5, flutter: 4 },
  listRow: { vue: 27, ios: 21, compose: 18, flutter: 7 },
  listRowMobile: { vue: 5, ios: 10, compose: 7, flutter: 3 },
};

function walk(dir: string, ext: readonly string[], skip: readonly string[]): string[] {
  const out: string[] = [];
  const visit = (d: string) => {
    for (const entry of readdirSync(d)) {
      const p = join(d, entry);
      if (skip.some((s) => p.includes(s))) continue;
      if (statSync(p).isDirectory()) visit(p);
      else if (ext.some((e) => p.endsWith(e))) out.push(p);
    }
  };
  visit(dir);
  return out;
}

function countRefs(platform: (typeof PLATFORMS)[number], role: string): number {
  const needle = platform.ref(role);
  let n = 0;
  for (const file of walk(join(repo, platform.dir), platform.ext, platform.skip)) {
    const text = readFileSync(file, "utf8");
    let i = text.indexOf(needle);
    while (i !== -1) { n += 1; i = text.indexOf(needle, i + needle.length); }
  }
  return n;
}

describe("text roles are used, not merely generated", () => {
  it("every declared role is referenced by at least one platform", () => {
    for (const role of Object.keys(roles)) {
      const total = PLATFORMS.reduce((n, p) => n + ADOPTION_FLOOR[role][p.name], 0);
      // 声明一个没人用的角色,就是把这层重新变成死代码。
      expect(total, role).toBeGreaterThan(0);
    }
    // message 是四端共同的那条契约:产品里最常读的文字,四端都必须引用同一个角色。
    for (const p of PLATFORMS) expect(countRefs(p, "message"), `message on ${p.name}`).toBeGreaterThan(0);
  });

  it("shares the captioned submit note between inline and pinned Flutter forms", () => {
    const dir = "../../../../packages/flutter-im-ui/lib/src/components";
    const form = read(`${dir}/flare_plugin_form.dart`);
    const submit = read(`${dir}/flare_plugin_form_submit.dart`);
    expect(form).toContain("_submitControls(strings, colors)");
    expect(submit).toMatch(/final controls = Column\([\s\S]*?flare-plugin-form-submit-note[\s\S]*?FlareTextRoles\.caption\.fontSize/);
    expect(submit).toContain("if (!pinned) return controls");
    expect(submit).toContain("FlarePluginPinnedBar(child: controls)");
  });

  it("adoption never goes backwards", () => {
    for (const role of Object.keys(roles)) {
      for (const p of PLATFORMS) {
        const actual = countRefs(p, role);
        expect(actual, `${role} on ${p.name} (floor ${ADOPTION_FLOOR[role][p.name]})`)
          .toBeGreaterThanOrEqual(ADOPTION_FLOOR[role][p.name]);
      }
    }
  });
});
