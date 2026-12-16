// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import type { FlareConnectionStatus } from "../../utils/connectionNotice";
import ConversationHeader from "../messages/ConversationHeader.vue";
import FlareScreenHeader from "../layout/FlareScreenHeader.vue";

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

function mountWith(render: (status: FlareConnectionStatus | null) => ReturnType<typeof h>, status: FlareConnectionStatus | null) {
  const current = ref(status);
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => render(current.value);
    },
  }), { attachTo: document.body });
  return current;
}

const shown = () => host!.find(".flare-connection-label__shown");
const spoken = () => host!.find(".flare-connection-label__spoken").text();

describe("FlareConnectionLabel", () => {
  it("stays quiet for a short drop, then says the outage in the list header's status place", async () => {
    const current = mountWith((status) => h(FlareScreenHeader as Component, { title: "消息", connection: status }), { phase: "online" });
    current.value = { phase: "waitingForNetwork" };
    await nextTick();
    await vi.advanceTimersByTimeAsync(1900);
    expect(shown().exists()).toBe(false);
    await vi.advanceTimersByTimeAsync(100);
    expect(shown().text()).toBe("等待网络…");
    expect(spoken()).toBe("等待网络…");
    expect(host!.find(".flare-connection-label__ring").exists()).toBe(true);
    // The label carries straight into the catch-up, then holds a second after online.
    current.value = { phase: "syncing" };
    await nextTick();
    expect(shown().text()).toBe("收取中…");
    current.value = { phase: "online" };
    await nextTick();
    expect(shown().text()).toBe("收取中…");
    await vi.advanceTimersByTimeAsync(1000);
    expect(shown().exists()).toBe(false);
    expect(spoken()).toBe("");
  });

  it("falls back to the header's own status while the connection is quiet", () => {
    mountWith((status) => h(FlareScreenHeader as Component, { title: "消息", status: "同步中", connection: status }), { phase: "online" });
    expect(host!.find(".flare-screen-header__status").text()).toBe("同步中");
    expect(shown().exists()).toBe(false);
  });

  it("takes the chat header note's place during an outage and gives it back after", async () => {
    const identity = { id: "c1", title: "小林", subtitle: "在线" };
    const current = mountWith((status) => h(ConversationHeader as Component, { identity, connection: status }), { phase: "switching" });
    expect(host!.find(".flare-conversation-header__subtitle").text()).toBe("在线");
    await vi.advanceTimersByTimeAsync(2000);
    expect(host!.find(".flare-conversation-header__subtitle .flare-connection-label__shown").text()).toBe("连接中…");
    expect(host!.text()).not.toContain("在线");
    current.value = { phase: "online" };
    await nextTick();
    await vi.advanceTimersByTimeAsync(1000);
    expect(host!.find(".flare-conversation-header__subtitle").text()).toBe("在线");
  });
});
