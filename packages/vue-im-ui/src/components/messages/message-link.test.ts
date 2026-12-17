// @vitest-environment happy-dom
import { enableAutoUnmount, mount } from "@vue/test-utils";
import { h, type Component } from "vue";
import { afterEach, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageList from "./MessageList.vue";

enableAutoUnmount(afterEach);

function message(seq: number, content: MessageLike["content"]): MessageLike {
  const createdAt = 1_736_922_600_000 + seq;
  return {
    serverId: `message-${seq}`, clientMsgId: "", senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: seq, createdAt, clientCreatedAt: createdAt, messageType: 1, content, status: "read",
    isRecalled: false, isRead: true, timelineKey: `server:message-${seq}`, timelineSortTs: createdAt,
  };
}

it("keeps mismatched links out of the timeline capture handler while forwarding file labels", async () => {
  const url = "https://docs.example.org/guide";
  const link = { type: "link", href: url, children: [{ type: "text", text: "https://README.md" }] };
  const docJson = JSON.stringify({ type: "doc", version: 2, children: [{ type: "paragraph", children: [link] }] });
  const messages = [
    message(1, { contentType: "link_card", data: { url, siteName: "README.md" } }),
    message(2, { contentType: "link_card", data: { url, siteName: "unrelated.example" } }),
    message(3, { contentType: "rich_text", data: { docJson } }),
  ];
  const onOpenLink = vi.fn();
  const host = mount(FlareUiProvider, {
    props: { locale: "en-US" },
    slots: { default: () => h(MessageList as Component, { currentUserId: "me", hasOlder: false, messages, availableIntents: ["openLink"], onIntent: onOpenLink }) },
  });
  await host.get("a.im-link-card").trigger("click");
  expect(onOpenLink).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ action: "openLink", url }));
  for (const selector of ["button.im-link-card", "button.fm-rich__run"]) {
    await host.get(selector).trigger("click");
    expect(onOpenLink).toHaveBeenCalledTimes(1);
    const dialog = document.querySelector('[role="dialog"]')!;
    expect(dialog.textContent).toContain("Unverified source");
    (dialog.querySelector("footer button") as HTMLButtonElement).click();
    await host.vm.$nextTick();
  }
});
