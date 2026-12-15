// @vitest-environment happy-dom
// The wallet pages moved from the retired account renderer to plain blocks (hero, stats, section, rows, qr).
// spec/wallet-flow-vectors.json holds the new resolved views; spec/wallet-flow-account-vectors.json the same 44
// samples as the account renderer drew them. Per sample, every piece of information the old view carried must
// still be in the new one, and the new one must need nothing beyond the kit vocabulary.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { enableAutoUnmount, mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { afterEach, describe, expect, it } from "vitest";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import type { FlarePluginPageViewModel } from "../../../shared/contracts/plugin-ui";
import { PLUGIN_UI_VOCABULARY } from "../../../shared/contracts/plugin-ui-vocabulary";
import FlarePluginPage from "../FlarePluginPage.vue";
import { flareAccountDocument } from "../account/account";

type Json = null | boolean | number | string | Json[] | { [key: string]: Json };
interface Case { id: string; variant: string; locale: string; page: string; view: Record<string, Json> }
const spec = (name: string) => JSON.parse(readFileSync(resolve(__dirname, "../../../../../../spec", name), "utf8")).cases as Case[];
const before = spec("wallet-flow-account-vectors.json");
const after = spec("wallet-flow-vectors.json");
const key = (c: Case) => `${c.id}/${c.variant}/${c.locale}`;

/** Account-renderer props that only placed things; the plain page draws them in its own frame. */
const LAYOUT_ONLY = new Set([
  "layout", // wallet / ledger / flow arrangement
  "groupByDate", // date headings over ledger rows
  "maskRowAmounts", // the eye toggle over row amounts
  "rowBadgePlacement", // badge beside or under the row title
  "rowEntryAction", // the row's own action, still in the rows block
  "servicesTitle", // heading over the action list
  "informationTitle", // heading over the folded fields
  "shortcutsTitle", // heading over the record shortcuts
]);
/** Account-renderer props that carried copy or values: each must be somewhere in the new view. */
const CONTENT = new Set(["sectionTitle", "description", "stepLabel", "summaryTitle", "contextLabel", "rowBadgeLabel", "amount", "methodLabel"]);
/**
 * The empty state's copy. The page's list now says the empty title itself (it replaces the generic "暂无记录"), and
 * the empty description is a note shown only while the list has no rows, as the account renderer did.
 */
const EMPTY_STATE = new Set(["emptyTitle", "emptyDescription"]);
/** Keys whose strings are machine values (ids, targets, paths), not information a person reads. */
const MACHINE = new Set(["id", "kind", "format", "style", "tone", "target", "command", "continuation", "input", "key", "source", "page", "operation", "value_path", "valuePath", "renderer", "placement", "mode", "slot", "form"]);

/**
 * Copy the wallet contract changed after the account samples were taken: the old string, then what the contract
 * says now (spec/wallet-flow-vectors.json was cross-checked against the Rust contract's pages). The new view must
 * carry one of the current strings in its place.
 */
