// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { flareResolveRestoreScreen, type FlareRestoreCopy, type FlareRestoreState } from "../../shared/contracts";
import FlareBrandLogo from "../general/FlareBrandLogo.vue";
import FlareRestoreScreenView from "./FlareRestoreScreenView.vue";

/** P7-2, P7-3, P7-5: the waiting page, the failure page and the expiry page, from the real restore outcome. */
const copy: FlareRestoreCopy = {
  restoreInProgress: "正在恢复账号",
  restoreSlow: "恢复时间较长，仍在尝试",
  restoreFailedTitle: "暂时无法恢复登录",
  sessionExpiredTitle: "登录状态已失效",
  signIn: "重新登录",
  switchAccount: "使用其他账号登录",
};

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; });

function open(state: FlareRestoreState, elapsedMs = 0, extra: Record<string, unknown> = {}) {
  const current = ref({ state, elapsedMs });
  const actions: string[] = [];
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareRestoreScreenView, {
        screen: flareResolveRestoreScreen(current.value.state, current.value.elapsedMs),
        product: "XIM",
        copy,
        onAction: (action: string) => actions.push(action),
        ...extra,
      });
    },
  }), { attachTo: document.body });
  return { wrapper: host, current, actions };
}

describe("FlareRestoreScreenView", () => {
  it("uses the shared loop and disables it under reduced motion", () => {
    const source = readFileSync(resolve(__dirname, "FlareRestoreScreenView.vue"), "utf8");
    expect(source).toContain("var(--flare-transition-refresh-loop)");
    expect(source).toMatch(/prefers-reduced-motion: reduce[\s\S]*?animation: none/);
  });

  it("stops the ring in the background without changing the status or its layout", async () => {
    const hidden = vi.spyOn(document, "hidden", "get").mockReturnValue(false);
    try {
      const { wrapper } = open("restoring");
      const ring = wrapper.get(".flare-restore-screen__ring");
      expect(ring.classes()).not.toContain("is-still");
      hidden.mockReturnValue(true);
      document.dispatchEvent(new Event("visibilitychange"));
      await nextTick();
      expect(ring.classes()).toContain("is-still");
      expect(wrapper.get('[role="status"]').text()).toBe("正在恢复账号");
      hidden.mockReturnValue(false);
      document.dispatchEvent(new Event("visibilitychange"));
      await nextTick();
      expect(ring.classes()).not.toContain("is-still");
    } finally {
      hidden.mockRestore();
    }
  });

  it("waits with the logo, the app name and one polite status line, and offers nothing to press", () => {
    const { wrapper } = open("restoring", 0);
    expect(wrapper.getComponent(FlareBrandLogo).props("size")).toBe(parseFloat(flareDesignTokens.sizes.component.restoreLogoSize));
    expect(wrapper.getComponent(FlareBrandLogo).props("size")).toBe(60);
    expect(wrapper.get(".flare-restore-screen__logo").attributes("aria-hidden")).toBe("true");
    expect(wrapper.get(".flare-restore-screen__product").text()).toBe("XIM");
    const status = wrapper.get('[role="status"]');
    expect(status.attributes("aria-live")).toBe("polite");
    expect(status.text()).toBe("正在恢复账号");
    expect(status.get(".flare-restore-screen__ring").attributes("aria-hidden")).toBe("true");
    expect(wrapper.findAll("button")).toHaveLength(0);
  });

  it("says the wait is long once the shared threshold passes, still with no retry", async () => {
    const { wrapper, current } = open("restoring", 9_999);
    expect(wrapper.get('[role="status"]').text()).toBe("正在恢复账号");
    current.value = { state: "restoring", elapsedMs: 10_000 };
    await nextTick();
    expect(wrapper.get('[role="status"]').text()).toBe("恢复时间较长，仍在尝试");
    expect(wrapper.findAll("button")).toHaveLength(0);
  });

  it("gives a retryable failure its own page: the title takes focus, retry and another account are offered", async () => {
    const { wrapper, actions } = open("retryable", 30_000);
    await nextTick();
    const title = wrapper.get("h1.flare-restore-screen__title");
    expect(title.text()).toBe("暂时无法恢复登录");
    expect(document.activeElement).toBe(title.element);
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
    const buttons = wrapper.findAll("button");
    expect(buttons.map((button) => button.text())).toEqual(["重试", "使用其他账号登录"]);
    await buttons[0].trigger("click");
    await buttons[1].trigger("click");
    expect(actions).toEqual(["retry", "signIn"]);
  });

  it("gives an expired session its own page with only signing in again, and the reason when there is one", async () => {
    const { wrapper, actions } = open("expired", 0, { description: "账号在其他设备登录" });
    await nextTick();
    const title = wrapper.get("h1.flare-restore-screen__title");
    expect(title.text()).toBe("登录状态已失效");
    expect(document.activeElement).toBe(title.element);
    expect(wrapper.get(".flare-restore-screen__description").text()).toBe("账号在其他设备登录");
    const buttons = wrapper.findAll("button");
    expect(buttons.map((button) => button.text())).toEqual(["重新登录"]);
    await buttons[0].trigger("click");
    expect(actions).toEqual(["signIn"]);
  });

  it("moves focus to the new title when a retry ends in the expiry page", async () => {
    const { wrapper, current } = open("restoring");
    current.value = { state: "expired", elapsedMs: 0 };
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(wrapper.get("h1.flare-restore-screen__title").element);
  });

  it("draws nothing for the destination or the sign-in form", () => {
    expect(open("ready").wrapper.find(".flare-restore-screen").exists()).toBe(false);
    host?.unmount();
    expect(open("signedOut").wrapper.find(".flare-restore-screen").exists()).toBe(false);
  });
});
