// @vitest-environment happy-dom
// The red packet pages the plugin page draws for renderers redPacket.compose / redPacket.detail (§11): the pure plans,
// the composition (moved from the web app's RedPacketPageContent) and the page's routing by renderer, never plugin id.
import { afterEach, describe, expect, it, vi } from "vitest";
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, ref } from "vue";
import FlareDrawer from "../general/FlareDrawer.vue";
import FlarePluginPage from "./FlarePluginPage.vue";
import FlareRedPacketComposer from "./FlareRedPacketComposer.vue";
import FlareRedPacketDetail from "./FlareRedPacketDetail.vue";
import FlareRedPacketOpenSheet from "./FlareRedPacketOpenSheet.vue";
import FlareRedPacketPage from "./FlareRedPacketPage.vue";
import FlareRedPacketReview from "./FlareRedPacketReview.vue";
import { flareRedPacketComposePlan, flareRedPacketDetailPlan, flareRedPacketPagePlan, flareRedPacketReviewPlan } from "../../shared/contracts/red-packet";
import type { FlarePluginViewModel } from "../../shared/contracts/plugin-ui";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";

enableAutoUnmount(afterEach);
const compose = (props: Record<string, unknown> = {}): FlarePluginViewModel => ({
  available: true, title: "红包", fields: [],
  presentation: { renderer: "redPacket.compose", props, actions: { submit: "prepare" } },
  actions: [{ id: "prepare", label: "塞钱进红包", form: ["kind", "amount", "shareCount", "greeting", "designatedUserIds"] }],
  inputs: [
    { id: "kind", kind: "select", label: "类型", required: true, default: "normal", choices: [{ value: "normal", label: "普通" }, { value: "lucky", label: "拼手气" }, { value: "exclusive", label: "专属" }] },
    { id: "amount", kind: "money", label: "金额", required: true, money: { currency: "CNY", scale: 2, min: "0.01", max: "10.00" } },
    { id: "shareCount", kind: "number", label: "份数", required: true, min: 1, max: 100, default: 1 },
    { id: "greeting", kind: "text", label: "祝福语", required: true, maxLength: 128, default: "恭喜发财，大吉大利" },
    { id: "designatedUserIds", kind: "members", label: "收件人", required: true, min: 1, max: 1, showWhen: { field: "kind", anyOf: ["exclusive"] } },
  ],
});
const details = (extra: Record<string, unknown> = {}) => ({ viewerRole: "eligible", status: "open", kind: "normal", greeting: "祝福", currency: "CNY",
  currencyExponent: 2, claimedCount: 0, shareCount: 1, createdAtMs: 1000, expiresAtMs: 100000, claimsListed: false, ...extra });
const packet = (detail: Record<string, unknown> = details(), props: Record<string, unknown> = {}, actions: FlarePluginViewModel["actions"] = [{ id: "claim", label: "领取红包" }],
  bound: Record<string, string> = { claim: "claim" }): FlarePluginViewModel => ({
  available: true, title: "详情", fields: [], actions,
  presentation: { renderer: "redPacket.detail", props: { senderId: "sender", details: detail, claims: [], ...props }, actions: bound },
});
const confirm = (props: Record<string, unknown> = {}): FlarePluginViewModel => ({
  available: true, title: "发送已授权红包", fields: [{ label: "状态", value: "待付款" }],
  blocks: [{ kind: "note", text: "发送结果未知时请处理原操作，勿新建红包重复扣款。", tone: "warning" }],
  actions: [{ id: "commit", label: "发送红包" }, { id: "recovery", label: "查看待确认操作" }],
  presentation: { renderer: "redPacket.review", props: { amount: "8.88", currency: "CNY", kind: "lucky", shareCount: 3, blessing: "恭喜发财", ...props }, actions: { submit: "commit" } },
} as FlarePluginViewModel);
function render(view: FlarePluginViewModel = compose(), extra: Record<string, unknown> = {}) {
  const action = vi.fn();
  const wrapper = mount(defineComponent({ setup() { useFlareI18nProvider("zh-CN"); return () => h(FlareRedPacketPage, { view, onAction: action, ...extra }); } }));
  return { wrapper, action };
}

