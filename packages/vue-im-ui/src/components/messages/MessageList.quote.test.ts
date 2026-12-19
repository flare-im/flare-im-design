// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, type Component } from "vue";
import { describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageList from "./MessageList.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";

/**
 * A quote names the quoted message by the id the core knows it by. For a message this device sent
 * that is not the id the row is drawn with (the client id survives the send acknowledgement), so a
 * list that matched only the row id told the reader a message on screen did not exist (FR-114).
 */
function message(id: string, senderId: string, minute: number, content?: MessageLike["content"]): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId, senderDisplayName: senderId,
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: content ?? { contentType: "text", text: `message ${id}` }, status: "read",
    isRecalled: false, isRead: true, timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {},
  };
}

/** A reply to `quotedId`, the way the core stores one: a quote body carrying the quoted core id. */
function quoteOf(id: string, quotedId: string, minute: number): MessageLike {
  return message(id, "me", minute, {
    contentType: "quote",
    quote: {
      quotedMessageId: quotedId,
      quotedSenderId: "me",
      quotedTextPreview: "message 2",
      currentContent: { contentType: "text", text: "back to this" },
    },
  } as unknown as MessageLike["content"]);
}

/** The same reply as Core hands it to the host: the payload in the content envelope's `data`. */
function coreQuoteOf(id: string, quotedId: string, minute: number): MessageLike {
  return message(id, "me", minute, {
    contentType: "quote",
    data: { quotedMessageId: quotedId, quotedSenderId: "me", quotedTextPreview: "message 2", currentContent: { contentType: "text", text: "back to this" } },
  } as unknown as MessageLike["content"]);
}

function mountList(props: Record<string, unknown> = {}, listeners: Record<string, unknown> = {}) {
  const messages = [message("1", "ivy", 0), message("2", "me", 1), quoteOf("3", "server-2", 2)];
  const host = mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageList as Component, { currentUserId: "me", messages, hasOlder: false, ...props, ...listeners }) },
  });
  return { host, messages };
}

