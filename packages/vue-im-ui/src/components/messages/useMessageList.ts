// MessageList's setup, in parts: intents, rows, the located row, the reading position and swipe to reply.
import type { FlareLocationValue } from "../../shared/contracts/location";
import type { MessageListProps } from "./MessageList.vue";
import { useMessageListIntents } from "./useMessageListIntents";
import { useMessageListRows } from "./useMessageListRows";
import { useMessageListLocate } from "./useMessageListLocate";
import { useMessageListScroll } from "./useMessageListScroll";
import { useMessageListSwipeReply } from "./useMessageListSwipeReply";
import { provideVoicePlayback } from "./voice-playback";

export type { MessageListProps };
/** MessageList's emit: the events its setup raises. */
export interface MessageListEmit {
  (event: "openLink", url: string): void;
  (event: "files-drop", files: File[]): void;
  (event: "reply", messageId: string): void;
  (event: "resend", clientMsgId: string): void;
  (event: "atBottomChange", atBottom: boolean): void;
  (event: "load-older"): void;
  (event: "load-newer"): void;
  (event: "jump-to-latest"): void;
  (event: "locate-message", messageId: string): void;
  (event: "vote", messageId: string, optionIndex: number): void;
  (event: "taskToggle", messageId: string, done: boolean): void;
  (event: "cardOpen", messageId: string, userId: string): void;
  (event: "locationOpen", messageId: string, location: FlareLocationValue): void;
  (event: "readReceiptOpen", messageId: string): void;
  (event: "openFile", messageId: string): void;
  (event: "swipeReply", messageId: string): void;
}

export function useMessageList(props: MessageListProps, emit: MessageListEmit) {
  provideVoicePlayback();
  const intents = useMessageListIntents(props, emit);
  const rows = useMessageListRows(props, intents);
  const locate = useMessageListLocate({ ...intents, ...rows });
  const scroll = useMessageListScroll(props, emit, { ...intents, ...rows, ...locate });
  const swipeReply = useMessageListSwipeReply(props, emit, { ...intents, ...locate, ...scroll });
  return { ...intents, ...rows, ...locate, ...scroll, ...swipeReply };
}
