import { createApp, h, nextTick, ref } from "vue";
import "../../../packages/vue-im-ui/src/design-system/styles/index.css";
import FlareUiProvider from "../../../packages/vue-im-ui/src/design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../../packages/vue-im-ui/src/shared/contracts/messageRow";
import MessageList from "../../../packages/vue-im-ui/src/components/messages/MessageList.vue";

const start = Date.UTC(2025, 0, 14);
const minute = 60_000;
const day = 24 * 60 * minute;

function message(seq: number, time = start + seq * minute): MessageLike {
  return {
    serverId: `message-${seq}`, clientMsgId: `client-${seq}`, senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: seq, createdAt: time, clientCreatedAt: time, messageType: 1,
    content: { contentType: "text", text: `Message ${seq}` }, status: "read", isRead: true, isRecalled: false,
    timelineKey: `server:message-${seq}`, timelineSortTs: time,
  };
}

const failedTime = start - 3 * day;
const failed: MessageLike = {
  ...message(0), serverId: "", clientMsgId: "failed-send", senderId: "me", senderDisplayName: "Me",
  createdAt: failedTime, clientCreatedAt: failedTime, timelineSortTs: failedTime, timelineKey: "client:failed-send",
  content: { contentType: "text", text: "Failed local send" }, status: "failed", isRead: false,
  localState: { isLocal: true, failed: true, sortTs: failedTime },
};

export function mountMessageListPagingFixture(insertBelowFailure: boolean) {
  const confirmed = Array.from({ length: 30 }, (_, index) => message(index + 1));
  const messages = ref([failed, ...confirmed.slice(10)]);
  const hasOlder = ref(false);
  const loadingOlder = ref(false);
  const host = document.createElement("div");
  document.body.replaceChildren(host);

  async function loadOlder() {
    loadingOlder.value = true;
    await nextTick();
    const older = Array.from({ length: 10 }, (_, index) => message(
      index + 1, start + (index + 1) * minute - (insertBelowFailure ? 0 : 4 * day),
    ));
    messages.value = insertBelowFailure ? [failed, ...older, ...confirmed.slice(10)] : [
      ...older, failed, ...confirmed.slice(10),
    ];
    hasOlder.value = false;
    loadingOlder.value = false;
  }

  createApp(() => h(FlareUiProvider, { themeMode: "light", locale: "en-US", layoutMode: "pc" }, {
    default: () => h("section", { style: "width:640px;height:400px" }, [h(MessageList, {
      conversationId: "paging", currentUserId: "me", messages: messages.value,
      hasOlder: hasOlder.value, loadingOlder: loadingOlder.value, onLoadOlder: loadOlder,
    })]),
  })).mount(host);
  return () => { hasOlder.value = true; };
}