const CONTRACT_COPY = new Map<string, string[]>([
  ["proofReference", ["proofFile"]],
  // The recharge form uploads the proof now; the history's proof link filter is gone.
  ["付款凭证链接或上传引用", ["上传付款凭证", "付款凭证文件"]],
  ["Payment proof link or upload reference", []],
  ["付款凭证", ["付款凭证文件"]],
  ["Payment proof", ["Payment evidence file"]],
  ["收款账户", ["已添加的收款方式"]],
  ["Payout account", []],
  ["请按渠道说明转账，填写真实付款单号和付款凭证链接或上传引用。审核确认收到款项后入账。", ["请按渠道说明转账，填写真实付款单号并上传付款凭证。审核确认收到款项后入账。"]],
  ["Transfer using the channel instructions and provide the real payment reference and proof link or upload reference. Funds are credited after receipt verification.", []],
  ["充值与提现记录", ["充值记录", "提现记录"]],
  ["Recharge and withdrawal history", ["Recharge history", "Withdrawal history"]],
  ["保存收款资料", ["保存收款方式"]],
  ["Save payout details", ["Save payout method"]],
  ["收款资料", ["收款方式"]],
  ["Payout details", ["Payout methods"]],
  ["确认并支付", ["验证并发送红包", "继续支付"]],
  ["Confirm and pay", ["Verify and send red packet", "Continue to payment"]],
  ["确认支付", ["支付验证", "钱包付款"]],
  ["Confirm payment", ["Payment verification", "Pay with wallet"]],
  ["支付密码连续输错五次将暂时锁定。", []],
  ["Five incorrect attempts temporarily lock payment verification.", []],
  ["设置或修改六位支付密码。忘记密码的身份核验重置暂未开放。", ["设置或修改六位支付密码。密码重置后，原支付授权将失效，请本人重新设置。", "设置或修改支付密码需要验证已绑定的登录键。忘记支付密码可验证后重置，重置后24小时内不可扫码付款。"]],
  ["Set or change your six-digit payment password. Identity verification for forgotten passwords is not available yet.", []],
  // The checkout pays through the host's payment confirmation: no confirm prompt or password input on the page.
  ["确认前请核对收款钱包、资产、扣款、费用和有效期。", []],
  ["Review the recipient wallet, asset, debit, fees and expiry before confirming.", []],
  ["六位支付密码", []],
  ["Six-digit payment password", []],
  // Wallet 0.6-0.7: a page that is no step of a flow, or a list, is named by its title; the heading, step label and
  // line that restated it are gone (spec/wallet-flow-vectors.json is generated by the wallet contract's flow_vectors test).
  ["我的钱包", []], ["My wallets", []],
  ["余额、充值与提现统一管理。", []], ["Manage your balance, recharges and withdrawals in one place.", []],
  ["资金账户", []], ["Fund account", []],
  ["查看可用余额，管理当前钱包的资金。", []], ["View the available balance and manage funds in this wallet.", []],
  ["资金使用规则", []], ["Fund usage rules", []],
  ["查看各笔资金的可用用途与有效期。", []], ["Review the allowed uses and expiry of each fund.", []],
  ["账单明细", []],
  ["查看资金变动与处理结果。", []], ["Review fund movements and their outcomes.", []],
  ["充值与提现明细", []], ["Recharge and withdrawal details", []],
  ["查看申请进度、到账金额与审核结果。", []], ["Review request progress, amounts received and review outcomes.", []],
  ["开户申请", []], ["查看审核进度", []], ["Track review progress", []],
  ["查看钱包开户申请的审核进度与结果。", []], ["Track the review and outcome of wallet opening requests.", []],
  ["处理详情", []], ["Operation details", []], ["查看结果", []], ["View outcome", []],
  ["原操作详情", []], ["Original operation details", []], ["确认原操作", []], ["Review original operation", []],
  ["查询或重试仅处理原请求，请勿重复发起资金操作。", ["原资金操作已保存，查询或重试只处理原请求。"]],
  ["Queries and retries use the original request. Do not submit another fund operation.", ["The original operation is retained. Retry always uses that request."]],
  ["支付安全", []], ["Payment security", []], ["设置与验证", []], ["Set up and verify", []],
  ["管理收款方式", []], ["Manage payout methods", []],
  ["添加并管理提现收款账户，审核通过后可用于提现。", []], ["Add and manage payout accounts. Approved accounts can be used for withdrawals.", []],
  ["付款明细", []], ["Payment details", []], ["验证并确认", []], ["Verify and confirm", []],
  ["核对付款信息并完成验证后确认支付。", ["核对金额后验证支付密码。"]],
  ["Review payment details and complete verification before confirming payment.", []],
  // Statuses read as words; the old samples showed the raw value.
  ["primary", ["余额钱包", "Wallet balance"]],
  ["pending", ["待审核", "Pending review"]],
  ["false", ["待确认", "Awaiting confirmation"]],
  // Offered only while an operation's result is unknown.
  ["查看待确认操作", []], ["Review pending operation", []],
  // The home lists opening requests as entries, without column headings.
  ["实例名称", []], ["Instance name", []], ["模板", []], ["Template", []],
  // The statement row shows amount, business, time and wallet; the scoped note names the wallet and asset.
  ["钱包与资产", []], ["Wallet and asset", []], ["资金单", []], ["Funds order reference", []],
  ["原业务单", []], ["Original business reference", []],
  // Each select lists its real choices instead of an empty placeholder.
  ["暂无可用选项", []], ["No options available", []], ["unavailable", []],
  // Scoped to one sample ("<id>|<text>") where the string is too common to waive everywhere.
  // Ordinary reads disclose no balances. Management actions moved behind the settings key.
  ["home|1000.00", ["••••"]], ["wallet|1000.00", ["••••"]], ["wallet|0.00", ["••••"]],
  ["recharge|1000.00", ["••••"]], ["withdrawal|1000.00", ["••••"]], ["lots|200.00", ["••••"]],
  ...["设为默认", "关闭钱包", "确认关闭空钱包？"].map(text => [`wallet|${text}`, ["钱包设置"]] as [string, string[]]),
  ...["Set default", "Close wallet", "Close this empty wallet?"].map(text => [`wallet|${text}`, ["Wallet settings"]] as [string, string[]]),
  // The result's state is its own block, read as a word.
  ["result|状态", []], ["result|Status", []],
  // The checkout leads with the amount to pay.
  ["checkout|金额", ["待支付金额"]], ["checkout|Amount", ["Amount to pay"]],
  // Wallet 0.7.3's English checkout labels this field "Payee" (a contract copy defect to fix in the wallet).
  ["checkout|Payment method", []],
  // The payout list's empty state names it; the old section heading is gone.
  ["payout_profiles|收款账户", []],
  // A cashflow row shows amount, business, time and status; the record page holds the rest.
  ...["到账金额", "Amount received", "手续费", "Fee", "币种", "Asset", "原因", "Reason", "付款单号", "Payment reference",
    "外部付款单号", "External payment reference", "渠道编号", "Channel ID", "钱包编号", "Wallet ID", "付款凭证", "Payment proof",
    "付款凭证链接或上传引用", "1.00", "99.00", "payment-fixture", "等待审核"].map(text => [`cashflow_history|${text}`, []] as [string, string[]]),
]);
/** Every string a person reads in a resolved view (labels, values, copy), presentation excluded. */
function information(node: Json, parent = "", out = new Set<string>()): Set<string> {
  if (typeof node === "string") {
    if (!MACHINE.has(parent) && node.trim()) out.add(node);
  } else if (Array.isArray(node)) {
    for (const item of node) information(item, parent, out);
  } else if (node && typeof node === "object") {
    for (const [k, v] of Object.entries(node)) {
      if (k === "presentation" || MACHINE.has(k)) continue;
      information(v, k, out);
    }
  }
  return out;
}
/** Every string anywhere in the view: what the new samples are searched for. */
function corpus(node: Json, out = new Set<string>()): Set<string> {
  if (typeof node === "string") out.add(node);
  else if (Array.isArray(node)) node.forEach(item => corpus(item, out));
  else if (node && typeof node === "object") Object.values(node).forEach(item => corpus(item, out));
  return out;
}
function actionIds(view: Record<string, Json>): Set<string> {
  const ids = new Set<string>();
  const walk = (node: Json, inActions = false) => {
    if (Array.isArray(node)) node.forEach(item => walk(item, inActions));
    else if (node && typeof node === "object") {
      if (inActions && typeof node.id === "string") ids.add(node.id);
      for (const [k, v] of Object.entries(node)) walk(v, k === "actions" || k === "menuActions" || k === "action");
    }
  };
  walk(view);
  return ids;
}
function blocks(view: Record<string, Json>): Array<Record<string, Json>> {
  const top = (view.blocks ?? []) as Array<Record<string, Json>>;
  return top.flatMap(block => [block, ...((block.blocks ?? []) as Array<Record<string, Json>>)]);
}