describe("red packet page plans", () => {
  it("maps the compose renderer onto its bound submit action and falls back to the plain document otherwise", () => {
    expect(flareRedPacketComposePlan(compose())).toMatchObject({ kind: "compose", kinds: ["normal", "lucky", "exclusive"], scale: 2, currency: "CNY", ownedActionIds: ["prepare"] });
    expect(flareRedPacketComposePlan(compose({ maxRecipients: 4 }))?.maxRecipients).toBe(4);
    const direct = compose();
    direct.presentation!.actions = { submitDirect: "prepareDirect" };
    direct.actions = [{ id: "prepareDirect", label: "塞钱进红包", form: ["amount", "greeting"] }];
    expect(flareRedPacketComposePlan(direct)?.kinds).toEqual(["normal"]);
    expect(flareRedPacketComposePlan(compose({ journal: { commandId: "original", known: false } }))).toBeUndefined();
    const unbound = compose(); unbound.presentation!.actions = {};
    expect(flareRedPacketComposePlan(unbound)).toBeUndefined();
    const confirmed = compose(); confirmed.actions[0]!.confirm = "Confirm";
    expect(flareRedPacketComposePlan(confirmed)).toBeUndefined();
    const other = compose(); other.presentation!.renderer = "redPacket.card";
    expect(flareRedPacketPagePlan(other)).toBeUndefined();
    expect(flareRedPacketComposePlan({ ...compose(), unavailableReason: "unbound_copy" })).toBeUndefined();
    const plain = compose(); delete plain.presentation;
    expect(flareRedPacketPagePlan(plain)).toBeUndefined();
  });

  it("maps the detail renderer only for details this viewer may see, with the claim and wallet actions", () => {
    const plan = flareRedPacketDetailPlan(packet(details({ completedInMs: 500 }), { claims: [{ id: "bob", amountMinor: "100", claimedAtMs: 2, best: true }, { id: 3 }] }));
    expect(plan).toMatchObject({ kind: "detail", senderId: "sender", ownedActionIds: ["claim"], paidClaimPending: false });
    expect(plan?.details.completedAtMs).toBe(1500);
    expect(plan?.claims).toEqual([]);
    const paid = flareRedPacketDetailPlan(packet(details({ viewerRole: "claimer", myAmountMinor: "20", claimsListed: true }),
      { claims: [{ id: "bob", amountMinor: "100", claimedAtMs: 2, best: true }, { id: 3 }] }, [], {}));
    expect(paid?.claims).toEqual([{ id: "bob", amountMinor: "100", claimedAtMs: 2, best: true }]);
    expect(flareRedPacketDetailPlan(packet(details({ myAmountMinor: "not-money" })))).toBeUndefined();
    expect(flareRedPacketDetailPlan(packet(details({ viewerRole: "nobody" })))).toBeUndefined();
    const wallet = flareRedPacketDetailPlan(packet(details({ viewerRole: "claimer", myAmountMinor: "1" }), {},
      [{ id: "wallet", label: "查看钱包", target: { kind: "page", page: "plugin.wallet.page.home", pluginId: "plugin.wallet" } }], { wallet: "wallet" }));
    expect(wallet?.claimAction).toBeUndefined();
    expect(wallet?.walletAction?.id).toBe("wallet");
  });
});

describe("red packet review (confirm page, 4.3)", () => {
  it("maps the review renderer onto its bound send key, and falls back on an unconfirmed original command", () => {
    expect(flareRedPacketReviewPlan(confirm())).toMatchObject({ kind: "review", amount: "8.88", currency: "CNY", packetKind: "lucky", shareCount: 3, ownedActionIds: ["commit"] });
    expect(flareRedPacketReviewPlan(confirm({ journal: { commandId: "original", known: false } }))).toBeUndefined();
    const unsent = confirm(); unsent.presentation!.actions = {};
    expect(flareRedPacketReviewPlan(unsent)).toBeUndefined();
  });

  it("draws the kit review with the symbol and the kind line, and sends through the host", async () => {
    const { wrapper, action } = render(confirm());
    const review = wrapper.getComponent(FlareRedPacketReview);
    expect(review.props()).toMatchObject({ amount: "¥8.88", kindLabel: "拼手气红包 · 3 份", blessing: "恭喜发财", submitLabel: "发送红包" });
    expect(wrapper.text()).toContain("勿新建红包重复扣款");
    review.vm.$emit("submit");
    expect(action).toHaveBeenCalledExactlyOnceWith("commit");
  });

  it("keeps the plain document, warning and recovery on the page when the review does not map", () => {
    const page = { pluginId: "any.plugin", page: "any.plugin.page.confirm" };
    const wrapper = mount(FlarePluginPage, { props: { page, view: confirm({ journal: { commandId: "original", known: false } }), onAction: vi.fn() } });
    expect(wrapper.findComponent(FlareRedPacketReview).exists()).toBe(false);
    expect(wrapper.find('[data-action-id="recovery"]').exists()).toBe(true);
    expect(wrapper.text()).toContain("勿新建红包重复扣款");
  });
});

