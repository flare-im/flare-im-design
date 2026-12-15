// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, ref, nextTick, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareFriendListContainer from "./FlareFriendListContainer.vue";
import FlareSegmentedControl from "../general/FlareSegmentedControl.vue";
import FlareSearchBar from "../general/FlareSearchBar.vue";

describe("FlareFriendListContainer", () => {
  it("passes its retry label to the error state", async () => {
    let retries = 0;
    const host = mount(defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () => h(FlareFriendListContainer as Component, {
          state: { status: "error", error: "好友列表未能加载", retry: { available: true } },
          retryLabel: "重试",
          onRetry: () => { retries += 1; },
        });
      },
    }));
    // 一条都没有、而且是失败：这一屏上没有别的东西，所以失败本身就是这一屏的内容，
    // 画的是完整空态而不是一条细横幅（改前更严重的状态反而只有一条带子）。
    // 断言的行为没变：失败要给出一个真的能点、点了会重试的入口。
    expect(host.find(".flare-empty").exists()).toBe(true);
    expect(host.get(".flare-empty__title").text()).toBe("好友列表未能加载");
    const button = host.get(".flare-empty__act");
    expect(button.text()).toBe("重试");
    await button.trigger("click");
    expect(retries).toBe(1);
    host.unmount();
  });
});

function requests() {
  const picked = ref(0), options = ref(["Received", "Sent"]);
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(FlareFriendListContainer, { filterKey: String(picked.value) }, {
        search: () => h(FlareSearchBar, { dismissesKeyboardOnOutsideTap: true }),
        filters: () => h(FlareSegmentedControl, {
          modelValue: picked.value, options: options.value, "onUpdate:modelValue": (i: number) => picked.value = i,
        }),
      });
    },
  }), { attachTo: document.body });
  return { host, options };
}

it("keeps query focus for pointer filters, with ordinary keyboard navigation and outside dismissal", async () => {
  const { host } = requests();
  try {
    const input = host.get("input").element;
    input.focus();
    const [incoming, sent] = host.findAll<HTMLButtonElement>('[role="tab"]');
    const down = new MouseEvent("mousedown", { bubbles: true, cancelable: true });
    if (sent.element.dispatchEvent(down)) sent.element.focus();
    await sent.trigger("click");
    expect(document.activeElement).toBe(input);
    sent.element.focus();
    await sent.trigger("keydown", { key: "ArrowLeft" });
    expect(document.activeElement).toBe(incoming.element);
    input.focus(); await host.get(".flare-list-container__body").trigger("click");
    expect(document.activeElement).not.toBe(input);
  } finally { host.unmount(); }
});

it("slides just the selected fill from its painted center and ignores later count changes", async () => {
  const { host, options } = requests();
  host.element.classList.add("is-active"); // The shell also marks its active destination.
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  try {
    const tabs = host.findAll('[role="tab"]');
    const animate = vi.fn(() => Object.assign(new EventTarget(), { cancel: vi.fn() }));
    tabs.forEach((tab, i) => {
      const fill = tab.get<HTMLElement>(".flare-segmented__fill").element;
      Object.defineProperty(fill, "animate", { value: animate });
      fill.getBoundingClientRect = () => new DOMRect(i ? 30 : 170, 0, i ? 140 : 100, 48);
      fill.style.setProperty("--flare-transition-normal", "200ms ease-out");
    });
    await tabs[1].trigger("click"); await nextTick();
    expect(animate).toHaveBeenCalledWith([{ translate: "120px" }, {}], { duration: 200, easing: "ease-out" });
    options.value = ["Received (9)", "Sent (100)"]; await nextTick();
    await tabs[1].trigger("click"); await nextTick();
    expect(animate).toHaveBeenCalledOnce();
    media.matches = true; media.dispatchEvent(new Event("change"));
    expect(animate.mock.results[0].value.cancel).toHaveBeenCalledOnce();
    await tabs[0].trigger("click"); await nextTick();
    expect(animate).toHaveBeenCalledOnce();
  } finally { host.unmount(); vi.unstubAllGlobals(); }
});
