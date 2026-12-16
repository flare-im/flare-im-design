// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, ref, type Component } from "vue";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareFilterTabs from "../general/FlareFilterTabs.vue";
import FlareConnectionNotice from "../shell/FlareConnectionNotice.vue";
import FlareConversationListContainer from "./FlareConversationListContainer.vue";
import FlareConversationList from "./FlareConversationList.vue";

const animations: { el: HTMLElement; frames: Keyframe[]; timing: KeyframeAnimationOptions; cancel: () => void }[] = [];
const original = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "animate");
let host: ReturnType<typeof mount>;
// happy-dom does not inherit the generated custom properties from :root.
const tokens = document.createElement("style");
tokens.textContent = "* { --flare-transition-fast: 150ms ease-out; --flare-transition-normal: 200ms ease-out; }";
beforeEach(() => {
  document.head.append(tokens);
  Object.defineProperty(HTMLElement.prototype, "animate", {
    configurable: true,
    value(this: HTMLElement, frames: Keyframe[], timing: KeyframeAnimationOptions) {
      const animation = Object.assign(new EventTarget(), { el: this, frames, timing, cancel: vi.fn() });
      animations.push(animation);
      return animation;
    },
  });
});
afterEach(() => {
  host?.unmount();
  if (original) Object.defineProperty(HTMLElement.prototype, "animate", original);
  else Reflect.deleteProperty(HTMLElement.prototype, "animate");
  tokens.remove();
  animations.length = 0;
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

function render(component: Component, props: () => Record<string, unknown>) {
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(component, props());
    },
  }), { attachTo: document.body });
}
async function update() {
  await nextTick();
  await nextTick();
}
const row = (id: number, unreadCount = 0) => ({ id: String(id), displayName: String(id), lastMessagePreview: "Text", unreadCount });
function list() {
  const items = ref(Array.from({ length: 20 }, (_, i) => row(i)));
  const filterKey = ref("all");
  render(FlareConversationList, () => ({ items: items.value, estimatedRowHeight: 60, filterKey: filterKey.value }));
  const root = host.get(".im-conv-list").element as HTMLElement;
  Object.defineProperty(root, "clientHeight", { value: 300 });
  const geometry = { scrollHeight: 1200 };
  Object.defineProperty(root, "scrollHeight", { get: () => geometry.scrollHeight });
  return { root, items, filterKey, geometry };
}