describe("FlareRedPacketPage", () => {
  it("says how many are in the group under the count, never in a direct conversation", () => {
    // The host's group size (viewer included), not the member search's rows (which leave the viewer out).
    const members = [{ userId: "a", name: "A" }, { userId: "b", name: "B" }];
    expect(render(compose(), { members, memberCount: 12 }).wrapper.getComponent(FlareRedPacketComposer).props("memberCount")).toBe(12);
    expect(render(compose(), { members }).wrapper.getComponent(FlareRedPacketComposer).props("memberCount")).toBeUndefined();
    const direct = compose();
    direct.presentation!.actions = { submitDirect: "prepareDirect" };
    direct.actions = [{ id: "prepareDirect", label: "塞钱进红包", form: ["amount", "greeting"] }];
    expect(render(direct, { members, memberCount: 2 }).wrapper.getComponent(FlareRedPacketComposer).props("memberCount")).toBeUndefined();
    const page = { pluginId: "any.plugin", page: "any.plugin.page.compose" };
    const hosted = mount(FlarePluginPage, { props: { page, view: compose(), memberCount: 7, onAction: vi.fn() } });
    expect(hosted.getComponent(FlareRedPacketComposer).props("memberCount")).toBe(7);
  });

  it("distinguishes an already paid claim from its still-unconfirmed original command", () => {
    const view = packet(details({ viewerRole: "claimer", status: "completed", claimsListed: true, myAmountMinor: "1" }),
      { journal: { known: false, commandId: "original", capabilityId: "plugin.redpacket.ui.claim" } }, [], {});
    const { wrapper } = render(view, { error: "结果暂未确认，请稍后查看" });
    expect(wrapper.text()).toContain("红包已存入钱包");
    expect(wrapper.text()).toContain("原操作仍待确认");
  });

  it("rejects a quantity over the live product limit before preparing a packet", async () => {
    const { wrapper, action } = render(compose({ maxRecipients: 4 }));
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "0.08"); composer.vm.$emit("update:count", 8); await flushPromises();
    composer.vm.$emit("submit"); await flushPromises();
    expect(action).not.toHaveBeenCalled();
    expect(composer.props("errorField")).toBe("count");
    expect(composer.props("error")).toContain("4");
  });

  it("checks a failed claim by refreshing the existing detail without submitting another claim", async () => {
    const refresh = vi.fn();
    const { wrapper, action } = render(packet(), { error: "结果暂未确认", onRefresh: refresh });
    const sheet = wrapper.getComponent(FlareRedPacketOpenSheet);
    expect(sheet.props("reviewOnError")).toBe(true);
    sheet.vm.$emit("viewDetails"); await flushPromises();
    expect(refresh).toHaveBeenCalledOnce();
    expect(action).not.toHaveBeenCalled();
    expect(sheet.props("open")).toBe(true);
    expect(document.body.querySelector("button.flare-rp-open__coin")).toBeNull();
  });

  it("claims through the host from 開 and opens the wallet from the deposited row", async () => {
    const { wrapper, action } = render(packet());
    wrapper.getComponent(FlareRedPacketOpenSheet).vm.$emit("open");
    expect(action).toHaveBeenCalledExactlyOnceWith("claim");
    const claimed = render(packet(details({ viewerRole: "claimer", myAmountMinor: "1" }), {},
      [{ id: "wallet", label: "查看钱包", target: { kind: "page", page: "plugin.wallet.page.home", pluginId: "plugin.wallet" } }], { wallet: "wallet" }));
    expect(claimed.wrapper.findComponent(FlareRedPacketOpenSheet).props("open")).toBe(false);
    // The page is a fragment led by its (absent) error banner, so the row is looked up in the detail it draws.
    await claimed.wrapper.getComponent(FlareRedPacketDetail).get("[data-detail-deposited]").trigger("click");
    expect(claimed.action).toHaveBeenCalledExactlyOnceWith("wallet");
  });

  it("restores only the active flow draft after remount without preparing another payment", async () => {
    const contentState: Record<string, unknown> = {};
    const first = render(compose(), { contentState });
    let composer = first.wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "0.01"); composer.vm.$emit("update:count", 3); composer.vm.$emit("update:greeting", "Keep this greeting"); await flushPromises();
    first.wrapper.unmount();
    const second = render(compose(), { contentState });
    composer = second.wrapper.getComponent(FlareRedPacketComposer);
    expect(composer.props()).toMatchObject({ amount: "0.01", count: 3, greeting: "Keep this greeting" });
    expect(first.action).not.toHaveBeenCalled();
    expect(second.action).not.toHaveBeenCalled();
    expect(render().wrapper.getComponent(FlareRedPacketComposer).props("amount")).toBe("");
  });

  it("does not restore a recipient absent from the currently authorized member choices", async () => {
    const contentState = { redPacketDraft: { kind: "exclusive", amount: "0.01", count: 1, greeting: "Hi", recipientId: "no-longer-selectable" } };
    const { wrapper, action } = render(compose(), { contentState, members: [{ userId: "other", name: "Current member" }] });
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("submit"); await flushPromises();
    expect(composer.props("errorField")).toBe("recipient");
    expect(action).not.toHaveBeenCalled();
  });

  it("uses the Kit composer and exact currency values, and rejects an over-limit group total", async () => {
    const { wrapper, action } = render();
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "6.00"); composer.vm.$emit("update:count", 2); await flushPromises();
    expect(composer.props("total")).toBe("¥0.00");
    expect(composer.props("error")).toContain("10.00");
    expect(composer.get(".flare-rp-composer__submit button").attributes("disabled")).toBeDefined();
    composer.vm.$emit("submit");
    expect(action).not.toHaveBeenCalled();
    composer.vm.$emit("update:amount", "0.01"); await flushPromises();
    composer.vm.$emit("submit");
    await flushPromises();
    expect(action).not.toHaveBeenCalled();
    expect(wrapper.getComponent(FlareRedPacketReview).props("amount")).toBe("¥0.02");
    wrapper.getComponent(FlareRedPacketReview).vm.$emit("submit");
    expect(action).toHaveBeenCalledExactlyOnceWith("prepare", { formValues: { kind: "normal", amount: { amount: "0.01", currency: "CNY" }, shareCount: 2, greeting: "恭喜发财，大吉大利" } });
  });

  it("does not open the sheet while busy and preserves absent private amounts in the Kit detail", () => {
    const { wrapper } = render(packet(), { busyActionId: "claim" });
    const detail = wrapper.getComponent(FlareRedPacketDetail);
    expect(detail.props("details").totalMinor).toBeUndefined();
    expect(detail.props("details").myAmountMinor).toBeUndefined();
    expect(wrapper.getComponent(FlareRedPacketOpenSheet).props("state")).toBe("opening");
  });

  it("a direct conversation offers a single ordinary packet and submits no hidden kind/count fields", async () => {
    const view = compose();
    view.presentation!.actions = { submitDirect: "prepareDirect" };
    view.actions = [{ id: "prepareDirect", label: "塞钱进红包", form: ["amount", "greeting"] }];
    const { wrapper, action } = render(view);
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    expect(composer.props("kinds")).toEqual(["normal"]);
    composer.vm.$emit("update:amount", "0.01"); await flushPromises();
    composer.vm.$emit("submit");
    await flushPromises();
    expect(action).not.toHaveBeenCalled();
    wrapper.getComponent(FlareRedPacketReview).vm.$emit("submit");
    expect(action).toHaveBeenCalledExactlyOnceWith("prepareDirect", { formValues: { amount: { amount: "0.01", currency: "CNY" }, greeting: "恭喜发财，大吉大利" } });
  });

  it("identifies the invalid quantity and returns focus to it without preparing a payment", async () => {
    const { wrapper, action } = render();
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "1.00"); composer.vm.$emit("update:count", 0); await flushPromises();
    composer.vm.$emit("submit"); await flushPromises();
    expect(action).not.toHaveBeenCalled();
    expect(composer.props("errorField")).toBe("count");
    expect(composer.get('input[inputmode="numeric"]').attributes("aria-invalid")).toBe("true");
    expect(composer.get('input[inputmode="decimal"]').attributes("aria-invalid")).toBeUndefined();
  });

  it("marks recipient validation separately from amount and keeps host-wide errors global", async () => {
    const { wrapper, action } = render();
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:kind", "exclusive"); composer.vm.$emit("update:amount", "1.00"); await flushPromises();
    composer.vm.$emit("submit"); await flushPromises();
    expect(action).not.toHaveBeenCalled();
    expect(composer.props("errorField")).toBe("recipient");
    expect(composer.props("error")).toBe("请选择发给谁");
    const failed = render(compose(), { error: "网络暂不可用" }).wrapper.getComponent(FlareRedPacketComposer);
    expect(failed.props("errorField")).toBe("form");
    expect(failed.get('input[inputmode="decimal"]').attributes("aria-invalid")).toBeUndefined();
  });

  it("keeps an over-limit quantity on the form without preparing a command", async () => {
    const { wrapper, action } = render();
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "0.01"); composer.vm.$emit("update:count", 101); await flushPromises();
    composer.vm.$emit("submit"); await flushPromises();
    expect(action).not.toHaveBeenCalled();
    expect(composer.props("errorField")).toBe("count");
  });
});

