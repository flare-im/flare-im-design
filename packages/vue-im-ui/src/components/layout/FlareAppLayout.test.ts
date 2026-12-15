// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, ref } from 'vue';
import FlareAppLayout from "./FlareAppLayout.vue";

const slots = { navigation: "Rail", primary: "Conversations", default: "Chat", content: "Chat", detail: "Group details" };

/** happy-dom lays nothing out: give the layout's parent a width and the rail its 72 px. */
function stubWidths(container: number): void {
  Object.defineProperty(HTMLElement.prototype, "clientWidth", { configurable: true, get() { return container; } });
  Object.defineProperty(HTMLElement.prototype, "offsetWidth", { configurable: true, get() { return 72; } });
}
afterEach(() => {
  vi.unstubAllGlobals();
  delete (HTMLElement.prototype as unknown as Record<string, unknown>).clientWidth;
  delete (HTMLElement.prototype as unknown as Record<string, unknown>).offsetWidth;
});

describe("FlareAppLayout", () => {
  it("retains a chat and its scroll under a routed detail until returning to the list", async () => {
    stubWidths(390);
    const wrapper = mount(FlareAppLayout, {
      props: { activePane: "content", retainContentUnderDetail: true }, slots, attachTo: document.body,
    });
    await nextTick();
    const chat = wrapper.get("main").element;
    chat.scrollTop = 144;
    await wrapper.setProps({ activePane: "detail", hasDetail: true });
    expect(wrapper.get("main").isVisible()).toBe(false);
    await wrapper.setProps({ activePane: "content", hasDetail: false });
    expect(wrapper.get("main").element).toBe(chat);
    expect(wrapper.get("main").element.scrollTop).toBe(144);
    await wrapper.setProps({ activePane: "primary" });
    expect(wrapper.find("main").exists()).toBe(false);
    wrapper.unmount();
  });
  it("preserves the primary search and list node under a phone detail", async () => {
    stubWidths(390);
    const List = defineComponent({ setup() { const query = ref(""); return () => h("input", { value: query.value, onInput: (e: Event) => { query.value = (e.target as HTMLInputElement).value; } }); } });
    const wrapper = mount(FlareAppLayout, { props: { activePane: "primary" }, slots: { primary: () => h(List), content: "Profile" }, attachTo: document.body });
    await nextTick();
    await wrapper.get("input").setValue("Ivy");
    const input = wrapper.get("input").element;
    await wrapper.setProps({ activePane: "content" });
    expect(wrapper.get("input").isVisible()).toBe(false);
    await wrapper.setProps({ activePane: "primary" });
    expect(wrapper.get("input").element).toBe(input);
    expect(wrapper.get("input").element.value).toBe("Ivy");
    wrapper.unmount();
  });

  it('keeps a detail instance and its current step through inline, overlay and phone layouts', async () => {
    let resize = () => {};
    vi.stubGlobal('ResizeObserver', class { constructor(callback: () => void) { resize = callback; } observe() {} disconnect() {} });
    stubWidths(1360);
    let mounts = 0;
    const Detail = defineComponent({ setup() { mounts++; const step = ref(0); return () => h('button', { onClick: () => step.value++ }, `Step ${step.value}`); } });
    const wrapper = mount(FlareAppLayout, { props: { paneMode: 'triplePane', detailMode: 'inline', hasDetail: true, activePane: 'detail' }, slots: { primary: () => 'List', content: () => 'Chat', detail: () => h(Detail) } });
    await nextTick();
    await wrapper.get('button').trigger('click');
    const button = wrapper.get('button').element;
    for (const width of [800, 390, 1360]) {
      stubWidths(width); resize(); await nextTick();
      expect(wrapper.get('button').element).toBe(button);
      expect(wrapper.get('button').text()).toBe('Step 1');
    }
    expect(mounts).toBe(1);
    wrapper.unmount();
  });
  it("shows one pane at a time with the rail when the list and a usable chat do not fit", async () => {
    stubWidths(700);
    const wrapper = mount(FlareAppLayout, {
      props: { paneMode: "dualPane", activePane: "primary" },
      slots,
      attachTo: document.body,
    });
    await wrapper.vm.$nextTick();
    const root = wrapper.get(".flare-app-layout");
    // On its own the layout is its own shell: 700 is a tablet.
    expect(root.attributes("data-responsive-mode")).toBe("tablet");
    expect(root.attributes("data-pane-mode")).toBe("singlePane");
    expect(wrapper.find(".flare-app-layout__navigation").exists()).toBe(true);
    expect(wrapper.text()).toContain("Conversations");
    expect(wrapper.text()).not.toContain("Chat");
    expect(wrapper.emitted("layoutChange")?.at(-1)).toEqual([{ paneMode: "singlePane", detailMode: "hidden" }]);
    await wrapper.setProps({ activePane: "content" });
    expect(wrapper.text()).toContain("Chat");
    expect(wrapper.get("aside").isVisible()).toBe(false);
    wrapper.unmount();
  });

  it("keeps the list beside the chat once the chat gets its minimum width", async () => {
    stubWidths(752);
    const wrapper = mount(FlareAppLayout, {
      props: { paneMode: "dualPane", activePane: "primary" },
      slots,
      attachTo: document.body,
    });
    await wrapper.vm.$nextTick();
    expect(wrapper.get(".flare-app-layout").attributes("data-pane-mode")).toBe("dualPane");
    expect(wrapper.text()).toContain("Conversations");
    expect(wrapper.text()).toContain("Chat");
    expect(wrapper.emitted("layoutChange")?.at(-1)).toEqual([{ paneMode: "dualPane", detailMode: "hidden" }]);
    wrapper.unmount();
  });

  it("opens a requested inline detail as an overlay on tablet, whose grid has no detail column", async () => {
    stubWidths(800);
    const wrapper = mount(FlareAppLayout, {
      props: { paneMode: "triplePane", detailMode: "inline", hasDetail: true },
      slots,
      attachTo: document.body,
    });
    await wrapper.vm.$nextTick();
    const root = wrapper.get(".flare-app-layout");
    expect(root.attributes("data-pane-mode")).toBe("dualPane");
    expect(root.attributes("data-detail-mode")).toBe("overlay");
    expect(wrapper.find(".flare-app-layout__detail").exists()).toBe(false);
    expect(wrapper.get(".flare-app-layout__detail-overlay").text()).toContain("Group details");
  });
});

