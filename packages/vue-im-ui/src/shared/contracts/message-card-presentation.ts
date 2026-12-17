/** Display and action state supplied by the host's card projection. */
export type FlareMessageCardAction =
  | "confirmAnnouncement"
  | "checkIn"
  | "acceptSchedule"
  | "declineSchedule"
  | "joinChain"
  | "openMiniProgram"
  | "acceptGroupInvite"
  | "openPollDetails"
  | "openDiscussion"
  | "openDraft";

export type FlareMessageCardPresentation = {
  label: string;
  title: string;
  body?: string;
  status?: string;
  previewUrl?: string;
  participants?: readonly string[];
  details?: readonly { label: string; value: string }[];
  actions?: readonly { action: FlareMessageCardAction; label: string }[];
};
