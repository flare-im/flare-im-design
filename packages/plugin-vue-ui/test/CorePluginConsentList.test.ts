import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, shallowRef } from "vue";
import { flushPromises, mount } from "@vue/test-utils";
import { FlareEmptyState, FlareSettingsList, FlareUiProvider } from "@flareim/design-vue";
import ConsentList, { type CorePluginConsentPort } from "../src/CorePluginConsentList.vue";

const texts = {
  grantedAt: (time: string) => "Allowed " + time, locationCoarse: "Approximate", locationFine: "Precise", locationUnknown: "Unknown location",
  callAudio: "Audio", callScreen: "Screen", callUnknown: "Unknown call",
  notice: "Only what this device remembers.", allowed: "Allowed", empty: "No saved permissions", emptyHint: "One-time permissions are not kept.",
  revokeTitle: "Revoke permission", revokeDescription: "Ask again next time", revoke: "Revoke", revokeShort: "Undo", failed: "Could not update permissions",
};
const consent = { pluginId: "test.demo", capability: "documentCapture", level: 0 };
const mounted: ReturnType<typeof mount>[] = [];
afterEach(() => { mounted.splice(0).forEach(w => w.unmount()); });
function render(initial: CorePluginConsentPort | null) {
  const port = shallowRef(initial);
  const wrapper = mount(defineComponent({ setup: () => () => h(FlareUiProvider, { locale: "en-US" }, {
    default: () => h(ConsentList, { port: port.value, texts, pluginName: () => "Demo" }),
  }) }), { attachTo: document.body });
  mounted.push(wrapper);
  return { wrapper, port };
}
function deferred<T>() {
  let resolve!: (value: T) => void;
  const promise = new Promise<T>(yes => { resolve = yes; });
  return { promise, resolve };
}
function clickDialogAction() {
  const dialog = document.querySelector('[role="dialog"]')!;
  const button = [...dialog.querySelectorAll<HTMLButtonElement>('button')].find(b => b.textContent?.trim() === texts.revoke)!;
  button.click();
}