describe("pane motion", () => {
  function record() {
    const play = vi.fn(function (this: HTMLElement) {
      return { cancel: vi.fn(), addEventListener: vi.fn(), target: this };
    });
    Object.defineProperty(HTMLElement.prototype, "animate", { configurable: true, value: play });
    const style = document.createElement("style");
    style.id = "pane-motion";
    style.textContent = "aside,main { --flare-transition-fast: 150ms ease; --flare-transition-normal: 200ms ease; --flare-transition-slow: 260ms ease; }";
    document.head.append(style);
    return play;
  }
  afterEach(() => {
    document.getElementById("pane-motion")?.remove();
    Reflect.deleteProperty(HTMLElement.prototype, "animate");
  });

  it("paints just the new compact pane, mirrors the distance for RTL, and keeps the input underneath", async () => {
    stubWidths(390);
    const play = record();
    const wrapper = mount(FlareAppLayout, { attachTo: document.body, props: {
      activePane: "primary", retainContentUnderDetail: true,
    }, slots: { ...slots, content: "<input />" } });
    await nextTick();
    expect(play).not.toHaveBeenCalled();
    await wrapper.setProps({ activePane: "content" });
    const content = wrapper.get("main").element;
    const input = wrapper.get("input").element;
    expect(play.mock.contexts).toEqual([content]);
    expect(JSON.stringify(play.mock.calls[0])).toContain("push-offset");
    await wrapper.setProps({ hasDetail: true, activePane: "detail" });
    expect(play.mock.contexts[1]).toBe(wrapper.findAll("aside")[1].element);
    content.setAttribute("style", "direction:rtl");
    await wrapper.setProps({ hasDetail: false, activePane: "content" });
    expect(wrapper.get("input").element).toBe(input);
    expect(play.mock.contexts[2]).toBe(content);
    expect(JSON.stringify(play.mock.calls[2])).toContain("back-offset");
    expect(JSON.stringify(play.mock.calls[2])).not.toContain("calc(-1");
    await wrapper.setProps({ activePane: "primary" });
    expect(play.mock.contexts[3]).toBe(wrapper.get("aside").element);
    expect(play).toHaveBeenCalledTimes(4);
    wrapper.unmount();
  });

  it("follows nested compact levels even when they reuse the same main element", async () => {
    stubWidths(390);
    const play = record();
    const wrapper = mount(FlareAppLayout, { props: { activePane: "content" }, slots, attachTo: document.body });
    await nextTick();
    const main = wrapper.get("main").element;
    await wrapper.setProps({ contentDepth: 1 });
    await wrapper.setProps({ contentDepth: 2 });
    await wrapper.setProps({ contentDepth: 1 });
    expect(play.mock.contexts).toEqual([main, main, main]);
    expect(JSON.stringify(play.mock.calls[0])).toContain("push-offset");
    expect(JSON.stringify(play.mock.calls[2])).toContain("back-offset");
    wrapper.unmount();
  });

  it("moves focus off the hidden compact directory and returns to the same live trigger", async () => {
    stubWidths(390);
    const view = mount(FlareAppLayout, { attachTo: document.body, props: { activePane: "primary", contentKey: "friends" },
      slots: { primary: "<button>Open</button>", content: "<button>Back</button>" } });
    try {
      await nextTick();
      const opener = view.get<HTMLButtonElement>("aside button").element;
      opener.focus();
      await view.setProps({ activePane: "content", detailKey: "ivy" });
      await nextTick();
      const main = view.get("main").element;
      expect(main.contains(document.activeElement)).toBe(true);
      view.get<HTMLButtonElement>("main button").element.focus();
      await view.setProps({ activePane: "primary", detailKey: undefined });
      await nextTick();
      expect(document.activeElement).toBe(opener);
      opener.blur();
      await view.setProps({ activePane: "content", restoring: true });
      await nextTick();
      expect(document.activeElement).toBe(document.body);
    } finally { view.unmount(); }
  });

  it("cancels an unfinished push without replay when the same pane widens", async () => {
    stubWidths(1440);
    const play = record();
    const wrapper = mount(FlareAppLayout, { props: { activePane: "primary", paneMode: "singlePane" }, slots, attachTo: document.body });
    await nextTick();
    await wrapper.setProps({ activePane: "content" });
    const main = wrapper.get("main").element;
    expect(play).toHaveBeenCalledOnce();
    await wrapper.setProps({ paneMode: "dualPane" });
    expect(play.mock.results[0].value.cancel).toHaveBeenCalledOnce();
    expect(wrapper.get("main").element).toBe(main);
    expect(play).toHaveBeenCalledOnce();
    wrapper.unmount();
  });

  it("keeps a dual-pane directory in place through first detail, peer replacement and section return", async () => {
    stubWidths(1280);
    const play = record();
    const view = mount(FlareAppLayout, { attachTo: document.body, props: { activePane: "primary", contentKey: "friends" }, slots });
    await nextTick();
    const content = view.get("main").element;
    await view.setProps({ activePane: "content", detailKey: "ivy", contentDepth: 1 });
    expect(JSON.stringify(play.mock.calls[0])).toContain("inspector-offset");
    await view.setProps({ detailKey: "kim" });
    expect(JSON.stringify(play.mock.calls[1])).toContain("opacity-peer");
    await view.setProps({ detailKey: undefined, contentKey: "groups" });
    expect(JSON.stringify(play.mock.calls[2])).toContain("opacity-peer");
    await view.setProps({ label: "Unrelated" });
    await view.setProps({ restoring: true, detailKey: "ivy" });
    expect(play.mock.contexts).toEqual([content, content, content]);
    view.unmount();
  });

  it("animates an inspector once, swaps in place, skips restoration and reflow", async () => {
    stubWidths(1440);
    const play = record();
    const wrapper = mount(FlareAppLayout, { props: { activePane: "content" }, slots, attachTo: document.body });
    await nextTick();
    await wrapper.setProps({ hasDetail: true, activePane: "detail", detailKey: "profile" });
    expect(play).toHaveBeenCalledOnce();
    expect(play.mock.contexts[0]).toBe(wrapper.get(".flare-app-layout__detail").element);
    expect(JSON.stringify(play.mock.calls[0])).toContain("inspector-offset");
    await wrapper.setProps({ detailKey: "search" });
    expect(JSON.stringify(play.mock.calls[1])).toContain("opacity-peer");
    await wrapper.setProps({ detailWidth: 470, label: "New" });
    await wrapper.setProps({ paneMode: "singlePane" });
    await wrapper.setProps({ restoring: true, activePane: "content", hasDetail: false });
    await wrapper.setProps({ restoring: false });
    expect(play).toHaveBeenCalledTimes(2);
    wrapper.unmount();
  });
});
