// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import type { FlareConnectionStatus } from "../../utils/connectionNotice";
import FlareConnectionNotice from "./FlareConnectionNotice.vue";

let host: ReturnType<typeof mount> | undefined;
beforeEach(() => {
  vi.useFakeTimers();
  vi.setSystemTime(1_000_000);
});
afterEach(() => {
  host?.unmount();
  host = undefined;
  vi.useRealTimers();
});

function mountNotice(status: FlareConnectionStatus | null, listeners: Record<string, () => void> = {}, locale: "zh-CN" | "en-US" = "zh-CN") {
  const current = ref(status);
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider(locale);
      return () => h(FlareConnectionNotice as Component, { status: current.value, ...listeners });
    },
  }), { attachTo: document.body });
  return { current, root: () => host!.find(".flare-connection-notice") };
}

const bannerText = () => host!.find(".flare-status-banner__text").text();
const banner = () => host!.find(".flare-status-banner");
const spoken = () => host!.find(".flare-connection-notice__spoken").text();

describe("FlareConnectionNotice", () => {
  it("draws nothing for a short drop and raises the offline strip after five seconds", async () => {
    const { current } = mountNotice({ phase: "online", quality: "poor" });
    expect(banner().exists()).toBe(false);
    current.value = { phase: "waitingForNetwork" };
    await nextTick();
    await vi.advanceTimersByTimeAsync(4900);
    expect(banner().exists()).toBe(false);
    await vi.advanceTimersByTimeAsync(100);
    expect(bannerText()).toBe("网络不可用，可查看本机消息，新消息会在联网后发出");
    expect(spoken()).toBe("网络不可用，可查看本机消息，新消息会在联网后发出");
    // Only the notice's own live region speaks; the strip is not a second one.
    expect(banner().attributes("role")).toBeUndefined();
    current.value = { phase: "syncing" };
    await nextTick();
    expect(banner().exists()).toBe(false);
  });

  it("never draws a strip for a sync: the title slot's label says it", async () => {
    const { current } = mountNotice({ phase: "syncing", progress: 0.42 });
    await vi.advanceTimersByTimeAsync(5000);
    expect(banner().exists()).toBe(false);
    current.value = { phase: "online" };
    await nextTick();
    expect(banner().exists()).toBe(false);
  });

  it("raises the unstable strip at the second failed round and retries through the host", async () => {
    const retry = vi.fn();
    const { current } = mountNotice({ phase: "reconnecting", attempt: 1 }, { onRetry: retry });
    expect(banner().exists()).toBe(false);
    current.value = { phase: "reconnecting", attempt: 2, nextRetryAt: Date.now() + 3000 };
    await nextTick();
    expect(bannerText()).toBe("网络不太稳定，正在重试，消息会在恢复后发出");
    const button = host!.find(".flare-status-banner__action");
    expect(button.text()).toBe("重试");
    await button.trigger("click");
    expect(retry).toHaveBeenCalledTimes(1);
    // Once up it stays for the rest of the outage, words and action included.
    current.value = { phase: "switching" };
    await nextTick();
    expect(bannerText()).toBe("网络不太稳定，正在重试，消息会在恢复后发出");
    current.value = { phase: "online" };
    await nextTick();
    expect(banner().exists()).toBe(false);
  });

  it("draws an action only while the host listens for it", () => {
    mountNotice({ phase: "serviceUnavailable" });
    expect(bannerText()).toBe("服务暂时不可用，正在自动恢复");
    expect(host!.find(".flare-status-banner__action").exists()).toBe(false);
  });

  it("offers the way back each action required needs", async () => {
    const signIn = vi.fn();
    const update = vi.fn();
    const { current } = mountNotice({ phase: "actionRequired", reason: "kicked" }, { onSignIn: signIn, onUpdate: update });
    expect(bannerText()).toBe("已在其他设备登录");
    expect(banner().classes()).toContain("flare-status-banner--danger");
    await host!.find(".flare-status-banner__action").trigger("click");
    expect(signIn).toHaveBeenCalledTimes(1);
    current.value = { phase: "actionRequired", reason: "upgradeRequired" };
    await nextTick();
    expect(bannerText()).toBe("需要更新后才能继续使用");
    expect(host!.find(".flare-status-banner__action").text()).toBe("立即更新");
    await host!.find(".flare-status-banner__action").trigger("click");
    expect(update).toHaveBeenCalledTimes(1);
    current.value = { phase: "actionRequired", reason: "appUnavailable" };
    await nextTick();
    expect(bannerText()).toBe("服务已暂停");
    expect(host!.find(".flare-status-banner__action").exists()).toBe(false);
  });

  it("wears the development mode badge in every phase and speaks English when the host does", async () => {
    const { current } = mountNotice({ phase: "online", developmentMode: true }, {}, "en-US");
    expect(banner().exists()).toBe(false);
    expect(host!.find(".flare-connection-notice__badge").text()).toBe("Development mode");
    current.value = { phase: "serviceUnavailable", developmentMode: true };
    await nextTick();
    expect(bannerText()).toBe("Service temporarily unavailable. Recovering automatically.");
    current.value = { phase: "serviceUnavailable" };
    await nextTick();
    expect(host!.find(".flare-connection-notice__badge").exists()).toBe(false);
  });
});