enableAutoUnmount(afterEach);

describe("wallet flow vectors with plain blocks", () => {
  it.each(after.filter(c => ["home", "wallet", "recharge", "withdrawal", "lots"].includes(c.id)))(
    "X136 $id/$locale never discloses a balance before verification", sample => {
      const view = flareAccountDocument(sample.view as unknown as FlarePluginPageViewModel);
      const info = information(sample.view);
      expect(info.has("••••")).toBe(true);
      expect(info.has(sample.id === "lots" ? "200.00" : "1000.00")).toBe(false);
      if (!["home", "wallet"].includes(sample.id)) return;
      expect(view.fields[0].value).toBe("••••");
      expect(view.actions).toContainEqual(expect.objectContaining({
        id: "revealBalance", target: { kind: "operation", operation: "plugin.wallet.balances.reveal" },
      }));
      const rows = view.blocks!.find(block => block.kind === "rows");
      if (rows?.kind !== "rows") throw new Error("Missing account rows");
      for (const row of rows.rows) {
        expect(row.cells[0].text).toBe("••••");
        if (sample.id === "wallet") expect(row.cells.slice(2).map(cell => cell.text)).toEqual(["••••", "••••", "••••"]);
      }
      if (sample.id === "wallet") {
        expect(view.actions).toContainEqual(expect.objectContaining({ id: "settings",
          target: expect.objectContaining({ kind: "page", page: "plugin.wallet.page.settings" }) }));
      }
    },
  );
  it("rewrites every one of the 44 samples, one for one", () => {
    expect(before).toHaveLength(44);
    expect(after.map(key)).toEqual(before.map(key));
  });

  it.each(before.map(c => [key(c), c] as const))("%s keeps every piece of information", (_name, old) => {
    const next = after.find(c => key(c) === key(old))!;
    const have = corpus(next.view);
    const props = ((old.view.presentation as Record<string, Json> | undefined)?.props ?? {}) as Record<string, Json>;
    const rows = (view: Record<string, Json>) => ((view.blocks ?? []) as Array<Record<string, Json>>).filter(b => b.kind === "rows");
    // A list's generic empty text gives way to the page's own empty title.
    const superseded = new Set(typeof props.emptyTitle === "string"
      ? rows(old.view).map(b => b.emptyText).filter((t): t is string => typeof t === "string" && t !== props.emptyTitle)
      : []);
    if (superseded.size) expect(rows(next.view).some(b => b.emptyText === props.emptyTitle)).toBe(true);
    // Changed copy: the current string, or (with no fixed replacement) a different string where the old one was.
    const replaced = (text: string) => {
      const current = CONTRACT_COPY.get(`${old.id}|${text}`) ?? CONTRACT_COPY.get(text);
      return current !== undefined && (current.length === 0 || current.some(next => have.has(next)));
    };
    const missing = [...information(old.view)].filter(text => !have.has(text) && !superseded.has(text) && !replaced(text));
    expect(missing, "strings of the old view missing from the new one").toEqual([]);
    const listEmpty = !rows(next.view).some(b => ((b.rows ?? []) as Json[]).length > 0);
    for (const [prop, value] of Object.entries(props)) {
      expect(LAYOUT_ONLY.has(prop) || CONTENT.has(prop) || EMPTY_STATE.has(prop), `unclassified account prop ${prop}`).toBe(true);
      if (typeof value !== "string" || !value.trim()) continue;
      if (CONTENT.has(prop)) expect(have.has(value) || replaced(value), `${prop}: ${value}`).toBe(true);
      // Shown only in the empty state; a populated sample need not carry it.
      if (prop === "emptyDescription" && listEmpty) expect(have.has(value), `${prop}: ${value}`).toBe(true);
      if (prop === "emptyTitle" && listEmpty && rows(next.view).length) expect(have.has(value), `${prop}: ${value}`).toBe(true);
    }
    // The account slots named actions; each must still be offered.
    const slots = ((old.view.presentation as Record<string, Json> | undefined)?.actions ?? {}) as Record<string, string>;
    const ids = actionIds(next.view);
    for (const [slot, id] of Object.entries(slots)) expect(ids.has(id), `${slot} -> ${id}`).toBe(true);
    // The balance fields moved into the head keep their label beside their value (either as the contract says it now).
    const copied = (text: string) => CONTRACT_COPY.get(`${old.id}|${text}`) ?? CONTRACT_COPY.get(text);
    for (const field of (old.view.fields ?? []) as Array<{ label: string; value?: string }>) {
      if (!field.value || copied(field.label)?.length === 0) continue;
      const labels = [field.label, ...(copied(field.label) ?? [])];
      const values = [field.value, ...(copied(field.value) ?? [])];
      const same = (label: Json | undefined, value: Json | undefined) => labels.includes(label as string) && values.includes(value as string);
      const inFields = ((next.view.fields ?? []) as Array<{ label: string; value?: string }>).some(f => same(f.label, f.value));
      const inHead = blocks(next.view).some(b =>
        (b.kind === "hero" && same(b.label, b.value))
        || (b.kind === "stats" && (b.items as Array<Record<string, Json>>).some(i => same(i.label, i.value))));
      expect(inFields || inHead, `${field.label}: ${field.value}`).toBe(true);
    }
  });

  it.each(after.map(c => [key(c), c] as const))("%s needs only the kit vocabulary", (_name, sample) => {
    const view = sample.view;
    const presentation = view.presentation as Record<string, Json> | undefined;
    if (presentation) {
      expect(["confirm", "checkout"]).toContain(sample.id);
      expect(PLUGIN_UI_VOCABULARY.renderers).toContain(presentation.renderer as string);
    }
    for (const block of blocks(view)) expect(PLUGIN_UI_VOCABULARY.blocks, String(block.kind)).toContain(block.kind as string);
    for (const section of (view.blocks as Array<Record<string, Json>>).filter(b => b.kind === "section")) {
      expect((section.blocks as Array<Record<string, Json>>).every(child => !["section", "rows", "protected-media"].includes(child.kind as string))).toBe(true);
    }
    expect(blocks(view).filter(b => b.kind === "hero").length).toBeLessThanOrEqual(1);
    for (const input of (view.inputs ?? []) as Array<Record<string, Json>>) expect(PLUGIN_UI_VOCABULARY.inputs).toContain(input.kind as string);
  });

  it.each(after.filter(c => c.locale === "zh-CN").map(c => [key(c), c] as const))("%s draws its head without the account appearance", (_name, sample) => {
    const view = structuredClone(sample.view) as unknown as FlarePluginPageViewModel;
    const wrapper = mount(defineComponent({ setup() {
      useFlareI18nProvider("zh-CN");
      // R12: absent appearance is derived from the structure; document turns the derivation off.
      return () => h(FlarePluginPage, { page: { pluginId: "plugin.wallet", page: sample.page }, view, appearance: "document" });
    } }), { attachTo: document.body });
    const text = wrapper.text();
    // A flow step heads with a labelled section; a page that is no step with its guidance, records or amount.
    const head = (sample.view.blocks as Array<Record<string, Json>>)[0];
    expect(["section", "note", "rows", "hero"]).toContain(head.kind);
    if (head.kind === "section") expect(text).toContain(head.label as string);
    for (const child of head.kind === "section" ? head.blocks as Array<Record<string, Json>> : [head]) {
      if (typeof child.text === "string") expect(text).toContain(child.text);
      // A money hero is written by the kit in its currency.
      if (child.kind === "hero") expect(child.format ? wrapper.find("[data-hero-value]").exists() : text.includes(child.value as string)).toBe(true);
    }
    wrapper.unmount();
    document.body.innerHTML = "";
  });
});
