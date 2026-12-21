import { afterEach, describe, expect, it, vi } from "vitest";
import { h, nextTick, reactive } from "vue";
import { flushPromises } from "@vue/test-utils";
import { flareAppMessagesEnUS, registerFlareMessages } from "@flareim/design-vue/i18n";
import { FlareButton, FlareDangerConfirm, FlareDrawer, FlareEmptyState, FlarePluginForm, FlarePluginView, provideFlareContentOffline } from "@flareim/design-vue";
import {
  CLOSED_COMPOSER_MENU, PluginComposerSheet, composerDirectPage, composerPanelActions, parseComposerMenu, pluginPostedCard,
  routeComposerAction, useComposerMenu, type ComposerPluginItem,
} from "../src/index";
import type { PluginUiSession } from "@flareim/core-sdk/plugin-ui";
import { openPollDraft } from "../src/pollDraft";
import { deferred, fakePort, mountWithSession, unmountAll } from "./support";

const item: ComposerPluginItem = { id: "plugin:acme.task.create", kind: "plugin", pluginId: "acme.task", contributionId: "acme.task.create", label: "Task", order: 130 };
const synthesized = { pluginId: "acme.task", contributionId: "acme.task.create", schemaVersion: 1, summary: "Task", payload: { conversationId: "group-1" } };
/** What Core answers once it has posted the card in the user's name: the plugin's own `message` never reaches the client. */
const posted = { conversationId: "group-1", serverMsgId: "srv-77", clientMsgId: "pcard-1" };
const inputs = [
  { id: "title", kind: "text", label: "Title", required: true },
  { id: "assignees", kind: "members", label: "Assignees" },
  { id: "hidden", kind: "toggle", label: "Unused by create" },
];
const formView = (extra: Record<string, unknown> = {}) => ({
  available: true, title: "New task", fields: [], stateVersion: 0, inputs,
  actions: [{ id: "help", label: "Help" }, { id: "create", label: "Create", style: "primary", form: ["title", "assignees"] }],
  ...extra,
});

afterEach(unmountAll);

function render(port = fakePort(), props: Record<string, unknown> = {}, directory?: Parameters<typeof mountWithSession>[2], host?: Parameters<typeof mountWithSession>[3]) {
  const onPosted = vi.fn();
  const close = vi.fn();
  const { wrapper } = mountWithSession(port, () => h(PluginComposerSheet, { item, conversationId: "group-1", onPosted, onClose: close, ...props }), directory, host);
  return { port, wrapper, onPosted, close };
}

