// @vitest-environment happy-dom
import { mount, flushPromises } from "@vue/test-utils";
import { h, nextTick, shallowRef, type Component } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { defaultMessageLifecycle } from "../../shared/contracts/message-lifecycle";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageList, { type MessageListProps } from "./MessageList.vue";
import PluginSimpleBlock from "./plugin/PluginSimpleBlock.vue";

function row(id: string, changes: Partial<MessageLike> = {}): MessageLike {
  return {
    clientMsgId: id, serverId: "", timelineKey: id, senderId: "me", senderDisplayName: "Ivy",
    createdAt: 100000, clientCreatedAt: 100000, timelineSortTs: 100000, conversationSeq: 0,
    content: { contentType: "text", text: { text: id } }, status: "sending", messageType: 1,
    isRecalled: false, isRead: false, localState: { isLocal: true }, ...changes,
  };
}
const first = row("one");
const sent = row("two");
const entry = { rowId: "two", occurrence: {} };
const cleanup: (() => void)[] = [];
afterEach(() => {
  while (cleanup.length) cleanup.pop()!();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});
function setup(initial: Partial<MessageListProps> = {}) {
  const rendered: { el: HTMLElement; from: Keyframe; timing: KeyframeAnimationOptions; cancel: ReturnType<typeof vi.fn> }[] = [];
  const media = Object.assign(new EventTarget(), { matches: false });
  vi.stubGlobal("matchMedia", () => media);
  const animate = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "animate");
  Object.defineProperty(HTMLElement.prototype, "animate", {
    configurable: true, value(this: HTMLElement, [from]: Keyframe[], timing: KeyframeAnimationOptions) {
      const animation = Object.assign(new EventTarget(), { cancel: vi.fn() });
      rendered.push({ el: this, from, timing, cancel: animation.cancel });
      return animation;
    },
  });
  cleanup.push(() => animate ? Object.defineProperty(HTMLElement.prototype, "animate", animate) : Reflect.deleteProperty(HTMLElement.prototype, "animate"));
  let top = 40;
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function(this: HTMLElement) {
    return this.matches(".message-list") ? new DOMRect(0, 0, 300, 300) : new DOMRect(8, top, 90, 40);
  });
  const props = shallowRef<MessageListProps>({ currentUserId: "me", conversationId: "chat", messages: [first], hasOlder: false, ...initial });
  const host = mount(FlareUiProvider, {
    attachTo: document.body, props: { layoutMode: "pc", themeMode: "light", locale: "en-US" },
    slots: { default: () => h(MessageList as Component, props.value) },
  });
  const list = host.get<HTMLElement>(".message-list");
  // happy-dom does not inherit the provider's CSS shorthand on all descendants.
  const read = CSSStyleDeclaration.prototype.getPropertyValue;
  vi.spyOn(CSSStyleDeclaration.prototype, "getPropertyValue").mockImplementation(function(this: CSSStyleDeclaration, name) {
    return name === "--flare-transition-fast" ? "150ms cubic-bezier(.22,1,.36,1)" : read.call(this, name);
  });
  cleanup.push(() => host.unmount());
  const update = async (messages: MessageLike[], changes: Partial<MessageListProps> = {}) => {
    props.value = { ...props.value, messages, ...changes };
    await nextTick();
    await flushPromises();
    await new Promise(requestAnimationFrame);
    await flushPromises();
  };
  return { update, host, rendered, media, list, move: (y: number) => { top = y; } };
}