describe("FlarePluginPage routes the red packet renderers", () => {
  const page = { pluginId: "any.plugin", page: "any.plugin.page.compose" };
  it("draws the kit composer for redPacket.compose whatever the plugin id, and sends the page's form", async () => {
    const action = vi.fn();
    const wrapper = mount(FlarePluginPage, { props: { page, view: compose(), onAction: action } });
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "0.01"); await flushPromises();
    composer.vm.$emit("submit"); await flushPromises();
    await flushPromises();
    expect(action).not.toHaveBeenCalled();
    wrapper.getComponent(FlareRedPacketReview).vm.$emit("submit");
    expect(action).toHaveBeenCalledExactlyOnceWith("prepare", expect.objectContaining({ page, formValues: expect.objectContaining({ shareCount: 1 }) }));
  });

  it("draws the plain document when the view does not map, and keeps the detail's other actions", () => {
    const unbound = compose(); unbound.presentation!.actions = {};
    expect(mount(FlarePluginPage, { props: { page, view: unbound, onAction: vi.fn() } }).findComponent(FlareRedPacketComposer).exists()).toBe(false);
    const view = packet(details(), {}, [{ id: "claim", label: "领取红包" }, { id: "cancel", label: "取消并退回未领取资金", style: "danger" }]);
    const wrapper = mount(FlarePluginPage, { props: { page, view, onAction: vi.fn() } });
    expect(wrapper.findComponent(FlareRedPacketDetail).exists()).toBe(true);
    expect(wrapper.find('[data-action-id="cancel"]').exists()).toBe(true);
    expect(wrapper.find('[data-action-id="claim"]').exists()).toBe(false);
  });
});