describe("List motion", () => {
  it.each([false, true])("moves the quiet rule between measured centers, rtl=%s", async (rtl) => {
    const active = ref("all");
    const count = ref(0);
    const appearance = ref("quiet");
    const left = rtl ? [158, 30] : [30, 158];
    vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
      const first = this.closest("button")?.previousElementSibling === null;
      return new DOMRect(left[first ? 0 : 1], 10, first ? 40 : 80, 40);
    });
    render(FlareFilterTabs, () => ({
      modelValue: active.value, appearance: appearance.value, dir: rtl ? "rtl" : "ltr",
      options: [{ value: "all", label: "All" }, { value: "new", label: "New", badge: count.value }],
    }));
    active.value = "new";
    await update();
    expect(animations).toHaveLength(1);
    expect(animations[0].timing.duration).toBe(200);
    expect(animations[0].frames[0].translate).toBe(`${rtl ? 108 : -148}px`);
    expect(animations[0].el.closest("button")?.getAttribute("aria-selected")).toBe("true");
    await host.get('[aria-selected="true"]').trigger("click");
    count.value++;
    await update();
    appearance.value = "filled";
    active.value = "all";
    await update();
    expect(animations).toHaveLength(1);
  });

  it("keeps the first visible survivor at its own offset on deletion and pinning", async () => {
    const { items, root } = list();
    root.scrollTop = 137;
    await host.get(".im-conv-list").trigger("scroll");
    items.value.splice(2, 1);
    await update();
    expect(root.scrollTop).toBe(77);
    items.value.unshift(items.value.pop()!);
    await update();
    expect(root.scrollTop).toBe(137);
    expect(animations).toHaveLength(0);
  });

  it("holds screen Y through a reconnect strip and a row measured taller above the reader", async () => {
    const observers: ResizeObserverCallback[] = [];
    vi.stubGlobal("ResizeObserver", class {
      constructor(callback: ResizeObserverCallback) { observers.push(callback); }
      observe() {}
      unobserve() {}
      disconnect() {}
    });
    const { root } = list();
    observers[0]([], {} as ResizeObserver);
    root.scrollTop = 137;
    await host.get(".im-conv-list").trigger("scroll");
    vi.spyOn(root, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 27, 300, 300));
    observers[0]([], {} as ResizeObserver);
    await update();
    expect(root.scrollTop).toBe(164);
    const row = host.get('[data-conversation-id="1"]').element;
    const change = { target: row, borderBoxSize: [{ blockSize: 78 }] } as unknown as ResizeObserverEntry;
    observers[1]([change], {} as ResizeObserver);
    await update();
    expect(root.scrollTop).toBe(182);
    observers[1]([change], {} as ResizeObserver);
    await update();
    expect(root.scrollTop).toBe(182);
  });

  it("holds a list read at its end there when a row in the window is measured taller", async () => {
    const observers: ResizeObserverCallback[] = [];
    vi.stubGlobal("ResizeObserver", class {
      constructor(callback: ResizeObserverCallback) { observers.push(callback); }
      observe() {}
      unobserve() {}
      disconnect() {}
    });
    const { root, geometry } = list();
    observers[0]([], {} as ResizeObserver);
    root.scrollTop = 900;
    await host.get(".im-conv-list").trigger("scroll");
    geometry.scrollHeight = 1232;
    const row = host.get('[data-conversation-id="19"]').element;
    observers[1]([{ target: row, borderBoxSize: [{ blockSize: 92 }] } as unknown as ResizeObserverEntry], {} as ResizeObserver);
    await update();
    expect(root.scrollTop).toBe(932);
  });

  it("only cues a single new first row at rest and a single new badge", async () => {
    const { items } = list();
    items.value.unshift(row(100));
    await update();
    expect(animations.map(a => a.el.dataset.conversationId)).toEqual(["100"]);
    expect(animations[0].timing.duration).toBe(150);
    items.value[1] = row(0, 1);
    await update();
    expect(animations[1].el.classList.contains("im-conv-item__unread-pill")).toBe(true);
    items.value[1] = row(0, 5);
    await update();
    items.value[2] = row(1, 1);
    items.value[3] = row(2, 1);
    await update();
    items.value.unshift(row(101), row(102));
    await update();
    await host.get(".im-conv-list").trigger("pointerdown");
    items.value.unshift(row(103));
    await update();
    expect(animations).toHaveLength(2);
  });

  it("changes filter on a single list subtree and never replays on count updates", async () => {
    const { root, filterKey, items } = list();
    filterKey.value = "unread";
    items.value = [row(1, 1)];
    await update();
    items.value = [row(1, 5)];
    await update();
    expect(animations.map(a => a.el)).toEqual([root]);
    expect(host.findAll(".im-conv-list")).toHaveLength(1);
  });

  it("keeps the row under a pressed pointer at the top on a new arrival", async () => {
    const { root, items } = list();
    await host.get('[data-conversation-id="0"]').trigger("pointerdown");
    items.value.unshift(row(21));
    await update();
    expect(root.scrollTop).toBe(60);
    expect(animations).toHaveLength(0);
    window.dispatchEvent(new Event("pointercancel"));
  });

  it("only reveals the first result after loading", async () => {
    const status = ref("loading");
    render(FlareConversationListContainer, () => ({ state: { status: status.value } }));
    status.value = "ready";
    await update();
    status.value = "loading";
    await update();
    status.value = "ready";
    await update();
    expect(animations.map(a => a.el.className)).toEqual(["flare-list-container__body"]);
  });

  it("cues changed connection copy once and leaves its live region in place", async () => {
    const reason = ref("kicked");
    render(FlareConnectionNotice, () => ({ status: { phase: "actionRequired", reason: reason.value } }));
    const spoken = host.get('[role="status"]').element;
    reason.value = "expired";
    await update();
    expect(animations.map(a => a.timing.duration)).toEqual([150]);
    expect(host.get('[role="status"]').element).toBe(spoken);
  });
});