describe("MessageList locating a quoted message", () => {
  it.each([false, true])("keeps quote image actions separate from the one-line locate control, raw=%s", async raw => {
    const copy = vi.fn();
    const open = vi.fn();
    const locate = vi.fn();
    const target = { messageId: "server-3", part: "quote", imageIndex: 0 } as const;
    const reply = raw ? quoteOf("3", "server-2", 2) : {
      ...message("3", "me", 2), replyTo: "server-2", quoteSenderName: "Alex", quotePreview: "Image",
    };
    const { host } = mountList({
      messages: [{ ...reply, quotedImage: { target, additionalImages: 2 } }],
      menuConfig: { imageCopy: { state: () => "available", onCopyImage: copy, onOpenQuotedImage: open } },
    }, { availableIntents: ["locate"], onIntent: locate });
    await flushPromises();
    const image = host.get("[data-quote-image] button");
    expect(image.attributes("aria-label")).toBe("View quoted image");
    expect(image.text()).toContain("+2");
    await image.trigger("click");
    expect(open).toHaveBeenCalledWith(target);
    expect(locate).not.toHaveBeenCalled();
    await image.trigger("keydown", { key: "F10", shiftKey: true });
    await flushPromises();
    const menu = host.findAllComponents(FlareActionMenu).find(candidate => candidate.props("label") === "View quoted image")!;
    expect(menu.props("items").map(item => item.id)).toEqual(["copyImage", "locate"]);
    menu.vm.$emit("select", "copyImage");
    expect(copy).toHaveBeenCalledWith(target);
    await host.get(raw ? ".im-quote__source" : ".message-card-quote").trigger("click");
    expect(locate).toHaveBeenCalledWith(expect.objectContaining({ action: "locate", targetMessageId: "server-2" }));
    host.unmount();
  });

  it("does not reuse a quote snapshot as the body of a reply without current content", () => {
    const reply = {
      ...message("3", "me", 2, { contentType: "quote", data: { quotedMessageId: "server-2", quotedTextPreview: "old snapshot" } }),
      quotePreview: "Message recalled", textPreview: "old snapshot",
    };
    const { host } = mountList({ messages: [reply] });
    expect(host.get(".im-quote__source strong").text()).toBe("Message recalled");
    expect(host.get(".im-quote__body").text()).toBe("[Message]");
    expect(host.text()).not.toContain("old snapshot");
    host.unmount();
  });

  it("renders the projected summary for a plain reply and sends the source id to locate", async () => {
    const onLocateMessage = vi.fn();
    const reply = { ...message("3", "me", 2), replyTo: "server-2", quoteSenderName: "Alex", quotePreview: "current edited text" };
    const { host } = mountList({ messages: [reply] }, { availableIntents: ["locate"], onIntent: onLocateMessage });
    const quote = host.get(".message-card-quote");
    expect(quote.text()).toBe("Alex · current edited text");
    expect(quote.find("svg").exists()).toBe(false);
    await quote.trigger("click");
    expect(onLocateMessage).toHaveBeenCalledWith(expect.objectContaining({ action: "locate", targetMessageId: "server-2" }));
    expect(host.text()).toContain("message 3");
    host.unmount();
  });

  it("does not announce or navigate to a hidden original when its source row still has an old body", () => {
    const source = { ...message("2", "me", 1), isRecalled: true };
    const reply = { ...coreQuoteOf("3", "server-2", 2), quotePreview: "Message recalled" };
    const { host } = mountList({ messages: [source, reply] }, { availableIntents: ["locate"], onIntent: vi.fn() });
    expect(host.get(".im-quote__source").text()).toContain("Message recalled");
    expect(host.find(".im-quote__source--clickable").exists()).toBe(false);
    host.unmount();
  });

  it("uses the reader's card summary for the quote and the located announcement", async () => {
    const summary = "[Red packet] Good luck · Fully claimed";
    const card = message("2", "ivy", 1, { contentType: "custom", data: {}, summary });
    const reply = { ...coreQuoteOf("3", "server-2", 2), quotePreview: summary };
    const { host } = mountList({ messages: [card, reply], hasOlder: false });
    expect(host.get(".im-quote__source strong").text()).toBe(summary);
    await host.get(".im-quote__source--clickable").trigger("click");
    await nextTick();
    expect(host.get(".message-list__locate-announcement").text()).toContain(summary);
    host.unmount();
  });

  it("lets a quote in Core's content envelope jump to the row it names", async () => {
    const onLocateMessage = vi.fn();
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: { default: () => h(MessageList as Component, { currentUserId: "me", messages: [message("1", "ivy", 0), message("2", "me", 1), coreQuoteOf("3", "server-2", 2)], availableIntents: ["locate"], onIntent: onLocateMessage }) },
    });
    await host.get(".im-quote__source--clickable").trigger("click");
    expect(onLocateMessage).not.toHaveBeenCalled();
    host.unmount();
  });

  it("finds a row by the core's id for it, not only the id it is drawn with", async () => {
    const { host } = mountList();
    const list = host.findComponent(MessageList as Component);
    const api = list.vm as unknown as { scrollToMessage(id: string, smooth?: boolean): Promise<boolean> };
    // The row is drawn as `client-2`; the quote names it `server-2`.
    expect(await api.scrollToMessage("server-2", false)).toBe(true);
    expect(await api.scrollToMessage("client-2", false)).toBe(true);
    expect(await api.scrollToMessage("server-404", false)).toBe(false);
    host.unmount();
  });

  it("shows a quoted message it is drawing itself, and asks the host only for one it does not have", async () => {
    const onLocateMessage = vi.fn();
    const { host } = mountList({}, { availableIntents: ["locate"], onIntent: onLocateMessage });
    const quote = host.get(".im-quote__source--clickable");
    await quote.trigger("click");
    await nextTick();
    // The list has that message: it jumps there itself rather than asking the host to page history.
    expect(onLocateMessage).not.toHaveBeenCalled();
    host.unmount();

    const missing = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: {
        default: () => h(MessageList as Component, {
          currentUserId: "me",
          messages: [message("1", "ivy", 0), quoteOf("3", "server-gone", 2)],
          availableIntents: ["locate"],
          onIntent: onLocateMessage,
        }),
      },
    });
    await missing.get(".im-quote__source--clickable").trigger("click");
    expect(onLocateMessage).toHaveBeenCalledWith(expect.objectContaining({ action: "locate", targetMessageId: "server-gone" }));
    missing.unmount();
  });

  it("draws a quote nothing can reach as text rather than a control", async () => {
    const missing = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
      slots: {
        default: () => h(MessageList as Component, {
          currentUserId: "me",
          messages: [message("1", "ivy", 0), quoteOf("3", "server-gone", 2)],
        }),
      },
    });
    expect(missing.find(".im-quote__source--clickable").exists()).toBe(false);
    expect(missing.get(".im-quote__source").text()).toContain("message 2");
    missing.unmount();
  });
});
