// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";
import FlareDrawer from "./FlareDrawer.vue";
import FlareSelect from "../form/FlareSelect.vue";
import FlareScreen from "../layout/FlareScreen.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => {
  host?.unmount();
  host = undefined;
  document.body.innerHTML = "";
  document.body.style.overflow = "";
});

function reset(): void {
  host?.unmount();
  host = undefined;
  document.body.innerHTML = "";
}

interface MountOptions {
  slots?: Record<string, () => unknown>;
  bottomSheet?: boolean;
  nativeBack?: boolean;
}

function mountDrawer(
  props: Record<string, unknown>,
  options: MountOptions = {},
) {
  const state = reactive<Record<string, unknown>>({ open: true, ...props });
  const events: string[] = [];
  const handlers: Array<() => boolean> = [];
  const adapter = {
    onNativeBack(handler: () => boolean) {
      handlers.push(handler);
      return () => handlers.splice(handlers.indexOf(handler), 1);
    },
  };
  host = mount(
    defineComponent({
      setup() {
        useFlareI18nProvider("en-US");
        useFlarePlatformProvider({
          adapter,
          capabilities: {
            nativeBack: options.nativeBack ?? false,
            bottomSheet: options.bottomSheet ?? false,
          },
        });
        return () =>
          h(
            FlareDrawer as Component,
            {
              ...state,
              onClose: () => events.push("close"),
              onBack: () => events.push("back"),
            },
            {
              default: () => h("button", { class: "row" }, "Row"),
              ...options.slots,
            },
          );
      },
    }),
    { attachTo: document.body },
  );
  return { state, events, handlers };
}

const surface = () =>
  document.body.querySelector('[role="dialog"]') as HTMLElement;
const button = (label: string) =>
  surface().querySelector<HTMLButtonElement>(`[aria-label="${label}"]`);
const escape = () =>
  document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
// 真键盘事件从获得焦点的元素出发、冒泡到 document,并且可取消 —— 捕获阶段的监听才先于冒泡的那些,preventDefault 才留得下痕迹。
const pressEscape = (from: Element) =>
  from.dispatchEvent(
    new KeyboardEvent("keydown", {
      key: "Escape",
      bubbles: true,
      cancelable: true,
    }),
  );

describe("FlareDrawer DOM contract", () => {
  it("is a named, modal dialog surface stamped drawer, docked to the inline end over the shared scrim", async () => {
    mountDrawer({ title: "Group details" });
    await nextTick();
    expect(surface().getAttribute("aria-modal")).toBe("true");
    expect(surface().getAttribute("aria-label")).toBe("Group details");
    expect(surface().dataset.flarePresentation).toBe("drawer");
    expect(surface().dataset.flarePlacement).toBe("end");
    expect(surface().classList).toContain("flare-drawer--end");
    expect(surface().querySelector("h2")?.textContent).toBe("Group details");
    const scrim = surface().parentElement!;
    expect(scrim.classList).toContain("flare-overlay-scrim");
    expect(scrim.classList).toContain("flare-drawer-scrim--end");
  });

  it("docks to the start edge when asked", async () => {
    mountDrawer({ title: "Filters", placement: "start" });
    await nextTick();
    expect(surface().dataset.flarePlacement).toBe("start");
    expect(surface().classList).toContain("flare-drawer--start");
    expect(surface().parentElement!.classList).toContain(
      "flare-drawer-scrim--start",
    );
  });

  it("names itself from label, then a localized fallback", async () => {
    mountDrawer({ label: "Settings", showClose: false });
    await nextTick();
    expect(surface().getAttribute("aria-label")).toBe("Settings");
    // Page content that brings its own header: no title, no actions, no close → no header row.
    expect(surface().querySelector("header")).toBeNull();
    reset();
    mountDrawer({});
    await nextTick();
    expect(surface().getAttribute("aria-label")).toBe("Side panel");
  });

  it("takes a per-instance width through its own style and is full width on the phone form factor", async () => {
    mountDrawer({ title: "A", width: "360px" });
    await nextTick();
    expect(surface().style.getPropertyValue("--flare-drawer-width")).toBe(
      "360px",
    );
    expect(surface().classList).not.toContain("flare-drawer--compact");
    reset();
    mountDrawer({ title: "A" }, { bottomSheet: true });
    await nextTick();
    expect(surface().classList).toContain("flare-drawer--compact");
    reset();
    mountDrawer({ title: "A", docked: true }, { bottomSheet: true });
    await nextTick();
    expect(surface().classList).not.toContain("flare-drawer--compact");
    expect(surface().classList).toContain("flare-drawer--docked");
  });

  it("draws header actions as chrome and a sticky footer after the body", async () => {
    mountDrawer(
      { title: "Profile" },
      {
        slots: {
          actions: () => h("button", { class: "edit" }, "Edit"),
          footer: () => h("button", { class: "save" }, "Save"),
        },
      },
    );
    await nextTick();
    expect(
      surface().querySelector(".edit")!.closest("[data-flare-overlay-chrome]"),
    ).not.toBeNull();
    expect(
      surface().querySelector("footer.flare-drawer__footer .save"),
    ).not.toBeNull();
  });

  it("pads shared content by default and only full-bleed hosts explicitly opt out", async () => {
    mountDrawer({ title: "User details" });
    await nextTick();
    expect(surface().querySelector(".flare-drawer__body")!.classList).toContain(
      "flare-drawer__body--padded",
    );
    reset();
    mountDrawer({ title: "Full workspace", contentPadding: "none" });
    await nextTick();
    expect(
      surface().querySelector(".flare-drawer__body")!.classList,
    ).not.toContain("flare-drawer__body--padded");
  });
  it("opts admin footers into compact density without shrinking other mobile clients", async () => {
    const slots = { footer: () => h("button", { class: "save" }, "Save") };
    mountDrawer({ title: "Ordinary client" }, { bottomSheet: true, slots });
    await nextTick();
    expect(surface().querySelector("footer")!.classList).not.toContain(
      "flare-drawer__footer--compact",
    );
    reset();
    mountDrawer(
      { title: "Admin editor", footerDensity: "compact" },
      { bottomSheet: true, slots },
    );
    await nextTick();
    expect(surface().querySelector("footer")!.classList).toContain(
      "flare-drawer__footer--compact",
    );
    expect(surface().querySelector(".save")).not.toBeNull();
  });

  it("gives initial focus to the content, not to the header buttons", async () => {
    mountDrawer({ title: "Details", showBack: true });
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector(".row"));
  });
});

