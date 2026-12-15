// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, ref, type Component } from "vue";
import type { FlareIMAppConfiguration } from "../../shared/contracts/application";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareAdaptiveNavigation from "./FlareAdaptiveNavigation.vue";
import FlareAppLayout from "./FlareAppLayout.vue";
import FlareDesktopAppShell from "./FlareDesktopAppShell.vue";
import FlareIMAppKit from "./FlareIMAppKit.vue";
import FlareScreen from "./FlareScreen.vue";
import FlareWorkspaceFrame from "./FlareWorkspaceFrame.vue";

// The shell contract (FR-095): the shell measures its own box, keeps every destination it has shown, and steps
// its phone navigation aside while the active destination shows a page beyond its root.

const configuration: FlareIMAppConfiguration = {
  features: { enabled: ["conversations", "contacts"] },
  navigation: [{ id: "primary", items: [
    { id: "chats", label: "Chats", icon: "chats" },
    { id: "contacts", label: "Contacts", icon: "people" },
  ] }],
};

/** happy-dom lays nothing out: give every box a width. */
function stubWidth(width: number): void {
  Object.defineProperty(HTMLElement.prototype, "clientWidth", { configurable: true, get() { return width; } });
}
afterEach(() => {
  vi.unstubAllGlobals();
  delete (HTMLElement.prototype as unknown as Record<string, unknown>).clientWidth;
});

/** A destination whose state is only its own: a counter the person bumps, and a mount count. */
const mounts: string[] = [];
const Counter = defineComponent({
  props: { name: { type: String, required: true } },
  setup(props) {
    mounts.push(props.name);
    const count = ref(0);
    return () => h("button", { class: `counter-${props.name}`, onClick: () => { count.value += 1; } }, `${props.name} ${count.value}`);
  },
});

async function mountShell(width: number, props: Record<string, unknown>, destination: (id: string) => unknown) {
  stubWidth(width);
  mounts.length = 0;
  const { activeNavigationId, configuration: initial, ...rest } = props;
  const active = ref(activeNavigationId as string);
  const configurationRef = ref((initial as FlareIMAppConfiguration | undefined) ?? configuration);
  const wrapper = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(FlareIMAppKit as Component, {
        configuration: configurationRef.value,
        activeNavigationId: active.value,
        label: "Reference IM",
        ...rest,
        onNavigate: (id: string) => { active.value = id; (rest.onNavigate as ((id: string) => void) | undefined)?.(id); },
      }, { destination: ({ id }: { id: string }) => destination(id) });
    },
  }), { attachTo: document.body });
  await wrapper.vm.$nextTick();
  return Object.assign(wrapper, { active, configurationRef });
}

