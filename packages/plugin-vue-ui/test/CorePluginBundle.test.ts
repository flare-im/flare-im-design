/**
 * Web bundles in the Core plugin surfaces: a page whose view carries the engine's bundle marker opens in the kit's
 * bundle host; a page without it draws the declarative page and never tries a bundle; a bundle the bridge closes or the
 * engine fails to open falls back to the view already read; the session ends with the page.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, ref, type Component } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { FlarePluginBundleHost, FlarePluginPage, FlarePluginView } from "@flareim/design-vue";
import { useFlareI18nProvider } from "@flareim/design-vue/i18n";
import { createPluginBundleEventHub, type PluginBundlePort } from "@flareim/core-sdk/plugin-ui";
import { CorePluginMessage, CorePluginPage, PluginComposerSheet, corePluginBundleFailed, corePluginBundleGaveUp, corePluginBundleResultData, provideCorePluginHost, resetCorePluginBundleFailures, type CorePluginBundleHost, type CorePluginPageEntry, type CorePluginUiOptions } from "../src/index";
import { cardContent, fakePort, mountWithSession, unmountAll } from "./support";
import CorePluginBundle from "../src/CorePluginBundle.vue";

function navigateFrame(wrapper: ReturnType<typeof mount>, params: Record<string, unknown>): void {
  const source = (wrapper.get("iframe[data-bundle-frame]").element as HTMLIFrameElement).contentWindow as Window;
  window.dispatchEvent(new MessageEvent("message", {
    source, data: { bridge: 1, type: "request", id: "nav", method: "ui.navigate", params },
  }));
}

const root: CorePluginPageEntry = { pluginId: "plugin.task", page: "task.dashboard", title: "Tasks" };
const mounted: Array<{ unmount(): void }> = [];
afterEach(() => { mounted.splice(0).forEach((wrapper) => wrapper.unmount()); unmountAll(); resetCorePluginBundleFailures(); });

function bundlePort(open: PluginBundlePort["pluginBundleOpen"]): PluginBundlePort {
  return {
    pluginBundleOpen: vi.fn(open),
    pluginBundleBridge: vi.fn(async ({ envelope }) => {
      const message = JSON.parse(envelope);
      return { host: { id: message.id, method: message.method, params: message.params } };
    }),
    pluginBundleHostResult: vi.fn(async ({ id, result, error }) => ({
      envelope: JSON.stringify({ bridge: 1, id, type: "response", ...(error ? { error: { code: error } } : { result }) }),
    })),
    pluginBundleHostEvent: vi.fn(async () => ({ deliveries: [] })),
    pluginBundleClose: vi.fn(async () => ({ closed: true })),
  };
}

function render(bundles: CorePluginBundleHost, bundle = true, attachTo?: HTMLElement) {
  const port = { ...fakePort(), pluginPage: vi.fn(async () => ({ available: true, title: "Tasks", fields: [], actions: [], ...(bundle ? { bundle: true } : {}) })) };
  const Host = defineComponent({ setup() {
    provideCorePluginHost({ bundles });
    return () => h(CorePluginPage as Component, { root, port, platform: "web", loadFailedText: "failed" });
  } });
  const wrapper = mount(defineComponent({ setup() { useFlareI18nProvider("en-US"); return () => h(Host as Component); } }), { attachTo });
  mounted.push(wrapper);
  return { wrapper, port };
}

const opened = { sessionId: "s1", origin: "null", root: "https://plugin-sandbox.example.com/b/abc/", entry: "index.html", csp: "", hello: {} };

describe("CorePluginPage with web bundles", () => {
  it("keeps the bundle session when equivalent card props are rendered again", async () => {
    const port = bundlePort(async () => opened);
    const host: CorePluginBundleHost = { port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) };
    const renderCount = ref(0);
    const conversationId = ref("c1");
    const wrapper = mount(defineComponent({ setup() {
      useFlareI18nProvider("en-US");
      return () => h(CorePluginBundle, { host, pluginId: "plugin.task", contributionId: "task.card",
        presentation: "detail", conversation: { id: conversationId.value, type: "group" },
        args: { messageId: "card-1" }, class: `pass-${renderCount.value}` });
    } }));
    mounted.push(wrapper);
    await flushPromises();
    renderCount.value++;
    await flushPromises();
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);
    conversationId.value = "c2";
    await flushPromises();
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(2);
  });

  it("opens the bundle the page view marks as offered", async () => {
    const port = bundlePort(async () => opened);
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) });
    await flushPromises();
    expect(port.pluginBundleOpen).toHaveBeenCalledWith(expect.objectContaining({ pluginId: "plugin.task", contributionId: "task.dashboard", presentation: "page" }));
    const host = wrapper.getComponent(FlarePluginBundleHost);
    expect(host.props("files")).toBe("https://plugin-sandbox.example.com/b/abc/");
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
    wrapper.unmount();
    expect(port.pluginBundleClose).toHaveBeenCalledWith({ sessionId: "s1" });
  });

  it("draws the declarative page without trying a bundle when the view has no marker", async () => {
    const port = bundlePort(async () => opened);
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) }, false);
    await flushPromises();
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(false);
    expect(port.pluginBundleOpen).not.toHaveBeenCalled();
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
  });

  it.each([false, true])("opens another plugin's full page ID using its catalog variant (bundle: %s)", async (targetBundle) => {
    const port = bundlePort(async ({ pluginId }) => ({ ...opened, sessionId: pluginId }));
    const { wrapper, port: pagePort } = render({
      port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }), files: () => "about:blank",
    }, true, document.body);
    await flushPromises();
    pagePort.pluginPage.mockResolvedValueOnce({ available: true, title: "Target", fields: [], actions: [], bundle: targetBundle });
    navigateFrame(wrapper, { pluginId: "plugin.target", page: "plugin.target.page.home", arguments: { itemId: "a" } });
    await flushPromises();
    expect(port.pluginBundleHostResult).toHaveBeenCalledWith({ sessionId: "plugin.task", id: "nav", result: {} });
    expect(pagePort.pluginPage).toHaveBeenLastCalledWith(expect.objectContaining({
      pluginId: "plugin.target", page: "plugin.target.page.home", arguments: { itemId: "a" },
    }));
    if (targetBundle) expect(port.pluginBundleOpen).toHaveBeenLastCalledWith(expect.objectContaining({
      pluginId: "plugin.target", contributionId: "plugin.target.page.home",
    }));
    else expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
  });

  it("falls back to the view already read when the open fails", async () => {
    const port = bundlePort(async () => { throw new Error("sdk.plugin_bundle.unavailable"); });
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) });
    await flushPromises();
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
  });

  it("falls back when the bridge closes the page", async () => {
    const events = createPluginBundleEventHub();
    const port = bundlePort(async () => opened);
    const { wrapper, port: pagePort } = render({ port, events, theme: () => ({ mode: "dark" }) });
    await flushPromises();
    expect(events.announce({ sessionId: "s1", close: "withdrawn" })).toBe(true);
    await flushPromises();
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
  });

  it("opens a new digest after the prior bundle exhausted its retry budget", async () => {
    const port = bundlePort(async () => opened);
    const { wrapper } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) });
    await flushPromises();
    const frame = wrapper.getComponent(FlarePluginBundleHost);
    for (let attempt = 0; attempt < 3; attempt++) frame.vm.$emit("failed");
    await flushPromises();
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);

    const root = "https://plugin-sandbox.example.com/b/def/";
    const replacement = bundlePort(async () => ({ ...opened, sessionId: "s2", root }));
    const next = render({ port: replacement, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) });
    await flushPromises();
    expect(next.wrapper.getComponent(FlarePluginBundleHost).props("files")).toBe(root);
  });

  it("opens a locally offered bundle directly with zero pluginPage calls (port.pluginBundleOpenRequest)", async () => {
    const port = Object.assign(bundlePort(async () => opened), {
      pluginBundleOpenRequest: vi.fn(async () => ({ request: { pluginId: "plugin.task", contributionId: "task.dashboard" } })),
    });
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) });
    await flushPromises();
    expect(port.pluginBundleOpenRequest).toHaveBeenCalledTimes(1);
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(0);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(true);
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(false);
  });

  it("opens a locally offered bundle directly with zero pluginPage calls (host.bundleOffered)", async () => {
    const port = bundlePort(async () => opened);
    const bundleOffered = vi.fn(() => true);
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }), bundleOffered });
    await flushPromises();
    expect(bundleOffered).toHaveBeenCalledWith(expect.objectContaining({ presentation: "page", pluginId: "plugin.task", contributionId: "task.dashboard" }));
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(0);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(true);
  });

  it("loads declarative FlarePluginPage seamlessly when a local-first bundle falls back", async () => {
    const port = Object.assign(bundlePort(async () => { throw new Error("sdk.plugin_bundle.not_offered"); }), {
      pluginBundleOpenRequest: vi.fn(async () => ({ request: { pluginId: "plugin.task", contributionId: "task.dashboard" } })),
    });
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) }, false);
    await flushPromises();
    expect(port.pluginBundleOpenRequest).toHaveBeenCalledTimes(1);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(false);
  });

  it("loads declarative FlarePluginPage when local probe reports no bundle offered", async () => {
    const port = Object.assign(bundlePort(async () => opened), {
      pluginBundleOpenRequest: vi.fn(async () => ({})),
    });
    const { wrapper, port: pagePort } = render({ port, events: createPluginBundleEventHub(), theme: () => ({ mode: "light" }) }, false);
    await flushPromises();
    expect(port.pluginBundleOpenRequest).toHaveBeenCalledTimes(1);
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(1);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(0);
    expect(wrapper.findComponent(FlarePluginPage).exists()).toBe(true);
  });

  it("shows the gentle update banner on CorePluginPage and reloads the bundle when clicked", async () => {
    let openCount = 0;
    const port = bundlePort(async () => ({ ...opened, sessionId: `s-${++openCount}` }));
    const bundles: CorePluginBundleHost = {
      port,
      events: createPluginBundleEventHub(),
      theme: () => ({ mode: "light" }),
      bundleOffered: () => true,
      files: () => "about:blank",
    };
    const pagePort = { ...fakePort(), pluginPage: vi.fn(async () => ({ available: true, title: "Tasks", fields: [], actions: [] })) };
    const onRefreshUpdate = vi.fn();
    const Host = defineComponent({ setup() {
      provideCorePluginHost({ bundles });
      return () => h(CorePluginPage as Component, {
        root, port: pagePort, platform: "web", loadFailedText: "failed",
        bundleUpdateAvailable: true, onBundleRefreshUpdate: onRefreshUpdate,
      });
    } });
    const wrapper = mount(defineComponent({ setup() { useFlareI18nProvider("en-US"); return () => h(Host as Component); } }), { attachTo: document.body });
    mounted.push(wrapper);
    await flushPromises();
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(0);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);

    const frame = wrapper.get("iframe[data-bundle-frame]").element as HTMLIFrameElement;
    window.dispatchEvent(new MessageEvent("message", {
      source: frame.contentWindow as Window,
      data: { bridge: 1, id: "hello-1", type: "request", method: "host.hello", params: {} },
    }));
    await flushPromises();
    expect(wrapper.find("[data-bundle-update-banner]").exists()).toBe(true);
    await wrapper.get("[data-bundle-update-refresh]").trigger("click");
    await flushPromises();
    expect(onRefreshUpdate).toHaveBeenCalledTimes(1);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(2);
  });

  it("closes old bundle session, drops stale update_ready, and ignores stale probes on conversation switch", async () => {
    let openCount = 0;
    const events = createPluginBundleEventHub();
    const port = bundlePort(async () => ({ ...opened, sessionId: `s-${++openCount}` }));
    const resolvers: Array<(offered: boolean) => void> = [];
    const bundles: CorePluginBundleHost = {
      port,
      events,
      theme: () => ({ mode: "light" }),
      bundleOffered: vi.fn(() => new Promise<boolean>((resolve) => { resolvers.push(resolve); })),
      files: () => "about:blank",
    };
    const pagePort = { ...fakePort(), pluginPage: vi.fn(async () => ({ available: true, title: "Tasks", fields: [], actions: [] })) };
    const activeRoot = ref<CorePluginPageEntry>({ ...root, conversationId: "conv-a" });
    const Host = defineComponent({ setup() {
      provideCorePluginHost({ bundles });
      return () => h(CorePluginPage as Component, {
        root: activeRoot.value, port: pagePort, platform: "web", loadFailedText: "failed",
      });
    } });
    const wrapper = mount(defineComponent({ setup() { useFlareI18nProvider("en-US"); return () => h(Host as Component); } }), { attachTo: document.body });
    mounted.push(wrapper);
    await flushPromises();
    expect(resolvers).toHaveLength(1);

    // Switch conversation before conv-a probe finishes: conv-a probe is superseded.
    activeRoot.value = { ...root, conversationId: "conv-b" };
    await flushPromises();
    expect(resolvers).toHaveLength(2);
    // Resolving stale conv-a probe must NOT open conv-a.
    resolvers[0](true);
    await flushPromises();
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(0);

    // Resolving conv-b opens s-1 with 0 pluginPage calls.
    resolvers[1](true);
    await flushPromises();
    expect(pagePort.pluginPage).toHaveBeenCalledTimes(0);
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(1);
    const frameB = wrapper.get("iframe[data-bundle-frame]").element as HTMLIFrameElement;
    window.dispatchEvent(new MessageEvent("message", {
      source: frameB.contentWindow as Window,
      data: { bridge: 1, id: "hello-b", type: "request", method: "host.hello", params: {} },
    }));
    await flushPromises();
    events.announce({ sessionId: "s-1", envelope: JSON.stringify({ bridge: 1, type: "event", event: "bundle.update_ready", payload: { digest: "sha256:new" } }) });
    await flushPromises();
    expect(wrapper.find("[data-bundle-update-banner]").exists()).toBe(true);

    // Switch to conv-c: s-1 must be closed, its banner cleared, and late s-1 events ignored.
    activeRoot.value = { ...root, conversationId: "conv-c" };
    await flushPromises();
    expect(port.pluginBundleClose).toHaveBeenCalledWith({ sessionId: "s-1" });
    resolvers[2](true);
    await flushPromises();
    expect(port.pluginBundleOpen).toHaveBeenCalledTimes(2);
    const frameC = wrapper.get("iframe[data-bundle-frame]").element as HTMLIFrameElement;
    window.dispatchEvent(new MessageEvent("message", {
      source: frameC.contentWindow as Window,
      data: { bridge: 1, id: "hello-c", type: "request", method: "host.hello", params: {} },
    }));
    await flushPromises();
    events.announce({ sessionId: "s-1", envelope: JSON.stringify({ bridge: 1, type: "event", event: "bundle.update_ready", payload: { digest: "sha256:stale" } }) });
    await flushPromises();
    expect(wrapper.find("[data-bundle-update-banner]").exists()).toBe(false);
  });
});

describe("bundle failure budget", () => {
  it("gives up after three failures in a session", () => {
    expect(corePluginBundleFailed("a")).toBe(false);
    expect(corePluginBundleFailed("a")).toBe(false);
    expect(corePluginBundleFailed("a")).toBe(true);
    expect(corePluginBundleGaveUp("a")).toBe(true);
    expect(corePluginBundleGaveUp("b")).toBe(false);
  });

  it("reads a form's close result", () => {
    expect(corePluginBundleResultData({ operationResult: { data: { posted: 1 } } })).toEqual({ posted: 1 });
    expect(corePluginBundleResultData({ data: { posted: 2 } })).toEqual({ posted: 2 });
    expect(corePluginBundleResultData("x")).toBe("x");
  });
});

describe("forms and card details with web bundles", () => {
  const bundles = () => ({ port: bundlePort(async () => opened), events: createPluginBundleEventHub(), theme: () => ({ mode: "light" as const }) });
  const item = { id: "plugin:acme.task.create", kind: "plugin" as const, pluginId: "acme.task", contributionId: "acme.task.create", label: "Task", order: 1 };
  const form = (bundle: boolean) => ({ available: true, title: "New task", fields: [], actions: [], stateVersion: 0, ...(bundle ? { bundle: true } : {}) });

  it("tries a bundle for a '+' form only when its presented view is marked", async () => {
    for (const marked of [true, false]) {
      const host = bundles();
      const port = fakePort({ presentMessage: vi.fn(async () => form(marked)) });
      const { wrapper } = mountWithSession(port, () => h(PluginComposerSheet, { item, conversationId: "group-1" }), undefined, { plugin: { bundles: host } });
      await flushPromises();
      expect(port.presentMessage).toHaveBeenCalledTimes(1);
      expect(host.port.pluginBundleOpen).toHaveBeenCalledTimes(marked ? 1 : 0);
      expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(marked);
    }
  });

  it("opens a card's 'view all' as a bundle only when the card is marked", async () => {
    const envelope = { pluginId: "acme.poll", contributionId: "acme.poll.card", schemaVersion: 1, summary: "Lunch?", payload: {} };
    for (const marked of [true, false]) {
      const host = bundles();
      const port = fakePort({ presentMessage: vi.fn(async () => ({ available: true, title: "Lunch?", fields: [], actions: [], detail: true, stateVersion: 1, ...(marked ? { bundle: true } : {}) })),
        pluginDetail: vi.fn(async () => ({ available: true, title: "All", fields: [], actions: [] })) });
      const { wrapper } = mountWithSession(port, () => h(CorePluginMessage, { content: cardContent(envelope), messageId: "srv-1" }), undefined, { plugin: { bundles: host } });
      await flushPromises();
      wrapper.getComponent(FlarePluginView).vm.$emit("openDetail");
      await flushPromises();
      expect(host.port.pluginBundleOpen).toHaveBeenCalledTimes(marked ? 1 : 0);
      expect(port.pluginDetail).toHaveBeenCalledTimes(marked ? 0 : 1);
    }
  });

  const pollCard = { pluginId: "acme.poll", contributionId: "acme.poll.card", schemaVersion: 1, summary: "Lunch?", payload: {} };
  const markedPort = () => fakePort({ presentMessage: vi.fn(async () => ({ available: true, title: "Lunch?", fields: [], actions: [], detail: true, stateVersion: 1, bundle: true })) });

  it("tells a card's detail bundle the conversation type the host provided, and an empty one without it", async () => {
    const cases: Array<[CorePluginUiOptions["conversationType"], string]> = [["group", "group"], [() => "single", "single"], [undefined, ""]];
    for (const [conversationType, expected] of cases) {
      const host = bundles();
      const { wrapper } = mountWithSession(markedPort(), () => h(CorePluginMessage, { content: cardContent(pollCard), messageId: "srv-1" }), undefined,
        { plugin: { bundles: host }, options: conversationType ? { conversationType } : {} });
      await flushPromises();
      wrapper.getComponent(FlarePluginView).vm.$emit("openDetail");
      await flushPromises();
      expect(host.port.pluginBundleOpen).toHaveBeenCalledWith(expect.objectContaining({
        presentation: "detail", conversation: { id: "conv-1", type: expected },
      }));
    }
  });

  it("hands a detail bundle's navigation to a page to the host's openPage, and keeps the sheet open", async () => {
    const opened: CorePluginPageEntry[] = [];
    const host = bundles();
    const { wrapper } = mountWithSession(markedPort(), () => h(CorePluginMessage, { content: cardContent(pollCard), messageId: "srv-1" }), undefined,
      { plugin: { bundles: host }, options: { openPage: (entry) => opened.push(entry) } });
    await flushPromises();
    wrapper.getComponent(FlarePluginView).vm.$emit("openDetail");
    await flushPromises();
    const prepare = wrapper.getComponent(FlarePluginBundleHost).props("prepareNavigation")!;
    prepare({ pluginId: "plugin.target", page: "plugin.target.page.home", arguments: { itemId: "a" } })?.();
    expect(prepare({ bundleRoute: "/inner" })).toBeUndefined();
    await flushPromises();
    expect(opened).toEqual([{ pluginId: "plugin.target", page: "plugin.target.page.home", title: "", args: { itemId: "a" }, conversationId: "conv-1" }]);
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(true);
  });

  it("declines a detail bundle's navigation without openPage", async () => {
    const host = bundles();
    const { wrapper } = mountWithSession(markedPort(), () => h(CorePluginMessage, { content: cardContent(pollCard), messageId: "srv-1" }), undefined,
      { plugin: { bundles: host } });
    await flushPromises();
    wrapper.getComponent(FlarePluginView).vm.$emit("openDetail");
    await flushPromises();
    const prepare = wrapper.getComponent(FlarePluginBundleHost).props("prepareNavigation")!;
    expect(prepare({ pluginId: "plugin.target", page: "plugin.target.page.home" })).toBeUndefined();
    expect(wrapper.findComponent(FlarePluginBundleHost).exists()).toBe(true);
  });
});
