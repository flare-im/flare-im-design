// MessageList's setup, in parts: intents, rows, the located row, the reading position and swipe to reply.
import type { FlareMessageIntent } from "../../shared/contracts/message-intent";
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
  (event: "intent", intent: FlareMessageIntent): void;
  (event: "files-drop", files: File[]): void;
  (event: "atBottomChange", atBottom: boolean): void;
  (event: "load-older"): void;
  (event: "load-newer"): void;
  (event: "jump-to-latest"): void;
}

export function useMessageList(props: MessageListProps, emit: MessageListEmit) {
  provideVoicePlayback();
  const intents = useMessageListIntents(props, emit);
  const rows = useMessageListRows(props, intents);
  const locate = useMessageListLocate({ ...intents, ...rows });
  const scroll = useMessageListScroll(props, emit, { ...intents, ...rows, ...locate });
  const swipeReply = useMessageListSwipeReply(props, { ...intents, ...locate, ...scroll });
  return { ...intents, ...rows, ...locate, ...scroll, ...swipeReply };
}