describe("FlareIMAppKit", () => {
  it("resolves the mode from its own box and draws the navigation for it", async () => {
    const wide = await mountShell(1600, { activeNavigationId: "chats" }, (id) => h("p", id));
    expect(wide.get(".flare-im-app-kit").attributes("data-responsive-mode")).toBe("wideDesktop");
    expect(wide.getComponent(FlareAdaptiveNavigation).props("presentation")).toBe("rail");
    expect(wide.getComponent(FlareAdaptiveNavigation).props("label")).toBe("Reference IM");
    wide.unmount();

    const phone = await mountShell(390, { activeNavigationId: "chats" }, (id) => h("p", id));
    expect(phone.get(".flare-im-app-kit").attributes("data-responsive-mode")).toBe("mobile");
    expect(phone.getComponent(FlareAdaptiveNavigation).props("presentation")).toBe("bottom");
    phone.unmount();
  });

  it("keeps the mobile bar out of the area above an onscreen keyboard", async () => {
    const viewport = Object.assign(new EventTarget(), { height: 844, scale: 1 });
    vi.stubGlobal("visualViewport", viewport);
    vi.stubGlobal("innerHeight", 844);
    const shell = await mountShell(390, { activeNavigationId: "contacts" }, () => h("input", { type: "search" }));
    const field = shell.get("input").element as HTMLInputElement;
    field.focus();
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);
    viewport.height = 530;
    viewport.dispatchEvent(new Event("resize"));
    await shell.vm.$nextTick();
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(false);
    expect(shell.get(".flare-im-app-kit").attributes("style")).toContain("530px");

    viewport.height = 844;
    field.blur();
    viewport.dispatchEvent(new Event("resize"));
    await shell.vm.$nextTick();
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);
    shell.unmount();
  });

  it("keeps a destination it has shown, with its state, while another is active", async () => {
    const shell = await mountShell(1200, { activeNavigationId: "chats" }, (id) => h(Counter, { name: id }));
    await shell.get(".counter-chats").trigger("click");
    await shell.get(".counter-chats").trigger("click");
    expect(shell.get(".counter-chats").text()).toBe("chats 2");

    shell.active.value = "contacts";
    await shell.vm.$nextTick();
    const chats = shell.get('[data-destination="chats"]');
    expect(chats.classes()).not.toContain("is-active");
    expect(chats.attributes("inert")).toBeDefined();
    expect(shell.get('[data-destination="contacts"]').classes()).toContain("is-active");

    shell.active.value = "chats";
    await shell.vm.$nextTick();
    expect(shell.get(".counter-chats").text()).toBe("chats 2");
    expect(mounts).toEqual(["chats", "contacts"]);
    shell.unmount();
  });

  it("drops a destination whose navigation item is gone", async () => {
    const shell = await mountShell(1200, { activeNavigationId: "chats" }, (id) => h(Counter, { name: id }));
    shell.active.value = "contacts";
    await shell.vm.$nextTick();
    shell.configurationRef.value = { ...configuration, navigation: [{ id: "primary", items: [configuration.navigation[0].items[1]] }] };
    await shell.vm.$nextTick();
    expect(shell.find('[data-destination="chats"]').exists()).toBe(false);
    expect(shell.find('[data-destination="contacts"]').exists()).toBe(true);
    shell.unmount();
  });

  it("hides the phone navigation while the active destination shows a page with a way back", async () => {
    const page = ref(false);
    const shell = await mountShell(390, { activeNavigationId: "contacts" }, (id) => id === "contacts"
      ? (page.value ? h(FlareScreen as Component, { title: "Ivy Chen", back: true }) : h(FlareScreen as Component, { title: "Contacts" }))
      : h("p", id));
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);

    page.value = true;
    await shell.vm.$nextTick();
    await shell.vm.$nextTick();
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(false);
    expect(shell.get(".flare-im-app-kit").attributes("data-navigation-hidden")).toBeDefined();

    page.value = false;
    await shell.vm.$nextTick();
    await shell.vm.$nextTick();
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);
    shell.unmount();
  });

  it("makes a destination without a pane frame the page's main landmark", async () => {
    const shell = await mountShell(390, { activeNavigationId: "contacts" }, () => h(FlareScreen as Component, { title: "Contacts" }));
    expect(shell.get('[data-destination="contacts"]').attributes("role")).toBe("main");
    expect(shell.findAll("main")).toHaveLength(0);
    shell.unmount();
  });

  it("counts a split selection on a wide screen and yields the narrow rail only while drilled in", async () => {
    for (const width of [1200, 700]) {
      const pane = ref("content");
      const shell = await mountShell(width, { activeNavigationId: "chats", onNavigate: () => { pane.value = "primary"; } }, () =>
        h(FlareAppLayout as Component, { activePane: pane.value }, { primary: () => "List", content: () => "Chat" }));
      if (width === 1200) {
        shell.getComponent(FlareAdaptiveNavigation).vm.$emit("navigate", "chats");
        expect(pane.value).toBe("primary");
      } else {
        expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(false);
        expect(shell.get(".flare-app-layout").attributes("data-pane-mode")).toBe("singlePane");
        pane.value = "primary";
      }
      await shell.vm.$nextTick();
      await shell.vm.$nextTick();
      expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);
      shell.unmount();
    }
  });

  it("keeps the rail beside a page with a way back on wider layouts", async () => {
    const shell = await mountShell(1200, { activeNavigationId: "contacts" }, () => h(FlareScreen as Component, { title: "Ivy Chen", back: true }));
    expect(shell.getComponent(FlareAdaptiveNavigation).props("presentation")).toBe("rail");
    shell.unmount();
  });

  it("hands its mode down: a pane frame inside a phone shell shows one pane, and a chat in the list's place is a page", async () => {
    const pane = ref<"primary" | "content">("primary");
    const shell = await mountShell(390, { activeNavigationId: "chats" }, (id) => id === "chats"
      ? h(FlareAppLayout as Component, { activePane: pane.value, paneMode: "dualPane" }, { primary: () => "Conversation list", content: () => "Message timeline" })
      : h("p", id));
    const layout = shell.get(".flare-app-layout");
    expect(layout.attributes("data-responsive-mode")).toBe("mobile");
    expect(layout.attributes("data-pane-mode")).toBe("singlePane");
    expect(shell.text()).toContain("Conversation list");
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);

    pane.value = "content";
    await shell.vm.$nextTick();
    await shell.vm.$nextTick();
    expect(shell.text()).toContain("Message timeline");
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(false);
    // One main landmark: the frame's content pane took it, so the destination around it is not a second one.
    expect(shell.findAll("main")).toHaveLength(1);
    expect(shell.findAll('[role="main"]')).toHaveLength(0);
    shell.unmount();
  });

  it("keeps the phone navigation beside a workspace frame with no list pane: its content is the root page", async () => {
    const shell = await mountShell(390, { activeNavigationId: "chats" }, (id) => id === "chats"
      ? h(FlareWorkspaceFrame as Component, null, { default: () => "Feed" })
      : h("p", id));
    expect(shell.text()).toContain("Feed");
    expect(shell.findComponent(FlareAdaptiveNavigation).exists()).toBe(true);
    expect(shell.get(".flare-im-app-kit").attributes("data-navigation-hidden")).toBeUndefined();
    shell.unmount();
  });

  it("gives a frame the mode of the shell it is in, not the mode of its own box", async () => {
    // 500 on its own is a phone; inside a desktop shell the frame lays out as a desktop.
    stubWidth(500);
    const wrapper = mount(defineComponent({
      setup() {
        useFlareI18nProvider("en-US");
        return () => h(FlareDesktopAppShell as Component, { navigation: configuration.navigation, activeNavigationId: "chats" }, {
          primary: () => "Conversation list",
          default: () => "Message timeline",
        });
      },
    }), { attachTo: document.body });
    await wrapper.vm.$nextTick();
    expect(wrapper.get(".flare-app-layout").attributes("data-responsive-mode")).toBe("desktop");
    wrapper.unmount();
  });

  it("moves to the root resolveNavigationVisit picks when the shown root is removed, and tells the host", async () => {
    const navigated: string[] = [];
    const three: FlareIMAppConfiguration = { ...configuration, navigation: [{ id: "primary", items: [
      ...configuration.navigation[0].items,
      { id: "moments", label: "Moments", icon: "moments" },
    ] }] };
    const shell = await mountShell(1200, { activeNavigationId: "contacts", configuration: three, onNavigate: (id: string) => navigated.push(id) }, (id) => h("p", id));
    shell.active.value = "moments";
    await shell.vm.$nextTick();
    shell.configurationRef.value = configuration;
    await shell.vm.$nextTick();
    await shell.vm.$nextTick();
    expect(navigated).toEqual(["contacts"]);
    expect(shell.active.value).toBe("contacts");
    expect(shell.find('[data-destination="moments"]').exists()).toBe(false);
    shell.unmount();
  });

  it("takes the active root chosen again back to its root page first, and only from there to the top", async () => {
    const popped: string[] = [];
    const page = ref(true);
    // The host reads `navigate` to the root it already shows as "back to its root page".
    const shell = await mountShell(1200, { activeNavigationId: "contacts", onNavigate: (id: string) => { popped.push(id); page.value = false; } }, (id) => id === "contacts"
      ? h("div", [h("div", { class: "rows", style: "overflow:auto" }), page.value ? h(FlareScreen as Component, { title: "Ivy Chen", back: true }) : null])
      : h("p", id));
    const contacts = shell.findAll(".flare-adaptive-navigation__item").find((item) => item.attributes("aria-label") === "Contacts")!;
    const rows = shell.get(".rows").element as HTMLElement;
    rows.scrollTop = 120;
    await contacts.trigger("click");
    await shell.vm.$nextTick();
    expect(popped).toEqual(["contacts"]);
    expect(rows.scrollTop).toBe(120);
    expect(shell.active.value).toBe("contacts");

    await shell.vm.$nextTick();
    await contacts.trigger("click");
    expect(popped).toEqual(["contacts"]);
    expect(rows.scrollTop).toBe(0);
    shell.unmount();
  });

  it("takes only the shortcuts the host lists, and none while composing or behind a modal", async () => {
    const shortcuts: string[] = [];
    const navigated: string[] = [];
    const withActions: FlareIMAppConfiguration = { ...configuration, navigationActions: [
      { id: "new", label: "New", icon: "add", menu: [{ id: "new:start", label: "Start" }] },
      { id: "search", label: "Search", icon: "search" },
    ] };
    const press = (init: KeyboardEventInit) => {
      const event = new KeyboardEvent("keydown", { bubbles: true, cancelable: true, ...init });
      document.dispatchEvent(event);
      return event.defaultPrevented;
    };
    const browser = await mountShell(1200, { activeNavigationId: "chats", configuration: withActions, searchAction: "search", newAction: "new", onNavigate: (id: string) => navigated.push(id) }, (id) => h("p", id));
    // A browser keeps N, F and Comma: only Primary+K is the shell's by default.
    expect(press({ key: "k", metaKey: true })).toBe(true);
    expect(navigated).toEqual(["search"]);
    for (const key of ["n", "f", ","]) expect(press({ key, ctrlKey: true })).toBe(false);
    browser.unmount();

    const desktop = await mountShell(1200, {
      activeNavigationId: "chats", configuration: withActions, searchAction: "search", newAction: "new",
      shortcuts: ["commandPalette", "newConversation", "search", "openSettings"],
      onShortcut: (action: string) => shortcuts.push(action),
    }, (id) => h("p", id));
    expect(press({ key: "f", ctrlKey: true })).toBe(true);
    expect(press({ key: ",", metaKey: true })).toBe(true);
    expect(shortcuts).toEqual(["search", "openSettings"]);
    expect(press({ key: "n", metaKey: true })).toBe(true);
    await desktop.vm.$nextTick();
    await desktop.vm.$nextTick();
    expect(desktop.get('[data-rail-action="new"]').classes()).toContain("is-open");
    expect(press({ key: "f", ctrlKey: true, isComposing: true })).toBe(false);
    expect(press({ key: "f", ctrlKey: true, shiftKey: true })).toBe(false);
    expect(shortcuts).toEqual(["search", "openSettings"]);
    desktop.unmount();
  });
});

