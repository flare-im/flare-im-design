import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, ref } from "vue";
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { FlareButton, FlareModal, FlarePluginView } from "@flareim/design-vue";
import { useFlareI18nProvider } from "@flareim/design-vue/i18n";
import { createPluginBundleEventHub, type PluginBundlePort, type PluginUiPort } from "@flareim/core-sdk/plugin-ui";
import { CorePluginCapabilityHost, CorePluginPage, createCorePluginCapabilityRequestFeed, type CorePluginHost } from "../src";
import FlareSealedPanel from "../src/FlareSealedPanel.vue";
import { deferred, fakePort } from "./support";

enableAutoUnmount(afterEach);
const caller = { pluginId: "plugin.caller", page: "plugin.caller.page.home", title: "Caller", conversationId: "conv-1" };
const provider = { pluginId: "plugin.provider", page: "plugin.provider.page.entry" };
const flowId = "18f24eb9-239e-42db-9874-f3330e33b610";
const other = "655e8836-a18d-4dde-98b8-3fa18fd57511";
const third = "ce338eee-abde-4449-b630-40573d250c55";
const fourth = "0078b3c0-8be0-4e8b-9a64-503e55c94e71";

function render({ port, host = {}, complete = vi.fn(async () => {}), hub = createCorePluginCapabilityRequestFeed() }:
  { port: PluginUiPort; host?: CorePluginHost; complete?: (requestId: number, result: Record<string, unknown>) => Promise<void>;
    hub?: ReturnType<typeof createCorePluginCapabilityRequestFeed> }) {
  const sourceKey = ref(0);
  const pluginIdentity = vi.fn(async () => ({ name: "Provider", icon: "file" }));
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => [
      h(CorePluginPage, { key: sourceKey.value, root: caller, port, platform: "web", host, loadFailedText: "Unavailable" }),
      h(CorePluginCapabilityHost, { requests: hub.requests, complete, pluginIdentity,
        flows: { port, platform: "web", host } }),
    ];
  } }), { attachTo: document.body });
  return { wrapper, sourceKey, complete, pluginIdentity, hub };
}
function open(hub: ReturnType<typeof createCorePluginCapabilityRequestFeed>, requestId = 10, id = flowId, parentFlowId: string | null = null) {
  hub.announce({ requestId, method: "openFlow", request: {
    ...provider, flowId: id, locale: "en-US", conversationId: "conv-1", parentFlowId, arguments: { flowId: id, input: { token: "reference" } },
  } });
}
function close(hub: ReturnType<typeof createCorePluginCapabilityRequestFeed>, id = flowId) {
  hub.announce({ requestId: 10, method: "closeFlow", request: { flowId: id } });
}
function page(bundle = false) {
  return { available: true, title: "Entry", fields: [], actions: [{ id: "approve", label: "Approve" }], bundle };
}