describe("red packet payment and refund states", () => {
  it("omits live card preview, resets money on switch and checks the smallest share live", async () => {
    const { wrapper, action } = render(compose(), { conversation: { name: "登山队" }, memberCount: 5 });
    const editor = wrapper.getComponent(FlareRedPacketComposer);
    expect(editor.text()).toContain("登山队");
    expect(wrapper.find("aside").exists()).toBe(false);
    expect(editor.find(".flare-rp-composer__body").exists()).toBe(true);
    expect(editor.find("footer.flare-rp-composer__footer").exists()).toBe(true);
    const amount = editor.get('input[inputmode="decimal"]');
    const count = editor.get('input[inputmode="numeric"]');
    await amount.setValue("0.12");
    await count.setValue("4");
    await editor.get(".flare-rp-composer__greeting").setValue("周末快乐！");
    await editor.findAll('[role="tab"]')[1].trigger("click");
    expect(editor.props("amount")).toBe("");
    await amount.setValue("0.03");
    expect(editor.text()).toContain("每份至少 ¥0.01");
    expect(editor.get(".flare-rp-composer__submit button").attributes("disabled")).toBeDefined();
    await amount.setValue("0.04");
    expect(editor.props("error")).toBeUndefined();
    await count.setValue("6");
    expect(editor.props("errorField")).toBe("count");
    expect(action).not.toHaveBeenCalled();
  });
  it("shows the authorized recipient, exact total and funding source before preparing", async () => {
    const { wrapper, action } = render(compose({ fundingLabel: "零钱", conversationName: "登山队" }));
    const editor = wrapper.getComponent(FlareRedPacketComposer);
    await editor.get('input[inputmode="decimal"]').setValue("0.29");
    await editor.get('input[inputmode="numeric"]').setValue("3");
    await editor.get(".flare-rp-composer__submit button").trigger("click");
    expect(action).not.toHaveBeenCalled();
    const review = wrapper.getComponent(FlareRedPacketReview);
    for (const text of ["登山队", "¥0.87", "¥0.29", "零钱", "普通红包", "3 份", "恭喜发财，大吉大利"])
      expect(review.text()).toContain(text);
    await review.get("[data-review-edit]").trigger("click");
    expect(action).not.toHaveBeenCalled();
    expect(wrapper.getComponent(FlareRedPacketComposer).props("amount")).toBe("0.29");
  });
  it("excludes the viewer, selects one current member and clears the choice on switching", async () => {
    const { wrapper } = render(compose(), { viewerId: "me", members: [{ userId: "me", name: "Me" }, { userId: "a", name: "A" }] });
    const editor = wrapper.getComponent(FlareRedPacketComposer);
    const tabs = editor.findAll('[role="tab"]');
    await tabs[2].trigger("click");
    await editor.get('input[inputmode="decimal"]').setValue("1.11");
    expect(editor.get(".flare-rp-composer__submit button").attributes("disabled")).toBeDefined();
    await editor.get(".flare-rp-composer__recipient button").trigger("click");
    await flushPromises();
    expect(document.body.querySelector('[data-user-id="me"]')).toBeNull();
    document.body.querySelector<HTMLButtonElement>('[data-user-id="a"]')!.click();
    await flushPromises();
    expect(editor.get(".flare-rp-composer__recipient").text()).toContain("A");
    await tabs[1].trigger("click");
    await tabs[2].trigger("click");
    expect(editor.get(".flare-rp-composer__recipient").text()).not.toContain("A");
    expect(editor.props("amount")).toBe("");
  });
  it.each([["eligible", "completed", "finished"], ["eligible", "expired", "expired"], ["ineligible", "open", "notEligible"]])
    ("keeps %s / %s behind a static seal without a claim action", async (viewerRole, status, state) => {
      const { wrapper, action } = render(packet(details({ viewerRole, status }), {}, [], {}));
      await flushPromises();
      const sheet = wrapper.getComponent(FlareRedPacketOpenSheet);
      expect(sheet.props()).toMatchObject({ open: true, state, canViewDetails: false });
      expect(document.body.querySelector("button.flare-rp-open__coin")).toBeNull();
      expect(document.body.querySelector("[data-static-seal]")).not.toBeNull();
      expect(action).not.toHaveBeenCalled();
    });
  const journal = { commandId: "original", known: false, capabilityId: "plugin.redpacket.ui.claim" };
  const observe = { id: "observe", label: "查询原操作结果" };
  it("only checks the existing command while claim is unknown, then shows the paid receipt", async () => {
    const onAction = vi.fn();
    const view = packet(details(), { journal }, [observe], { observe: "observe" });
    const wrapper = mount(FlareRedPacketPage, { props: { view, onAction } });
    const sheet = wrapper.getComponent(FlareRedPacketOpenSheet);
    expect(sheet.props("open")).toBe(true);
    expect(document.body.querySelector("button.flare-rp-open__coin")).toBeNull();
    document.body.querySelector<HTMLButtonElement>(".flare-rp-open__details")!.click();
    expect(onAction).toHaveBeenCalledExactlyOnceWith("observe");
    await wrapper.setProps({ view: packet(details({ viewerRole: "claimer", myAmountMinor: "55", totalMinor: "107", claimsListed: true }),
      { claims: [{ id: "other", amountMinor: "52", claimedAtMs: 222 }] }, [], {}) });
    expect(sheet.props("open")).toBe(false);
    expect(wrapper.text()).toContain("¥0.55");
    expect(wrapper.text()).toContain("¥1.07");
    expect(wrapper.text()).toContain("¥0.52");
  });
  it("checks an unknown send without submitting another payment", async () => {
    const view = confirm({ commandId: "original", journal: { ...journal, capabilityId: "plugin.redpacket.commit" }, conversationName: "登山队" });
    view.actions = [...view.actions, observe];
    view.presentation!.actions.observe = "observe";
    const { wrapper, action } = render(view);
    expect(wrapper.text()).toContain("发送结果待确认");
    expect(wrapper.text()).toContain("登山队");
    expect(wrapper.text()).toContain("¥8.88");
    await wrapper.get('button[data-action-id="observe"]').trigger("click");
    expect(action).toHaveBeenCalledExactlyOnceWith("observe");
  });
  const sender = { viewerRole: "sender", totalMinor: "1000", claimedMinor: "780", remainingMinor: "190", claimsListed: true };
  const cancel = { id: "cancel", label: "退回未领取部分", confirm: "已领取的资金不会退回。" };
  it("quotes the authorized remaining balance, lets me cancel, then issues one confirmed refund", async () => {
    const { wrapper, action } = render(packet(details(sender), {}, [cancel], { cancel: "cancel" }));
    const start = () => wrapper.get('[data-action-id="cancel"]').trigger("click");
    await start();
    expect(wrapper.text()).toContain("¥1.90");
    expect(wrapper.text()).toContain("¥10.00");
    expect(wrapper.text()).toContain("¥7.80");
    expect(wrapper.text()).toContain("原付款账户");
    await wrapper.get("[data-refund-back]").trigger("click");
    expect(action).not.toHaveBeenCalled();
    await start();
    await wrapper.get("[data-refund-confirm]").trigger("click");
    expect(action).toHaveBeenCalledExactlyOnceWith("cancel");
  });
  it("retains claims through closing, refreshes without another refund and waits for the returned amount", async () => {
    const onRefresh = vi.fn(), onAction = vi.fn();
    const view = packet(details({ ...sender, status: "closing" }), { claims: [{ id: "a", amountMinor: "780", claimedAtMs: 222 }] }, [], {});
    const wrapper = mount(FlareRedPacketPage, { props: { view, onRefresh, onAction } });
    expect(wrapper.text()).toContain("退款处理中");
    expect(wrapper.text()).toContain("¥1.90");
    expect(wrapper.text()).not.toContain("已退回");
    expect(wrapper.get("[data-detail-claim]").text()).toContain("¥7.80");
    await wrapper.get("[data-refund-refresh]").trigger("click");
    expect(onRefresh).toHaveBeenCalledOnce();
    await wrapper.setProps({ view: packet(details({ ...sender, status: "refunded", refundedMinor: "186" }), {}, [], {}) });
    expect(wrapper.text()).toContain("¥1.86");
    expect(wrapper.text()).not.toContain("¥1.90");
    expect(wrapper.text()).toContain("已领取金额不变");
    expect(wrapper.find("[data-refund-refresh]").exists()).toBe(false);
    expect(onAction).not.toHaveBeenCalled();
  });
});