it("fades only the newly active destination without replay on configuration or reselect", async () => {
  const calls: Element[] = [];
  const style = document.createElement("style");
  style.textContent = ".flare-shell-destination { --flare-transition-fast: 150ms ease; }";
  document.head.append(style);
  Object.defineProperty(HTMLElement.prototype, "animate", {
    configurable: true,
    value(this: HTMLElement) {
      calls.push(this);
      return { cancel: vi.fn(), addEventListener: vi.fn() };
    },
  });
  const wrapper = await mountShell(1280, { activeNavigationId: "chats" }, id => h("input", { id }));
  try {
    expect(calls).toHaveLength(0);
    const input = wrapper.get("#chats").element;
    wrapper.active.value = "contacts";
    await wrapper.vm.$nextTick();
    expect(calls).toEqual([wrapper.get('[data-destination="contacts"]').element]);
    wrapper.configurationRef.value = { ...configuration };
    wrapper.active.value = "contacts";
    await wrapper.vm.$nextTick();
    expect(calls).toHaveLength(1);
    wrapper.active.value = "chats";
    await wrapper.vm.$nextTick();
    expect(calls[1]).toBe(wrapper.get('[data-destination="chats"]').element);
    expect(wrapper.get("#chats").element).toBe(input);
    expect(wrapper.get('[data-destination="contacts"]').attributes("inert")).toBeDefined();
  } finally {
    wrapper.unmount();
    style.remove();
    Reflect.deleteProperty(HTMLElement.prototype, "animate");
  }
});