describe("PluginComposerSheet", () => {
  it("X273 holds a form left open when the connection drops and submits it once it is back", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()) });
    const live = reactive({ offline: false });
    const { wrapper } = mountWithSession(port, () => h({ setup() {
      provideFlareContentOffline(() => live.offline);
      return () => h(PluginComposerSheet, { item, conversationId: "group-1" });
    } }));
    await flushPromises();
    const form = () => wrapper.getComponent(FlarePluginForm);
    live.offline = true;
    await nextTick();
    expect(form().props("offline")).toBe(true);
    form().vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(port.invokeAction).not.toHaveBeenCalled();
    live.offline = false;
    await nextTick();
    expect(form().props("offline")).toBe(false);
    form().vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({ formValues: { title: "Ship it" } }));
  });

  it("X160 X169 shows the destination and rechecks anonymity at submit", async () => {
    const poll = { ...item, pluginId: "plugin.poll", contributionId: "plugin.poll.compose", label: "Poll" };
    const port = fakePort({ presentMessage: vi.fn(async () => formView()) });
    registerFlareMessages("en-US", flareAppMessagesEnUS);
    const props = reactive({ item: poll, conversationName: " Ann ", conversationType: "group", memberCount: 3 });
    const { wrapper } = render(port, props);
    await flushPromises();
    expect(document.body.textContent).toContain("Poll · Send to Ann");
    const form = () => wrapper.getComponent(FlarePluginForm);
    expect(form().props("disabledToggles")).toBeUndefined();
    props.memberCount = 2;
    await nextTick();
    expect(form().props("disabledToggles")?.anonymous).toBeTruthy();
    form().vm.$emit("submit", { anonymous: true });
    expect(port.invokeAction).not.toHaveBeenCalled();
    props.memberCount = 3;
    props.conversationType = "single";
    await nextTick();
    expect(form().props("disabledToggles")?.anonymous).toBeTruthy();
    form().vm.$emit("submit", { anonymous: false });
    expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({ conversationId: "group-1", formValues: { anonymous: false } }));
  });

  it("X268 keeps the last 32 opened chats within one login and isolates stale writes", () => {
    const account = {} as PluginUiSession;
    const first = openPollDraft(account, "0");
    first.values = { title: "First" };
    for (let i = 1; i < 32; i++) openPollDraft(account, String(i)).values = { title: String(i) };
    expect(openPollDraft(account, "0")).toBe(first);
    openPollDraft(account, "32");
    expect(openPollDraft(account, "1").values).toBeUndefined();
    const other = openPollDraft({} as PluginUiSession, "0");
    first.values = { title: "Late" };
    expect(other.values).toBeUndefined();
  });

  it("X268 restores per chat after presentation and clears only the successfully submitted version", async () => {
    const poll = { ...item, pluginId: "plugin.poll", contributionId: "plugin.poll.compose" };
    const answer = deferred<unknown>();
    const port = fakePort({ presentMessage: vi.fn(async () => formView({ bundle: true })),
      invokeAction: vi.fn(() => answer.promise) });
    const props = reactive({ item: poll, conversationId: "group-1" });
    const { wrapper } = render(port, props);
    const form = () => wrapper.getComponent(FlarePluginForm);
    const open = async (id: string) => { props.conversationId = id; await flushPromises(); };
    await flushPromises();
    expect(form().props("distinctOptions")).toBe(true);
    form().vm.$emit("draft-change", { title: "Old" });
    await open("group-2");
    expect(form().props("values")).toBeUndefined();
    await open("group-1");
    expect(form().props("values")).toEqual({ title: "Old" });
    form().vm.$emit("submit", { title: "Old" });
    form().vm.$emit("draft-change", { title: "New" });
    answer.resolve({ kind: "operation", response: { success: true, requestId: "req-9", data: { posted } } });
    await flushPromises();
    await open("group-2");
    await open("group-1");
    expect(form().props("values")).toEqual({ title: "New" });
    form().vm.$emit("submit", { title: "New" });
    await flushPromises();
    await open("group-2");
    await open("group-1");
    expect(form().props("values")).toBeUndefined();
  });
  it("opens a deferred direct-page entry after a slow (>120ms) present without ever opening a temporary drawer", async () => {
    vi.useFakeTimers();
    try {
      const entry = { available: true, title: "Packet", fields: [], stateVersion: 0,
        actions: [{ id: "compose", label: "Send", target: { kind: "page", page: "acme.task.page.compose" } }] };
      // Core answers a page target as a host target; the chat session's navigator opens it.
      const presentDeferred = deferred<unknown>();
      const invokeDeferred = deferred<unknown>();
      const port = fakePort({
        presentMessage: vi.fn(() => presentDeferred.promise),
        invokeAction: vi.fn(() => invokeDeferred.promise),
      });
      const navigate = vi.fn();
      const { wrapper, close } = render(port, { presentation: "page", deferOpen: true }, undefined, { navigate });
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(false);
      // Even when present() takes 400ms (>120ms), no temporary drawer opens.
      vi.advanceTimersByTime(400);
      await nextTick();
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(false);
      presentDeferred.resolve(entry);
      await flushPromises();
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(false);
      invokeDeferred.resolve({ kind: "host", target: entry.actions[0]!.target, payload: {} });
      await flushPromises();
      expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({ message: synthesized, actionId: "compose", conversationId: "group-1" }));
      expect(navigate).toHaveBeenCalledWith(expect.objectContaining({ pluginId: "acme.task", page: "acme.task.page.compose", conversationId: "group-1" }), {});
      expect(close).toHaveBeenCalledOnce();
      expect(wrapper.findComponent(FlarePluginView).exists()).toBe(false);
      for (const extra of [{ fields: [{ label: "Note", value: "x" }] }, { blocks: [{ kind: "text", text: "x" }] }, { inputs }, { menuActions: [{ id: "m", label: "M" }] }, { bundle: true }])
        expect(composerDirectPage({ ...entry, ...extra } as never)).toBeUndefined();
      for (const action of [{ confirm: "Sure?" }, { form: ["title"] }, { disabledReason: "Later" }, { target: { kind: "operation", operation: "acme.task.create" } }])
        expect(composerDirectPage({ ...entry, actions: [{ ...entry.actions[0], ...action }] } as never)).toBeUndefined();
      expect(composerDirectPage({ ...entry, actions: [...entry.actions, { id: "help", label: "Help" }] } as never)).toBeUndefined();
    } finally {
      vi.useRealTimers();
    }
  });
  it("opens the retry sheet once after a slow (>120ms) deferred present fails, then redirects on retry", async () => {
    vi.useFakeTimers();
    try {
      const entry = { available: true, title: "Packet", fields: [], stateVersion: 0,
        actions: [{ id: "compose", label: "Send", target: { kind: "page", page: "acme.task.page.compose" } }] };
      const pending = deferred<unknown>();
      const port = fakePort({
        presentMessage: vi.fn(() => pending.promise),
        invokeAction: vi.fn(async () => ({ kind: "host", target: entry.actions[0]!.target, payload: {} })),
      });
      const navigate = vi.fn();
      const { wrapper, close } = render(port, { presentation: "page", deferOpen: true }, undefined, { navigate });
      vi.advanceTimersByTime(350);
      await nextTick();
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(false);
      pending.resolve({ available: false, title: "Packet", fields: [], actions: [], unavailableReason: "catalog_unreachable", stateVersion: 0 });
      await flushPromises();
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(true);
      expect(wrapper.findComponent(FlareEmptyState).props("title")).toBe("Can't load this right now");
      const retryDeferred = deferred<unknown>();
      port.presentMessage.mockImplementationOnce(() => retryDeferred.promise);
      const retry = wrapper.findAllComponents(FlareButton).find(button => button.props("label") === "Retry")!;
      retry.vm.$emit("click");
      await nextTick();
      // While retrying from an already-shown error sheet, the sheet stays open showing loading instead of flickering.
      expect(wrapper.findComponent(FlareDrawer).props("open")).toBe(true);
      expect(wrapper.findComponent(FlareEmptyState).props("loading")).toBe(true);
      retryDeferred.resolve(entry);
      await flushPromises();
      expect(navigate).toHaveBeenCalledOnce();
      expect(close).toHaveBeenCalledOnce();
    } finally {
      vi.useRealTimers();
    }
  });
  it.each([undefined, "catalog_unreachable"])("shows loading and a useful retry state for an unreachable plugin (%s)", async (unavailableReason) => {
    const pending = deferred<unknown>();
    const port = fakePort({ presentMessage: vi.fn(() => pending.promise) });
    const { wrapper, close } = render(port, { presentation: "page" });
    expect(wrapper.findComponent(FlareEmptyState).props("loading")).toBe(true);
    expect(wrapper.findComponent(FlarePluginForm).exists()).toBe(false);
    pending.resolve({ available: false, title: "Task", fields: [], actions: [], unavailableReason, stateVersion: 0 });
    await flushPromises();
    expect(wrapper.findComponent(FlareEmptyState).props("title")).toBe("Can't load this right now");
    port.presentMessage.mockResolvedValueOnce(formView());
    const retry = wrapper.findAllComponents(FlareButton).find(button => button.props("label") === "Retry")!;
    expect(retry).toBeDefined();
    retry.vm.$emit("click");
    await flushPromises();
    expect(wrapper.findComponent(FlarePluginForm).exists()).toBe(true);
    expect(close).not.toHaveBeenCalled();
  });
  it("closes a definitely successful non-card action without manufacturing a posted event", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()), invokeAction: vi.fn(async () => ({ kind: "operation", response: { success: true, data: { ok: true } } })) });
    const { wrapper, onPosted, close } = render(port); await flushPromises();
    wrapper.getComponent(FlarePluginForm).vm.$emit("submit", { title: "Ship it" }); await flushPromises();
    expect(onPosted).not.toHaveBeenCalled(); expect(close).toHaveBeenCalledOnce(); expect(port.dispatch).not.toHaveBeenCalled();
  });
  it.each([
    { success: false, posted },
    { success: undefined, posted },
    { success: true, posted: { ...posted, conversationId: "other-chat" } },
    { success: true, posted: { ...posted, clientMsgId: "" } },
    { success: true, posted: { ...posted, serverMsgId: " " } },
  ])("keeps the composer open without a definite matching posted result: %j", async (response) => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()), invokeAction: vi.fn(async () => ({ kind: "operation", response: { success: response.success, data: { posted: response.posted } } })) });
    const { wrapper, onPosted, close } = render(port);
    await flushPromises();
    wrapper.getComponent(FlarePluginForm).vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(onPosted).not.toHaveBeenCalled();
    expect(close).not.toHaveBeenCalled();
  });

  it("draws a contribution without inputs embedded in the sheet and runs its keys", async () => {
    const port = fakePort({
      presentMessage: vi.fn(async () => ({ available: true, title: "Quick vote", fields: [{ label: "Question", value: "Lunch?" }], actions: [{ id: "send", label: "Send" }], stateVersion: 0 })),
      invokeAction: vi.fn(async () => ({ kind: "operation", response: { success: true, requestId: "req-7", data: { posted } } })),
    });
    const { wrapper, onPosted, close } = render(port);
    await flushPromises();
    expect(port.presentMessage).toHaveBeenCalledWith(expect.objectContaining({ message: synthesized, kind: "composer-action" }));
    const view = wrapper.getComponent(FlarePluginView);
    // Straight into the kit sheet: the kit's sheet insets, no wrapper of the host's own.
    expect(view.props()).toMatchObject({ embedded: true, inset: "sheet", settleToken: 0 });
    expect(view.element.parentElement?.classList.contains("core-plugin-entry__body")).toBe(false);
    expect(wrapper.findComponent(FlarePluginForm).exists()).toBe(false);
    view.vm.$emit("action", "send");
    await flushPromises();
    expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({ message: synthesized, actionId: "send", conversationId: "group-1", userGesture: true }));
    // Nothing is sent from here: the sheet names the card Core posted and closes; the card comes with the push.
    expect(onPosted).toHaveBeenCalledWith(posted);
    expect(port.dispatch).not.toHaveBeenCalled();
    expect(close).toHaveBeenCalledTimes(1);
  });

  it("collects a contribution's inputs with the kit form and submits them to the create action", async () => {
    const answer = deferred<unknown>();
    const port = fakePort({ presentMessage: vi.fn(async () => formView()), invokeAction: vi.fn(() => answer.promise) });
    const members = [{ userId: "u-1", name: "Ann" }];
    const { wrapper, onPosted, close } = render(port, {}, { members: () => members });
    await flushPromises();
    const form = () => wrapper.getComponent(FlarePluginForm);
    expect(wrapper.findComponent(FlarePluginView).exists()).toBe(false);
    expect(form().props("inputs").map((input: { id: string }) => input.id)).toEqual(["title", "assignees"]);
    expect(form().props("submitLabel")).toBe("Create");
    expect(form().props("members")).toBe(members);

    form().vm.$emit("submit", { title: "Ship it", assignees: ["u-1"] });
    await nextTick();
    expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({
      message: synthesized, actionId: "create", conversationId: "group-1", userGesture: true, formValues: { title: "Ship it", assignees: ["u-1"] },
    }));
    expect(form().props("busy")).toBe(true);
    answer.resolve({ kind: "operation", response: { success: true, requestId: "req-9", data: { posted } } });
    await flushPromises();
    expect(onPosted).toHaveBeenCalledWith(posted);
    expect(close).toHaveBeenCalledTimes(1);
  });

  it("keeps the form open with Core's errors, then with a refusal, clearing both when the next submit starts", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()) });
    port.invokeAction
      .mockResolvedValueOnce({ kind: "formErrors", errors: [{ input: "title", issue: "required" }] })
      .mockResolvedValueOnce({ kind: "operation", response: { success: false } })
      .mockImplementationOnce(() => new Promise(() => {}));
    const { wrapper, onPosted, close } = render(port);
    await flushPromises();
    const form = () => wrapper.getComponent(FlarePluginForm);
    form().vm.$emit("submit", { title: " " });
    await flushPromises();
    expect(form().props("errors")).toEqual([{ input: "title", issue: "required" }]);
    expect(form().props("busy")).toBe(false);
    form().vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(form().props("errors")).toEqual([]);
    expect(form().props("error")).toBeTruthy();
    form().vm.$emit("submit", { title: "Ship it" });
    await nextTick();
    expect(form().props("error")).toBeUndefined();
    expect(form().props("busy")).toBe(true);
    expect(onPosted).not.toHaveBeenCalled();
    expect(close).not.toHaveBeenCalled();
  });

  it("shows the plugin's own words for a refused form, else the generic refusal (R8, as cards and pages)", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()) });
    port.invokeAction
      .mockResolvedValueOnce({ kind: "operation", response: { success: false, data: { errorCode: "TASK_LIMIT" } }, message: "The group has too many open tasks" })
      .mockResolvedValueOnce({ kind: "operation", response: { success: false } });
    const { wrapper, close } = render(port);
    await flushPromises();
    const form = () => wrapper.getComponent(FlarePluginForm);
    form().vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(form().props("error")).toBe("The group has too many open tasks");
    form().vm.$emit("submit", { title: "Ship it" });
    await flushPromises();
    expect(form().props("error")).toBe("Plugin command rejected. Check permission and business state.");
    expect(close).not.toHaveBeenCalled();
  });

  it("shows what the document says besides the form above it, without its keys", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView({ blocks: [{ kind: "note", text: "Everyone in the group sees it" }] })) });
    const { wrapper } = render(port);
    await flushPromises();
    const preface = wrapper.getComponent(FlarePluginView);
    expect(preface.props()).toMatchObject({ embedded: true, inset: "sheetTop" });
    expect(preface.props("view")).toMatchObject({ blocks: [{ kind: "note" }], actions: [] });
    expect(wrapper.findComponent(FlarePluginForm).exists()).toBe(true);
  });

  it("asks first when the create action wants confirmation", async () => {
    const port = fakePort({
      presentMessage: vi.fn(async () => formView({ actions: [{ id: "create", label: "Publish", confirm: "Everyone will be notified", form: ["title"] }] })),
    });
    const { wrapper } = render(port);
    await flushPromises();
    wrapper.getComponent(FlarePluginForm).vm.$emit("submit", { title: "Notice" });
    await nextTick();
    expect(port.invokeAction).not.toHaveBeenCalled();
    const confirm = wrapper.getComponent(FlareDangerConfirm);
    expect(confirm.props("description")).toBe("Everyone will be notified");
    confirm.vm.$emit("confirm");
    await flushPromises();
    expect(port.invokeAction).toHaveBeenCalledWith(expect.objectContaining({ actionId: "create", formValues: { title: "Notice" } }));
  });

  it("settles a drawn view's key once its outcome is set, and stays open to say a refusal", async () => {
    const port = fakePort({
      presentMessage: vi.fn(async () => ({ available: true, title: "Quick vote", fields: [], actions: [{ id: "send", label: "Send" }], stateVersion: 0 })),
      invokeAction: vi.fn(async () => ({ kind: "operation", response: { success: false } })),
    });
    const { wrapper, close } = render(port);
    await flushPromises();
    const view = () => wrapper.getComponent(FlarePluginView);
    view().vm.$emit("action", "send");
    await flushPromises();
    expect(view().props()).toMatchObject({ settleToken: 1, busyActionId: undefined });
    expect(view().props("error")).toBeTruthy();
    expect(close).not.toHaveBeenCalled();
  });

  it("closes from the form's cancel, but not while a submit is in flight", async () => {
    const port = fakePort({ presentMessage: vi.fn(async () => formView()), invokeAction: vi.fn(() => new Promise(() => {})) });
    const { wrapper, close } = render(port);
    await flushPromises();
    wrapper.getComponent(FlarePluginForm).vm.$emit("submit", { title: "x" });
    await nextTick();
    wrapper.getComponent(FlarePluginForm).vm.$emit("cancel");
    expect(close).not.toHaveBeenCalled();
    const idle = render(fakePort({ presentMessage: vi.fn(async () => formView()) }));
    await flushPromises();
    idle.wrapper.getComponent(FlarePluginForm).vm.$emit("cancel");
    expect(idle.close).toHaveBeenCalledTimes(1);
  });
});