describe("CorePluginConsentList recovery", () => {
  it("describes actual scopes, marks missing levels and only formats valid grant times", async () => {
    const consents = [
      { pluginId: "a", capability: "locationOnce", level: 1, grantedAtMs: Date.UTC(2025, 5, 2) },
      { pluginId: "b", capability: "locationOnce", grantedAtMs: -1 },
      { pluginId: "c", capability: "rtcSession", level: 0 },
      { pluginId: "d", capability: "rtcSession", level: 2 },
      { pluginId: "e", capability: "rtcSession", level: 9 },
    ];
    const { wrapper } = render({ capabilityConsents: async () => ({ consents }), revokeCapabilityConsent: vi.fn() });
    await flushPromises();
    const groups = wrapper.getComponent(FlareSettingsList).props("sections");
    expect(groups.map(g => g.items[0].sub)).toEqual(["Precise", "Unknown location", "Audio", "Screen", "Unknown call"]);
    expect(groups[0].footer).toMatch(/^Allowed .*2025/);
    expect(groups.slice(1).every(group => !group.footer)).toBe(true);
  });

  it("shows loading while the SDK is starting and reads when its port arrives", async () => {
    const { wrapper, port } = render(null);
    expect(wrapper.getComponent(FlareEmptyState).props("loading")).toBe(true);
    const capabilityConsents = vi.fn(async () => ({ consents: [] }));
    port.value = { capabilityConsents, revokeCapabilityConsent: vi.fn() };
    await flushPromises();
    expect(capabilityConsents).toHaveBeenCalledOnce();
    expect(wrapper.text()).toContain(texts.empty);
  });

  it("offers retry after a read fails without reporting an empty permission list", async () => {
    const capabilityConsents = vi.fn().mockRejectedValueOnce(new Error("private transport detail")).mockResolvedValueOnce({ consents: [consent] });
    const { wrapper } = render({ capabilityConsents, revokeCapabilityConsent: vi.fn() });
    await flushPromises();
    expect(wrapper.text()).toContain(texts.failed);
    expect(wrapper.text()).not.toContain(texts.empty);
    expect(wrapper.text()).not.toContain("private transport detail");
    const retry = wrapper.findAll("button").find(b => b.text() === "Retry")!;
    expect(retry).toBeDefined();
    await retry.trigger("click"); await flushPromises();
    expect(wrapper.getComponent(FlareSettingsList).props("sections")[0].items).toHaveLength(1);
  });

  it("keeps a failed revoke open for retry and only removes the grant after success", async () => {
    let revoked = false;
    const capabilityConsents = vi.fn(async () => ({ consents: revoked ? [] : [consent] }));
    const revokeCapabilityConsent = vi.fn().mockRejectedValueOnce(new Error("private revocation detail")).mockImplementationOnce(async () => { revoked = true; return {}; });
    const { wrapper } = render({ capabilityConsents, revokeCapabilityConsent });
    await flushPromises();
    const list = wrapper.getComponent(FlareSettingsList);
    list.vm.$emit("select", list.props("sections")[0].items[0]); await flushPromises();
    clickDialogAction(); await flushPromises();
    expect(document.querySelector('[role="dialog"]')?.textContent).toContain(texts.failed);
    expect(document.body.textContent).not.toContain("private revocation detail");
    expect(capabilityConsents).toHaveBeenCalledTimes(1);
    expect(wrapper.getComponent(FlareSettingsList).props("sections")[0].items).toHaveLength(1);
    clickDialogAction(); await flushPromises();
    expect(revokeCapabilityConsent).toHaveBeenCalledTimes(2);
    expect(revokeCapabilityConsent).toHaveBeenLastCalledWith({ pluginId: consent.pluginId, capability: consent.capability });
    expect(document.querySelector('[role="dialog"]')).toBeNull();
    expect(wrapper.text()).toContain(texts.empty);
  });

  it("ignores a read from a replaced port", async () => {
    const old = deferred<Record<string, unknown>>();
    const { wrapper, port } = render({ capabilityConsents: () => old.promise, revokeCapabilityConsent: vi.fn() });
    port.value = { capabilityConsents: vi.fn(async () => ({ consents: [] })), revokeCapabilityConsent: vi.fn() };
    await flushPromises(); old.resolve({ consents: [consent] }); await flushPromises();
    expect(wrapper.text()).toContain(texts.empty);
    expect(wrapper.findComponent(FlareSettingsList).exists()).toBe(false);
  });
});

describe("CorePluginConsentList layout", () => {
  it("heads the rows with the notice and 已允许, each row a capability tile, the plugin, what it may use and 收回", async () => {
    const location = { pluginId: "test.map", capability: "locationOnce", level: 1 };
    const { wrapper } = render({ capabilityConsents: vi.fn(async () => ({ consents: [location] })), revokeCapabilityConsent: vi.fn() });
    await flushPromises();
    expect(wrapper.get(".flare-settings-notice").text()).toBe(texts.notice);
    expect(wrapper.get(".flare-section-title").text()).toBe(texts.allowed);
    const row = wrapper.getComponent(FlareSettingsList).props("sections")[0].items[0];
    expect(row).toMatchObject({ label: "Demo", icon: "location", tile: true, detail: texts.revokeShort });
    expect(wrapper.get(".flare-icon-tile").attributes("data-tile-tone")).toBe("red");
    expect(wrapper.get(".flare-settings__sub").text()).toBe(row.sub);
  });

  it("keeps the notice over the empty state and says why it is empty", async () => {
    const { wrapper } = render({ capabilityConsents: vi.fn(async () => ({ consents: [] })), revokeCapabilityConsent: vi.fn() });
    await flushPromises();
    expect(wrapper.get(".flare-settings-notice").text()).toBe(texts.notice);
    expect(wrapper.getComponent(FlareEmptyState).props()).toMatchObject({ icon: "admin", title: texts.empty, description: texts.emptyHint });
  });
});
