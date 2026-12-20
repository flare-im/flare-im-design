import { describe, expect, it } from "vitest";
import { defaultMessageLifecycle } from "../shared/contracts/message-lifecycle";
import type { MessageLike } from "../shared/contracts/messageRow";
import { messageActionAvailability, messageCopyBody } from "./messageActionAvailability";

const context = { currentUserId: "me", isConnected: true, isPending: false, isPinned: false, isFailed: false, multiSelectMode: false };
function row(content: MessageLike["content"], messageType = 1): MessageLike {
  return {
    serverId: "s-1", clientMsgId: "c-1", senderId: "ivy", senderDisplayName: "Ivy", conversationSeq: 4,
    createdAt: 1, clientCreatedAt: 1, messageType, content, status: "sent", isRecalled: false, isRead: false,
    timelineKey: "server:s-1", timelineSortTs: 1, attributes: {},
  };
}

describe("copy availability", () => {
  it("copies text the core sends flattened, the shape real messages arrive in", () => {
    expect(messageActionAvailability(row({ contentType: "text", text: "Ship it" }), context).canCopy).toBe(true);
  });

  it("still copies a data-bag text body", () => {
    expect(messageActionAvailability(row({ contentType: "text", data: { text: "Ship it" } }), context).canCopy).toBe(true);
  });

  it("offers no copy for media without a body", () => {
    expect(messageActionAvailability(row({ contentType: "image", source: { url: "/a.webp" } }, 2), context).canCopy).toBe(false);
  });

  it("unwraps a quote reply body for copy without falling back to the quoted preview", () => {
    const quotedText = row({
      contentType: "quote",
      data: {
        quotedTextPreview: "original quoted text",
        currentContent: { contentType: "text", data: { text: "sdfsa" } },
      },
    }, 11);
    expect(messageCopyBody(quotedText)).toBe("sdfsa");
    expect(messageActionAvailability(quotedText, context).canCopy).toBe(true);

    const quotedFlattened = row({
      contentType: "quote",
      quotedTextPreview: "original quoted text",
      currentContent: { contentType: "text", text: "flattened reply" },
    }, 11);
    expect(messageCopyBody(quotedFlattened)).toBe("flattened reply");
    expect(messageActionAvailability(quotedFlattened, context).canCopy).toBe(true);

    const quotedRich = row({
      contentType: "quote",
      data: {
        quotedTextPreview: "original quoted text",
        currentContent: { contentType: "rich_text", data: { plainText: "rich reply" } },
      },
    }, 11);
    expect(messageCopyBody(quotedRich)).toBe("rich reply");
    expect(messageActionAvailability(quotedRich, context).canCopy).toBe(true);

    const quotedImage = row({
      contentType: "quote",
      data: {
        quotedTextPreview: "original quoted text",
        currentContent: { contentType: "image", data: { source: { url: "/a.webp" } } },
      },
    }, 11);
    expect(messageCopyBody(quotedImage)).toBe("");
    expect(messageActionAvailability(quotedImage, context).canCopy).toBe(false);

    const missingCurrent = row({
      contentType: "quote",
      data: { quotedTextPreview: "must never be copied" },
    }, 11);
    expect(messageCopyBody(missingCurrent)).toBe("");
    expect(messageActionAvailability(missingCurrent, context).canCopy).toBe(false);

    const recalledQuote: MessageLike = { ...quotedText, isRecalled: true };
    const deletedQuote: MessageLike = { ...quotedText, lifecycle: { ...defaultMessageLifecycle, mutation: "deleted" } };
    const ephemeralQuote: MessageLike = { ...quotedText, lifecycle: { ...defaultMessageLifecycle, ephemeral: "burnAfterRead" } };
    for (const blocked of [recalledQuote, deletedQuote, ephemeralQuote]) {
      expect(messageCopyBody(blocked)).toBe("");
      expect(messageActionAvailability(blocked, context).canCopy).toBe(false);
    }
  });
});