describe("composer menu exports", () => {
  it("still parse, lay out and route the IM SDK's menu", () => {
    const menu = parseComposerMenu({ tools: ["emoji", "attachments"], actions: [
      { id: "image", kind: "feature", featureKey: "chat.image", icon: "image", order: 10 },
      { ...item, icon: "task" },
    ] });
    expect(composerPanelActions(menu).map((action) => action.id)).toEqual(["image", "plugin:acme.task.create"]);
    const fallback = vi.fn();
    expect(routeComposerAction(menu, item.id, { features: {}, plugins: {}, fallback })).toBe(true);
    expect(fallback).toHaveBeenCalledWith(expect.objectContaining({ pluginId: "acme.task" }));
    expect(parseComposerMenu(null)).toBe(CLOSED_COMPOSER_MENU);
    expect(pluginPostedCard({ posted })).toEqual(posted);
    expect(pluginPostedCard({ posted: { conversationId: "group-1" } })).toBeNull();
    // A plugin's envelope is not something a client posts any more.
    expect(pluginPostedCard({ message: { pluginId: "acme.task" } })).toBeNull();
    expect(typeof useComposerMenu).toBe("function");
  });

  it("keeps an upgrade placeholder in the panel with its badge and routes it to the upgrade notice", () => {
    const menu = parseComposerMenu({ tools: ["attachments"], actions: [
      { ...item },
      { id: "plugin:acme.board.create", kind: "plugin", pluginId: "acme.board", contributionId: "acme.board.create", label: "Board",
        order: 20, upgrade: { minBuild: 41020 } },
      { id: "plugin:acme.relay.create", kind: "plugin", pluginId: "acme.relay", contributionId: "acme.relay.create", label: "Relay",
        order: 30, upgrade: { minBuild: "soon" } },
    ] });
    expect(menu.actions.map((action) => action.kind === "plugin" ? action.upgrade : undefined))
      .toEqual([undefined, { minBuild: 41020 }, {}]);
    const panel = composerPanelActions(menu, "Update needed");
    expect(panel.map((action) => (action as { badge?: string }).badge)).toEqual([undefined, "Update needed", "Update needed"]);
    expect(composerPanelActions(menu).some((action) => "badge" in action)).toBe(false);
    const fallback = vi.fn(), upgrade = vi.fn(), native = vi.fn();
    const routes = { features: {}, plugins: { "acme.board/acme.board.create": native }, fallback, upgrade };
    expect(routeComposerAction(menu, "plugin:acme.board.create", routes)).toBe(true);
    expect(upgrade).toHaveBeenCalledWith(expect.objectContaining({ pluginId: "acme.board", upgrade: { minBuild: 41020 } }));
    expect(native).not.toHaveBeenCalled();
    expect(fallback).not.toHaveBeenCalled();
    // Without an upgrade route a placeholder opens nothing, never its form.
    expect(routeComposerAction(menu, "plugin:acme.relay.create", { features: {}, plugins: {}, fallback })).toBe(false);
    expect(fallback).not.toHaveBeenCalled();
  });
});


it("offers a task editor slot only for an enabled declarative create action", async () => {
  const port = fakePort({ presentMessage: vi.fn(async () => formView()) });
  const entry = { ...item, pluginId: "plugin.task", contributionId: "plugin.task.compose" };
  const { wrapper } = mountWithSession(port, () => h(PluginComposerSheet, { item: entry, conversationId: "group-1" },
    { task: () => h("div", { "data-task-slot": "" }) }));
  await flushPromises();
  expect(wrapper.find("[data-task-slot]").exists()).toBe(true);
  expect(wrapper.findComponent(FlarePluginForm).exists()).toBe(false);
  expect(port.invokeAction).not.toHaveBeenCalled();
});