describe("guarded red packet flows inside the host page", () => {
  const page = { pluginId: "any.plugin", page: "any.plugin.page.packet" };
  const cancel = { id: "cancel", label: "退回未领取部分", confirm: "未领取部分将退回原付款账户。", style: "danger" as const };
  const refundable = () => packet(details({ viewerRole: "sender", totalMinor: "800", claimedMinor: "400", remainingMinor: "380" }),
    {}, [cancel], { cancel: "cancel" });
  it("requires review for the current refund version and preserves the manifest warning", async () => {
    const onAction = vi.fn();
    const wrapper = mount(FlarePluginPage, { props: { page, view: refundable(), onAction } });
    const start = () => wrapper.get('[data-action-id="cancel"]').trigger("click");
    await start();
    expect(wrapper.text()).toContain(cancel.confirm);
    expect(wrapper.text()).toContain("以结算结果为准");
    expect(wrapper.text()).toContain("¥3.80");
    expect(onAction).not.toHaveBeenCalled();
    await wrapper.setProps({ view: refundable() });
    expect(wrapper.find("[data-refund-confirm]").exists()).toBe(false);
    await start();
    await wrapper.get("[data-refund-confirm]").trigger("click");
    expect(onAction).toHaveBeenCalledExactlyOnceWith("cancel", { page });
    expect(wrapper.find(".flare-danger-confirm").exists()).toBe(false);
  });
  it("does not offer another refund through the generic footer when a cancellation is pending", () => {
    const view = refundable();
    view.presentation!.props.journal = { commandId: "original", known: false, capabilityId: "plugin.redpacket.ui.cancel" };
    const wrapper = mount(FlarePluginPage, { props: { page, view, onAction: vi.fn() } });
    expect(wrapper.text()).not.toContain(cancel.label);
    expect(wrapper.find('[data-action-id="cancel"]').exists()).toBe(false);
  });
  it("does not resolve unauthorized identities from stale detail rows", async () => {
    const resolveUser = vi.fn();
    render(packet(details({ viewerRole: "ineligible", claimsListed: true, designatedUserIds: ["target"] }),
      { claims: [{ id: "other", amountMinor: "52", claimedAtMs: 222 }] }, [], {}), { resolveUser });
    await flushPromises();
    expect(resolveUser).toHaveBeenCalledExactlyOnceWith("sender");
  });
  it("never quotes a different send while checking a journal slot", async () => {
    const view = confirm({ commandId: "later", conversationName: "后续发送", amount: "9.34",
      journal: { commandId: "original", known: false, capabilityId: "plugin.redpacket.commit" } });
    view.presentation!.actions.observe = "recovery";
    const onAction = vi.fn();
    const wrapper = mount(FlarePluginPage, { props: { page, view, onAction } });
    expect(wrapper.text()).not.toContain("¥9.34");
    expect(wrapper.text()).not.toContain("后续发送");
    expect(wrapper.find('[data-action-id="commit"]').exists()).toBe(false);
    await wrapper.get('[data-action-id="recovery"]').trigger("click");
    expect(onAction).toHaveBeenCalledExactlyOnceWith("recovery", { page });
  });
  it("rejects an over-precise amount, an excessive greeting and a stale review", async () => {
    const onAction = vi.fn();
    const wrapper = mount(FlareRedPacketPage, { props: { view: compose(), onAction, conversation: { name: "A" } } });
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "0.011");
    await flushPromises();
    expect(composer.props("errorField")).toBe("amount");
    composer.vm.$emit("update:amount", "0.01");
    composer.vm.$emit("update:greeting", "字".repeat(65));
    await flushPromises();
    expect(composer.props("errorField")).toBe("greeting");
    composer.vm.$emit("update:greeting", "字".repeat(64));
    await flushPromises();
    composer.vm.$emit("submit");
    await flushPromises();
    expect(wrapper.get("[data-review-amount]").text()).toBe("¥0.01");
    await wrapper.setProps({ conversation: { name: "B" } });
    expect(wrapper.find("[data-review-submit]").exists()).toBe(false);
    expect(onAction).not.toHaveBeenCalled();
  });

  it("prioritizes server formErrors focus over exclusive recipient and drawer heading when returning from review", async () => {
    const state = reactive<{
      formErrors: Array<{ input: string; issue: "outOfRange" | "tooLong" }>;
      settleToken: number;
    }>({ formErrors: [], settleToken: 0 });
    const pageRef = ref<InstanceType<typeof FlareRedPacketPage> | null>(null);
    const view = compose();
    const members = [{ userId: "u_su", name: "苏晚晴" }];
    const conversation = { name: "产品设计组" };
    const onAction = vi.fn();
    const Host = defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () =>
          h(
            FlareDrawer,
            {
              open: true,
              title: pageRef.value?.stepTitle || "发红包",
              showBack: Boolean(pageRef.value?.canStepBack),
              contentPadding: "none",
            },
            {
              default: () =>
                h(FlareRedPacketPage, {
                  ref: pageRef,
                  view,
                  members,
                  viewerId: "u_me",
                  conversation,
                  formErrors: state.formErrors,
                  settleToken: state.settleToken,
                  onAction,
                }),
            },
          );
      },
    });
    const wrapper = mount(Host, { attachTo: document.body });
    await nextTick();
    await nextTick();
    const drawer = document.body.querySelector<HTMLElement>('[data-flare-presentation="drawer"]')!;
    // Switch to exclusive, select recipient, fill amount & greeting, enter review.
    const tabs = drawer.querySelectorAll<HTMLButtonElement>('[role="tab"]');
    tabs[2]!.click();
    await nextTick();
    // Pick recipient via FlareContactPicker
    drawer.querySelector<HTMLButtonElement>(".flare-rp-composer__recipient button")!.click();
    await flushPromises();
    document.body.querySelector<HTMLButtonElement>('[data-user-id="u_su"]')!.click();
    await flushPromises();
    const composer = wrapper.getComponent(FlareRedPacketComposer);
    composer.vm.$emit("update:amount", "5.00");
    composer.vm.$emit("update:greeting", "测试祝福");
    await flushPromises();
    composer.vm.$emit("submit");
    await flushPromises();
    expect(drawer.querySelector("[data-review-submit]")).not.toBeNull();
    // Server rejects amount on prepare -> returns to form and focuses amount (not recipient, not drawer h2).
    state.formErrors = [{ input: "amount", issue: "outOfRange" }];
    state.settleToken += 1;
    await flushPromises();
    expect(document.activeElement).toBe(drawer.querySelector('input[inputmode="decimal"]'));
    // Enter review again, server rejects greeting -> focuses greeting (not recipient, not drawer h2).
    wrapper.getComponent(FlareRedPacketComposer).vm.$emit("update:amount", "4.00");
    await flushPromises();
    wrapper.getComponent(FlareRedPacketComposer).vm.$emit("submit");
    await flushPromises();
    state.formErrors = [{ input: "greeting", issue: "tooLong" }];
    state.settleToken += 1;
    await flushPromises();
    expect(document.activeElement).toBe(drawer.querySelector(".flare-rp-composer__greeting"));
    wrapper.unmount();
    document.body.innerHTML = "";
    document.body.style.overflow = "";
  });
});
