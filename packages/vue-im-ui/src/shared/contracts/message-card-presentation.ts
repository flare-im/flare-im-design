/** Display and action state supplied by the host's card projection. */
export type FlareMessageCardAction =
  | "confirmAnnouncement"
  | "checkIn"
  | "openCheckInDetails"
  | "acceptSchedule"
  | "declineSchedule"
  | "joinChain"
  | "openMiniProgram"
  | "acceptGroupInvite"
  | "openPollDetails"
  | "openDiscussion"
  | "openDraft"
  | "renewDraft"
  | "openScheduleDetails"
  | "tentativeSchedule"
  | "openChainDetails"
  | "openAnnouncementDetails"
  | "openTaskDetails"
  | "completeTask"
  | "openTopic";

type CardAction = { action: FlareMessageCardAction; label: string; appearance?: "link" | "secondary" | "tonal" };

export type FlareMessageCardPresentation = {
  kind?: "chain" | "schedule" | "announcement" | "checkIn" | "draft" | "task" | "miniProgram" | "topic" | "application" | "payment" | "groupInvitation";
  date?: { month: string; day: string };
  note?: string;
  recipientName?: string;
  amountLabel?: string;
  progress?: { completed: number; total: number; label: string };
  done?: boolean;
  headerAction?: CardAction;
  label: string;
  title: string;
  body?: string;
  status?: string;
  previewUrl?: string;
  participants?: readonly string[];
  details?: readonly { label: string; value: string }[];
  actions?: readonly CardAction[];
};
