import type { FlareLocationValue } from "./location";
import type { FlareMessageCardAction } from "./message-card-presentation";
import type { MessageLike } from "./messageRow";

export type FlareMessageIntent = { messageId: string } & (
  | { action: "reply" | "swipeReply" | "edit" | "delete" | "mark" | "preview" | "forward" | "recall" | "multiSelect" | "toggleSelect" | "openFile" | "readReceiptOpen" | "resumeUpload" | "cancelUpload" }
  | { action: FlareMessageCardAction }
  | { action: "locate"; targetMessageId: string }
  | { action: "openLink"; url: string }
  | { action: "pin"; pinned: boolean; scope: "conversation" | "self" }
  | { action: "react"; emoji: string }
  | { action: "copy"; copied: boolean }
  | { action: "mediaAction"; mediaAction: "download" | "openFolder"; pictureIndex?: number }
  | { action: "resend"; clientMsgId: string }
  | { action: "extension"; actionId: string }
  | { action: "vote"; optionIndex: number }
  | { action: "taskToggle"; done: boolean }
  | { action: "cardOpen" | "senderOpen"; userId: string }
  | { action: "locationOpen"; location: FlareLocationValue }
  | { action: "openEphemeral"; message: MessageLike }
);

export type FlareMessageIntentAction = FlareMessageIntent["action"];