describe("one-shot message paint", () => {
  it("plays only the visible local body, stops live and does not replay on enrichment or ACK", async () => {
    const { update, rendered, media, host } = setup();
    await update([first, sent], { entry });
    expect(rendered).toHaveLength(1);
    expect(rendered[0].el).toBe(host.get('[data-message-id="two"] .message-bubble-body').element);
    expect(rendered[0].from).toMatchObject({ opacity: "var(--flare-opacity-sent)", translate: "0 var(--flare-size-component-sent-offset)" });
    expect(rendered[0].timing.duration).toBe(150);
    media.matches = true;
    media.dispatchEvent(new Event("change"));
    expect(rendered[0].cancel).toHaveBeenCalledOnce();
    media.matches = false;
    media.dispatchEvent(new Event("change"));
    await update([first, { ...sent }]);
    await update([first, { ...sent, serverId: "ack", conversationSeq: 1, timelineKey: "server:ack", status: "sent" }]);
    expect(rendered.filter(it => it.from.translate)).toHaveLength(1);
  });
  it.each(["remote", "batch", "prepend", "ack", "hidden", "reduced", "other", "window", "system", "scroll", "select", "no entry"])(
    "does not infer or defer entry for %s", async reason => {
      const { update, host, rendered, move, media, list } = setup();
      if (reason === "hidden") move(400);
      if (reason === "reduced") media.matches = true;
      if (reason === "scroll") await list.trigger("wheel");
      const last = reason === "remote" ? row("two", { senderId: "peer" })
        : reason === "ack" ? row("two", { serverId: "two", conversationSeq: 3 })
        : reason === "system" ? row("two", { content: { contentType: "system" } }) : sent;
      const rows = reason === "batch" ? [first, row("extra"), last] : reason === "prepend" ? [last, first] : [first, last];
      await update(rows, {
        entry: reason === "no entry" ? undefined : entry,
        windowId: reason === "window" ? "elsewhere" : undefined,
        conversationId: reason === "other" ? "other" : "chat", multiSelectMode: reason === "select",
      });
      expect(host.find(".message-row--fresh").exists()).toBe(false);
      move(40);
      media.matches = false;
      await update([...rows]);
      expect(rendered.filter(it => it.from.translate)).toHaveLength(0);
    },
  );
  it("consumes entry silently when the lifecycle has already failed", async () => {
    const { update, rendered, host } = setup();
    await update([first, row("two", { lifecycle: { ...defaultMessageLifecycle, transfer: "failed" } })], { entry });
    expect(host.find(".message-failed-badge").exists()).toBe(true);
    expect(rendered).toHaveLength(0);
  });
  it("follows lifecycle-only failure and retry, ignoring stale receipt changes", async () => {
    const { update, rendered, host } = setup();
    const failed = row("one", { lifecycle: { ...defaultMessageLifecycle, send: "failed" } });
    await update([failed]);
    expect(rendered.at(-1)?.el).toBe(host.get(".message-failed-badge").element);
    await update([{ ...failed, status: "failed" }]);
    expect(rendered).toHaveLength(1);
    await update([{ ...failed, status: "failed", lifecycle: { ...defaultMessageLifecycle, send: "sending" } }]);
    expect(rendered.at(-1)?.el).toBe(host.get(".message-meta-row__mark").element);
  });
  it("reserves one mark through failure and retry, fades only the changed slot and skips a batch", async () => {
    const { update, host, rendered } = setup({ messages: [first, sent] });
    const slot = host.get('[data-message-id="two"] .message-meta-row__mark').element;
    await update([first, { ...sent, status: "failed" }]);
    expect(host.get('[data-message-id="two"] .message-meta-row__mark').element).toBe(slot);
    expect(host.find(".message-failed-badge").exists()).toBe(true);
    await update([first, sent]);
    expect(rendered.at(-1)?.el).toBe(slot);
    rendered.length = 0;
    await update([{ ...first, status: "sent" }, { ...sent, status: "sent" }]);
    expect(rendered).toHaveLength(0);
  });
  it("fades only a new reaction or edited label, never a count or removed content", async () => {
    const { update, host, rendered } = setup();
    const body = host.get(".message-bubble-body").element;
    const reacted = { ...first, reactions: [{ emoji: "👍", count: 1 }] };
    await update([reacted]);
    expect(rendered.at(-1)?.el).toBe(host.get(".flare-reaction-pill").element);
    await update([{ ...first, reactions: [{ emoji: "👍", count: 2 }] }]);
    expect(rendered).toHaveLength(1);
    await update([{ ...first, isEdited: true }]);
    expect(host.get(".message-bubble-body").element).toBe(body);
    expect(rendered.at(-1)?.el.textContent).toMatch(/edited/i);
    await update([{ ...first, isRecalled: true }]);
    expect(host.find(".message-bubble-body").exists()).toBe(false);
    expect(rendered.at(-1)?.el).toBe(host.get(".message-recalled-hint").element);
  });
});

it("suppresses multi-row tint transitions and keeps checkbox semantics immediate", async () => {
  const { host, update } = setup({ messages: [first, sent], multiSelectMode: true });
  await update([first, sent], { selectedIds: ["one", "two"] });
  expect(host.findAll('[role="checkbox"][aria-checked="true"]')).toHaveLength(2);
  expect(host.get(".message-list").classes()).toContain("message-list--batch");
  await update([first, sent], { selectedIds: ["two"] });
  expect(host.get(".message-list").classes()).not.toContain("message-list--batch");
});

it("paints only the updated plugin status within a timeline", async () => {
  const { list, rendered } = setup();
  const block = { kind: "status" as const, text: "Before", tone: "info" as const };
  const tag = mount(PluginSimpleBlock, { attachTo: list.element, props: { block } });
  cleanup.push(() => tag.unmount());
  await tag.setProps({ block: { ...block, text: "After" } });
  await flushPromises();
  expect(rendered.at(-1)?.el.textContent).toBe("After");
});

it("moves inline text without turning its final paragraph into a block or requiring SDK fields", async () => {
  const { update, rendered } = setup();
  const style = document.createElement("style");
  style.textContent = ".message-bubble-body { display: inline; }";
  document.head.append(style);
  cleanup.push(() => style.remove());
  await update([first, { ...sent, localState: undefined }], { entry });
  expect(rendered[0]?.from).toMatchObject({ position: "relative", top: "var(--flare-size-component-sent-offset)" });
});
