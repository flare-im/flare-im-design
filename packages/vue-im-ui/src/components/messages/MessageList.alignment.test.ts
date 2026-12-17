// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { h, ref, type Component } from "vue";
import { describe, expect, it } from "vitest";
import vectors from "../../../../../spec/message-grouping-vectors.json";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { defaultMessageLifecycle } from "../../shared/contracts/message-lifecycle";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageBubble from "./MessageBubble.vue";
import MessageList from "./MessageList.vue";

type AlignmentCase = (typeof vectors.alignmentCases)[number];
type AlignmentRow = AlignmentCase["rows"][number] & {
  senderName?: string;
  senderRole?: string;
  roleBadge?: string;
};
const alignmentCases: Array<Omit<AlignmentCase, "rows"> & { rows: AlignmentRow[] }> = vectors.alignmentCases;

function messagesFor(rows: AlignmentRow[]): MessageLike[] {
  return rows.map((row, index) => {
    const at = 1_792_632_600_000 + index * 30_000;
    const content = row.surface === "card"
      ? { contentType: "card", cardType: "user", id: "card-user", title: "Card" }
      : { contentType: "text", text: row.id };
    return {
      serverId: row.id, clientMsgId: row.id, senderId: row.senderId,
      senderDisplayName: row.senderName ?? row.senderId,
      senderRole: row.senderRole === "owner" ? "owner" : undefined,
      conversationSeq: index + 1, createdAt: at, clientCreatedAt: at, messageType: 1,
      content, status: "read", isRecalled: false, isRead: true,
      timelineKey: row.id, timelineSortTs: at, attributes: {},
    };
  });
}

describe("message alignment vectors", () => {
  it.each(alignmentCases)("$name", (vector) => {
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: vector.locale ?? "en-US", layoutMode: "pc" },
      slots: { default: () => h("div", { dir: vector.direction }, [
        h(MessageList as Component, {
          messages: messagesFor(vector.rows), conversationKind: vector.conversationKind,
          alignment: vector.alignment, currentUserId: "me", hasOlder: false,
        }),
      ]) },
    });
    try {
      const bubbles = host.findAllComponents(MessageBubble);
      expect(bubbles).toHaveLength(vector.rows.length);
      for (const [index, expected] of vector.rows.entries()) {
        const bubble = bubbles[index];
        const row = bubble.props("rowPresentation")!;
        expect(row.avatarPlacement, expected.id).toBe(expected.side);
        expect(row.tail, expected.id).toBe(expected.tail);
        expect(bubble.find(".message-avatar").exists(), expected.id).toBe(expected.avatar);
        const name = bubble.find(".message-meta__name");
        expect(name.exists(), expected.id).toBe(expected.name);
        if (expected.name) expect(name.text(), expected.id).toBe(expected.senderName ?? expected.senderId);
        expect(bubble.findAll(".message-meta .flare-tag").map(tag => tag.text()), expected.id)
          .toEqual(expected.roleBadge ? [expected.roleBadge] : []);
        expect(bubble.attributes("data-surface"), expected.id).toBe(expected.surface);
        expect(bubble.classes().includes("message-row--self"), expected.id).toBe(expected.senderId === "me");
        expect(bubble.classes().includes("message-row--trailing"), expected.id).toBe(expected.side === "trailing");
        if (expected.surface === "card") expect(bubble.get(".im-contact-card").text()).toContain("Card");
        if (expected.surface === "bubble") {
          const painted = bubble.get(".message-bubble");
          expect(painted.classes().includes("message-bubble-self"), expected.id).toBe(expected.outgoing);
          if (expected.outgoing) {
            expect(painted.attributes("aria-label")).toMatch(expected.roleBadge ? /^我，群主/ : /^You/);
          }
        }
      }
    } finally {
      host.unmount();
    }
  });

  it.each([
    ["split", true],
    ["leading", false],
  ])("places an outgoing ephemeral card on the row's side in %s mode", (alignment, trailing) => {
    const [message] = messagesFor(alignmentCases[0].rows);
    const host = mount(FlareUiProvider, {
      slots: { default: () => h(MessageList as Component, {
        messages: [{ ...message, lifecycle: { ...defaultMessageLifecycle, ephemeral: "burnAfterRead" } }],
        currentUserId: "me", hasOlder: false, alignment,
      }) },
    });
    try {
      const card = host.get(".ephemeral-card");
      expect(card.element.closest(".message-row")?.classList.contains("message-row--trailing")).toBe(trailing);
    } finally {
      host.unmount();
    }
  });

  it("realigns a mounted row without replacing it", async () => {
    const alignment = ref("split");
    const host = mount(FlareUiProvider, {
      slots: { default: () => h(MessageList as Component, {
        messages: messagesFor(alignmentCases[0].rows), currentUserId: "me", hasOlder: false, alignment: alignment.value,
      }) },
    });
    try {
      const row = host.get("[data-message-id=own-first]").element;
      expect(host.findComponent(MessageBubble).props("rowPresentation")?.avatarPlacement).toBe("trailing");
      alignment.value = "leading";
      await host.vm.$nextTick();
      expect(host.get("[data-message-id=own-first]").element).toBe(row);
      expect(host.findComponent(MessageBubble).props("rowPresentation")?.avatarPlacement).toBe("leading");
    } finally {
      host.unmount();
    }
  });
});