describe("FlareDrawer navigation and closing", () => {
  it("closes from the close button, Escape and the scrim", async () => {
    const { events } = mountDrawer({ title: "Details" });
    await nextTick();
    button("Close")!.click();
    escape();
    surface().click();
    (surface().parentElement as HTMLElement).click();
    await nextTick();
    expect(events).toEqual(["close", "close", "close"]);
  });

  it("with showBack, the back button, Escape and the platform back go back one page; the scrim still closes", async () => {
    const { events, handlers } = mountDrawer(
      { title: "Members", showBack: true },
      { nativeBack: true },
    );
    await nextTick();
    expect(handlers).toHaveLength(1);
    button("Back")!.click();
    escape();
    handlers[0]();
    await nextTick();
    expect(events).toEqual(["back", "back", "back"]);
    (surface().parentElement as HTMLElement).click();
    button("Close")!.click();
    expect(events).toEqual(["back", "back", "back", "close", "close"]);
  });

  it("leaves an Escape that closes an inner Select popover to the Select: no back, and the next Escape goes back", async () => {
    const { events } = mountDrawer(
      { title: "Privacy", showBack: true },
      {
        slots: {
          default: () =>
            h(FlareSelect as Component, {
              title: "Profile visibility",
              options: [
                { value: "all", label: "Everyone" },
                { value: "friends", label: "Friends" },
              ],
              modelValue: "all",
            }),
        },
      },
    );
    await nextTick();
    const trigger = surface().querySelector<HTMLElement>('[role="combobox"]')!;
    trigger.click();
    await nextTick();
    expect(trigger.getAttribute("aria-expanded")).toBe("true");
    pressEscape(trigger);
    await nextTick();
    expect(trigger.getAttribute("aria-expanded")).toBe("false");
    expect(events).toEqual([]);
    pressEscape(trigger);
    await nextTick();
    expect(events).toEqual(["back"]);
  });

  it("follows showBack as it changes while open: the platform back closes on the root page", async () => {
    const { state, events, handlers } = mountDrawer(
      { title: "Settings" },
      { nativeBack: true },
    );
    await nextTick();
    handlers.at(-1)!();
    expect(events).toEqual(["close"]);
    state.showBack = true;
    await nextTick();
    handlers.at(-1)!();
    expect(events).toEqual(["close", "back"]);
  });

  it("blocks every way out while not dismissible and disables the header buttons", async () => {
    const { state, events, handlers } = mountDrawer(
      { title: "Saving", showBack: true, dismissible: false },
      { nativeBack: true },
    );
    await nextTick();
    expect(button("Back")!.disabled).toBe(true);
    expect(button("Close")!.disabled).toBe(true);
    button("Back")!.click();
    button("Close")!.click();
    escape();
    handlers.at(-1)!();
    (surface().parentElement as HTMLElement).click();
    await nextTick();
    expect(events).toEqual([]);
    state.dismissible = true;
    await nextTick();
    escape();
    expect(events).toEqual(["back"]);
  });

  it("moves focus to the heading when the host swaps pages inside it", async () => {
    const { state } = mountDrawer({ title: "Settings" });
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector(".row"));
    // The host pushes a page: back appears and the title changes.
    state.showBack = true;
    state.title = "Privacy";
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector("h2"));
    expect(document.activeElement?.textContent).toBe("Privacy");
  });

  it("leaves focus alone when only the title changes and focus is still inside", async () => {
    const { state } = mountDrawer({ title: "Members (3)" });
    await nextTick();
    await nextTick();
    const row = surface().querySelector(".row");
    expect(document.activeElement).toBe(row);
    state.title = "Members (4)";
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(row);
  });

  it("does not steal focus back to the heading when a child focuses a content input during showBack transition", async () => {
    const { state } = mountDrawer(
      { title: "Review", showBack: true },
      { slots: { default: () => h("div", [h("button", { class: "row" }, "Edit"), h("input", { class: "amount" })]) } },
    );
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector(".row"));
    state.showBack = false;
    state.title = "Send red packet";
    // Child explicitly focuses the error/amount input while returning from sub-step.
    (surface().querySelector(".amount") as HTMLInputElement).focus();
    await nextTick();
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector(".amount"));
  });

  it("locks the page scroll while open and restores it when closed", async () => {
    const { state } = mountDrawer({ title: "Details" });
    await nextTick();
    expect(document.body.style.overflow).toBe("hidden");
    state.open = false;
    await nextTick();
    expect(document.body.style.overflow).toBe("");
  });
});