it("shares one 270px keyboard/tray slot in both directions without replacing the editor", async () => {
  const Composer = (await import("../composer/EnhancedComposer.vue")).default;
  const viewport = Object.assign(new EventTarget(), { height: 844, scale: 1 });
  vi.stubGlobal("visualViewport", viewport);
  vi.stubGlobal("innerHeight", 844);
  const layout = vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
    return new DOMRect(0, 0, 390, this.matches(".composer-surface") ? 270 : 44);
  });
  const shell = await mountShell(390, { activeNavigationId: "chats" }, () => h(Composer as Component,
    { formFactor: "mobile", actions: [{ id: "file" }], modelValue: "Draft" },
    { "media-panel": () => h("button", "Pick") }));
  const height = async (inset: number) => {
    viewport.height = 844 - inset;
    viewport.dispatchEvent(new Event("resize"));
    await shell.vm.$nextTick();
    if (inset) expect(shell.get(".flare-im-app-kit").attributes("style")).toContain(`${844 - inset}px`);
    const extra = shell.get<HTMLElement>(".composer-tray").element.style.height;
    expect(extra ? parseFloat(extra) : 270).toBe(270 - inset);
  };
  try {
    const editor = shell.get<HTMLTextAreaElement>("textarea").element;
    editor.focus();
    await shell.get(".composer-toolbar__emoji").trigger("click");
    editor.focus();
    expect(shell.find(".composer-surface").exists() && document.activeElement !== editor).toBe(false);
    for (const inset of [0, 90, 180, 270]) await height(inset);
    await shell.get(".composer-toolbar__more").trigger("click");
    for (const inset of [270, 180, 90, 0]) await height(inset);
    await shell.get(".composer-toolbar__emoji").trigger("click");
    expect(shell.findAll(".composer-surface")).toHaveLength(1);
    expect(shell.get("textarea").element).toBe(editor);
    expect(editor.value).toBe("Draft");
    editor.focus();
    await shell.vm.$nextTick();
    expect(shell.find(".composer-surface").exists()).toBe(false);
    await new Promise(requestAnimationFrame);
    await new Promise(requestAnimationFrame);
    expect(shell.get<HTMLElement>(".composer-tray").element.style.height).toBe("");
  } finally {
    shell.unmount();
    layout.mockRestore();
  }
});

