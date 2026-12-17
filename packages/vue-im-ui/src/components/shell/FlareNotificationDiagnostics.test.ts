// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import type { FlareReachDiagnosis } from "../../utils/notificationDiagnostics";
import FlareNotificationDiagnostics from "./FlareNotificationDiagnostics.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => {
  host?.unmount();
  host = undefined;
});

const diagnosis: FlareReachDiagnosis = {
  status: "fail",
  level: "link",
  checks: [
    { id: "notifications", status: "fail", action: "openNotificationSettings" },
    { id: "residentLink", status: "warn", value: "off", action: "enableResidentLink" },
    { id: "link", status: "ok", value: "online" },
  ],
  catchUpAlerts: 3,
};

function mountPage(props: Record<string, unknown>) {
  const current = ref(props);
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareNotificationDiagnostics as Component, current.value);
    },
  }), { attachTo: document.body });
  return current;
}

const rowButton = (label: string) => host!.findAll("button").find((candidate) => candidate.text().includes(label));

describe("FlareNotificationDiagnostics", () => {
  it("names its region and draws the level banner, the rows and the stats", () => {
    mountPage({ diagnosis, actions: ["openNotificationSettings"], onAction: vi.fn() });
    expect(host!.find("section").attributes("aria-label")).toBe("消息提醒检测");
    expect(host!.text()).toContain("新消息由应用自己的连接提醒，应用要保持运行");
    expect(host!.text()).toContain("已关闭，新消息不会弹出提醒");
    expect(host!.text()).toContain("本次启动后还没有");
    expect(host!.text()).toContain("3");
  });

  it("a row the host handles emits its action; one it does not handle is not a button", async () => {
    const onAction = vi.fn();
    mountPage({ diagnosis, actions: ["openNotificationSettings"], onAction });
    await rowButton("通知权限")!.trigger("click");
    expect(onAction).toHaveBeenCalledWith("openNotificationSettings");
    expect(rowButton("后台连接")).toBeUndefined();
    expect(host!.text()).not.toContain("开启");
  });

  it("no diagnosis yet draws a skeleton and marks the region busy", () => {
    mountPage({ diagnosis: null });
    expect(host!.find(".flare-skeleton").exists()).toBe(true);
    expect(host!.find("section").attributes("aria-busy")).toBe("true");
    expect(host!.find(".flare-settings").exists()).toBe(false);
  });

  it("a failed read offers retry", async () => {
    const onRetry = vi.fn();
    mountPage({ diagnosis, failed: true, onRetry });
    expect(host!.text()).toContain("检测失败");
    expect(host!.find(".flare-settings").exists()).toBe(false);
    await rowButton("重试")!.trigger("click");
    expect(onRetry).toHaveBeenCalledOnce();
  });

  it("copy emits export and shows the host's answer; without a listener there is no copy row", async () => {
    const onExport = vi.fn();
    const props = mountPage({ diagnosis, onExport });
    await rowButton("复制诊断信息")!.trigger("click");
    expect(onExport).toHaveBeenCalledOnce();
    props.value = { diagnosis, onExport, exportOutcome: "copied" };
    await nextTick();
    expect(host!.text()).toContain("诊断信息已复制");
    host!.unmount();
    mountPage({ diagnosis });
    expect(rowButton("复制诊断信息")).toBeUndefined();
  });

  it("the banner is a polite live region", () => {
    mountPage({ diagnosis });
    const banner = host!.find(".flare-notification-diagnostics__notice [role='status']");
    expect(banner.attributes("aria-live")).toBe("polite");
  });
});