describe("FlareDrawer with a page that brings its own header", () => {
  it("focuses the page's search field before its back button", async () => {
    mountDrawer({ title: "Find people" }, { slots: {
      default: () => h(FlareScreen as Component, { title: "Find people", back: true, onBack: () => {} },
        () => h("input", { type: "search", "aria-label": "Search people" })),
    } });
    await nextTick();
    expect(document.activeElement).toBe(surface().querySelector('input[type="search"]'));
  });

  // The host's page stack inside the drawer: the root has no way back, every pushed page is a kit screen with a back key
  // that pops one page (a plugin page, which also pops its own pages first).
  async function mountStack(depth: number, options: MountOptions = {}) {
    const stack = reactive({ depth });
    const Pages = defineComponent({
      setup() {
        return () =>
          stack.depth === 0
            ? h("button", { class: "row" }, "Root")
            : h(
                FlareScreen as Component,
                { key: stack.depth, title: `Page ${stack.depth}`, back: true, onBack: () => { stack.depth -= 1; } },
                () => h("p", "Body"),
              );
      },
    });
    const mounted = mountDrawer(
      { title: "Settings", showClose: true },
      { ...options, slots: { default: () => h(Pages) } },
    );
    await nextTick();
    return { ...mounted, stack };
  }

  it("draws no header row of its own while the page has one; the title stays its accessible name", async () => {
    const { stack } = await mountStack(1);
    expect(surface().querySelector(".flare-drawer__header")).toBeNull();
    expect(surface().getAttribute("aria-label")).toBe("Settings");
    expect(surface().querySelector(".flare-screen__title")?.textContent).toBe("Page 1");
    stack.depth = 0;
    await nextTick();
    expect(surface().querySelector(".flare-drawer__header h2")?.textContent).toBe("Settings");
    expect(button("Close")).not.toBeNull();
  });

  it("goes back one page on Escape, and closes only once no page inside has a way back", async () => {
    const { stack, events } = await mountStack(2);
    escape();
    await nextTick();
    expect(stack.depth).toBe(1);
    expect(events).toEqual([]);
    escape();
    await nextTick();
    expect(stack.depth).toBe(0);
    expect(events).toEqual([]);
    escape();
    await nextTick();
    expect(events).toEqual(["close"]);
  });

  it("goes back one page on the platform back, then closes on the root", async () => {
    const { stack, events, handlers } = await mountStack(1, { nativeBack: true });
    handlers.at(-1)!();
    await nextTick();
    expect(stack.depth).toBe(0);
    expect(events).toEqual([]);
    handlers.at(-1)!();
    await nextTick();
    expect(events).toEqual(["close"]);
  });

  it("still closes from the scrim on a page with its own header", async () => {
    const { stack, events } = await mountStack(1);
    surface().parentElement!.click();
    await nextTick();
    expect(events).toEqual(["close"]);
    expect(stack.depth).toBe(1);
  });
});