it("shares unequal keyboard and tray heights using actual inset progress, including an already-open tray", async () => {
  const Composer = (await import("../composer/EnhancedComposer.vue")).default;
  const viewport = Object.assign(new EventTarget(), { height: 844, scale: 1 });
  vi.stubGlobal("visualViewport", viewport);
  vi.stubGlobal("innerHeight", 844);
  const layout = vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function(this: HTMLElement) {
    return new DOMRect(0, 0, 390, this.matches(".composer-surface") ? 180 : 44);
  });
  const panel = ref<string | null>("emoji");
  const shell = await mountShell(390, { activeNavigationId: "chats" }, () => h(Composer as Component,
    { formFactor: "mobile", activePanel: panel.value, onTogglePanel: (value: string | null) => { panel.value = value; } },
    { "media-panel": () => h("button", "Pick") }));
  try {
    const slot = shell.get<HTMLElement>(".composer-tray").element;
    shell.get<HTMLTextAreaElement>("textarea").element.focus();
    await shell.vm.$nextTick();
    expect(slot.style.height).toBe("180px");
    const resize = async (inset: number) => {
      viewport.height = 844 - inset;
      viewport.dispatchEvent(new Event("resize"));
      await shell.vm.$nextTick();
    };
    await resize(270);
    await shell.get(".composer-toolbar__emoji").trigger("click");
    expect(slot.style.height).toBe("0px");
    expect(slot.inert).toBe(true);
    await resize(180);
    expect(parseFloat(slot.style.height)).toBeCloseTo(60);
    expect(slot.inert).toBe(false);
    await resize(90);
    expect(parseFloat(slot.style.height)).toBeCloseTo(120);
    await resize(0);
    expect(slot.style.height).toBe("");
  } finally {
    shell.unmount();
    layout.mockRestore();
  }
});