describe("plugin flow modal stack", () => {
  it("answers a declared entry action through the sealed PIN panel without passing its PIN to the page", async () => {
    const hub = createCorePluginCapabilityRequestFeed();
    const outcome = deferred<unknown>();
    const prompt = "Verify with your PIN";
    const invokePageAction = vi.fn(async (_request: Parameters<PluginUiPort["invokePageAction"]>[0]) => {
      hub.announce({ requestId: 21, method: "collectSealed", request: { pluginId: provider.pluginId, kind: "pin", prompt } });
      return outcome.promise;
    });
    const port = { ...fakePort(), invokePageAction, pluginPage: vi.fn(async () => ({
      ...page(), actions: [{ id: "approve", label: "Approve", target: { kind: "operation", operation: "plugin.provider.approve" } }],
    })) };
    let valueAtReply: string | undefined;
    const complete = vi.fn(async (_id: number, _result: Record<string, unknown>) => {
      valueAtReply = document.querySelector<HTMLInputElement>(".flare-sealed input")?.value;
      outcome.resolve({ kind: "operation", response: { success: true } });
    });
    const { wrapper } = render({ port, hub, complete });
    open(hub);
    await flushPromises();
    wrapper.findAllComponents(FlarePluginView).at(-1)!.vm.$emit("action", "approve", {});
    await flushPromises();
    expect(invokePageAction).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ ...provider, flowId, actionId: "approve" }));
    expect(invokePageAction.mock.calls[0]?.[0]).not.toHaveProperty("formValues");
    const panel = wrapper.getComponent(FlareSealedPanel);
    expect(panel.props()).toMatchObject({ pluginName: "Provider", pluginIcon: "file", kind: "pin", prompt });
    for (const digit of ["1", "2", "3", "4", "5", "6"]) {
      await panel.findAllComponents(FlareButton).find(button => button.props("label") === digit)!.trigger("click");
    }
    await panel.findAllComponents(FlareButton).find(button => button.props("label") === "Confirm")!.trigger("click");
    await flushPromises();
    expect(complete).toHaveBeenCalledExactlyOnceWith(21, { secret: "123456" });
    expect(valueAtReply).toBe("");
    expect(wrapper.findComponent(FlareSealedPanel).exists()).toBe(false);
    expect(wrapper.findAllComponents(FlareModal)).toHaveLength(1);
  });

  it("reads the declared entry and closes on its complete action, then follows the caller continuation", async () => {
    const hub = createCorePluginCapabilityRequestFeed();
    const outcome = deferred<unknown>();
    const invokePageAction = vi.fn(async (request: Record<string, unknown>) => {
      if (request.actionId === "approve" && request.flowId === flowId) {
        outcome.resolve({ kind: "flow", result: { status: "completed", output: { reference: "ok" } }, next: {
          kind: "host", target: { kind: "page", page: "plugin.caller.page.finish" }, payload: { reference: "ok" }, conversationId: "conv-1",
        } });
        return { kind: "flowComplete", result: { status: "completed" } };
      }
      open(hub);
      return outcome.promise;
    });
    const port = { ...fakePort(), invokePageAction, pluginPage: vi.fn(async (request: Record<string, unknown>) => ({
      ...page(), actions: request.flowId ? [{ id: "approve", label: "Approve", target: { kind: "complete" } }]
        : [{ id: "start", label: "Start", target: { kind: "flow", pluginId: "@provider", flow: "flow.check" } }],
    })) };
    const { wrapper, complete, pluginIdentity } = render({ port, hub });
    await flushPromises();
    wrapper.getComponent(FlarePluginView).vm.$emit("action", "start", {});
    await flushPromises();
    expect(wrapper.getComponent(FlareModal).props("title")).toBe("Provider");
    expect(pluginIdentity).toHaveBeenCalledWith(provider.pluginId, "en-US");
    expect(port.pluginPage).toHaveBeenCalledWith(expect.objectContaining({
      ...provider, flowId, conversationId: "conv-1", arguments: { flowId, input: { token: "reference" } },
    }));
    expect(complete).not.toHaveBeenCalled();
    wrapper.findAllComponents(FlarePluginView).at(-1)!.vm.$emit("action", "approve", {});
    await flushPromises();
    expect(invokePageAction).toHaveBeenLastCalledWith(expect.objectContaining({ ...provider, flowId, actionId: "approve" }));
    expect(port.pluginPage).toHaveBeenLastCalledWith(expect.objectContaining({
      pluginId: caller.pluginId, page: "plugin.caller.page.finish", conversationId: "conv-1", arguments: { reference: "ok" },
    }));
    expect(wrapper.findComponent(FlareModal).exists()).toBe(false);
    expect(complete).not.toHaveBeenCalled();
  });

  it("deduplicates an open, cancels exactly once, and ignores late opens and close notices", async () => {
    const port = { ...fakePort(), pluginPage: vi.fn(async () => page()) };
    const { wrapper, hub, complete } = render({ port });
    open(hub);
    open(hub);
    await flushPromises();
    expect(wrapper.findAllComponents(FlareModal)).toHaveLength(1);
    wrapper.getComponent(FlareModal).vm.$emit("close");
    await flushPromises();
    open(hub);
    close(hub);
    close(hub);
    await flushPromises();
    expect(wrapper.findAllComponents(FlareModal)).toHaveLength(0);
    expect(complete).toHaveBeenCalledExactlyOnceWith(10, { cancelled: true });
  });

  it("holds three nested layers, declines a fourth, and closes only the requested branch", async () => {
    const port = { ...fakePort(), pluginPage: vi.fn(async () => page()) };
    const { wrapper, hub, complete } = render({ port });
    open(hub);
    open(hub, 11, other, flowId);
    open(hub, 12, third, other);
    open(hub, 13, fourth, third);
    await flushPromises();
    expect(wrapper.findAllComponents(FlareModal).map(modal => modal.props("dismissible"))).toEqual([false, false, true]);
    expect(complete).toHaveBeenCalledExactlyOnceWith(13, { unavailable: true });
    close(hub, other);
    close(hub, other);
    await flushPromises();
    expect(wrapper.findAllComponents(FlareModal)).toHaveLength(1);
    expect(complete).toHaveBeenCalledTimes(1);
  });

  it("reports an entry read failure as unavailable and closes the modal", async () => {
    const port = { ...fakePort(), pluginPage: vi.fn(async (request: Record<string, unknown>) => {
      if (request.flowId) throw new Error("Unavailable");
      return page();
    }) };
    const { wrapper, hub, complete } = render({ port });
    open(hub);
    await flushPromises();
    expect(wrapper.findComponent(FlareModal).exists()).toBe(false);
    expect(complete).toHaveBeenCalledExactlyOnceWith(10, { unavailable: true });
  });

  it("forwards bundle flow.start and flow.complete, and delivers flow.result after a new hello and subscription", async () => {
    const hub = createCorePluginCapabilityRequestFeed();
    const events = createPluginBundleEventHub();
    const start = deferred<Record<string, unknown>>();
    const recovered = { bridge: 1, type: "event", event: "flow.result", payload: { status: "cancelled" } };
    let sequence = 0;
    const engine: PluginBundlePort = {
      pluginBundleOpen: vi.fn(async request => ({
        sessionId: request.flowId ? "provider" : `caller-${++sequence}`,
        origin: "null", root: "https://example.test/", entry: "index.html", csp: "", hello: {},
      })),
      pluginBundleBridge: vi.fn(async ({ sessionId, envelope }) => {
        const request = JSON.parse(envelope);
        const response = (result: unknown) => ({ envelope: JSON.stringify({ bridge: 1, type: "response", id: request.id, result }) });
        if (request.method === "flow.start") { open(hub); return start.promise; }
        if (request.method === "flow.complete") {
          expect(sessionId).toBe("provider");
          expect(request.params).toEqual({ output: { reference: "ok" } });
          start.resolve({ envelope: JSON.stringify({ bridge: 1, type: "response", id: "start", result: { status: "completed", output: { reference: "ok" } } }) });
          return response({});
        }
        if (request.method === "events.subscribe" && sessionId === "caller-2") {
          events.announce({ sessionId, envelope: JSON.stringify(recovered) });
        }
        return response({});
      }),
      pluginBundleHostResult: vi.fn(async () => ({})),
      pluginBundleHostEvent: vi.fn(async () => ({ deliveries: [] })),
      pluginBundleClose: vi.fn(async () => ({})),
    };
    const port = { ...fakePort(), pluginPage: vi.fn(async () => page(true)) };
    const { wrapper, sourceKey, complete } = render({ port, hub, host: {
      bundles: { port: engine, events, theme: () => ({ mode: "light" }), files: () => "about:blank" },
    } });
    function request(frame: HTMLIFrameElement, id: string, method: string, params: unknown = {}) {
      window.dispatchEvent(new MessageEvent("message", { source: frame.contentWindow as Window,
        data: { bridge: 1, type: "request", id, method, params } }));
    }
    const callerFrame = () => wrapper.get<HTMLIFrameElement>("iframe").element;
    await flushPromises();
    const callerReply = vi.spyOn(callerFrame().contentWindow!, "postMessage");
    request(callerFrame(), "hello", "host.hello");
    await flushPromises();
    request(callerFrame(), "start", "flow.start", { pluginId: "@provider", flow: "flow.check" });
    await flushPromises();
    expect(engine.pluginBundleOpen).toHaveBeenLastCalledWith(expect.objectContaining({
      flowId, pluginId: provider.pluginId, contributionId: provider.page, presentation: "page", conversation: { id: "conv-1", type: "" },
    }));
    const frame = document.querySelector<HTMLIFrameElement>(".flare-plugin-flow-content iframe")!;
    request(frame, "provider-hello", "host.hello");
    await flushPromises();
    request(frame, "complete", "flow.complete", { output: { reference: "ok" } });
    await flushPromises();
    expect(callerReply).toHaveBeenCalledWith(expect.objectContaining({
      id: "start", result: { status: "completed", output: { reference: "ok" } },
    }), "*");
    close(hub);
    await flushPromises();
    expect(wrapper.findAllComponents(FlareModal).some(modal => modal.props("open"))).toBe(false);
    expect(complete).not.toHaveBeenCalled();
    sourceKey.value++;
    await flushPromises();
    const resumed = vi.spyOn(callerFrame().contentWindow!, "postMessage");
    request(callerFrame(), "hello-again", "host.hello");
    await flushPromises();
    request(callerFrame(), "listen", "events.subscribe", { topics: ["flow.result"] });
    await flushPromises();
    expect(resumed).toHaveBeenCalledWith(recovered, "*");
  });
});
