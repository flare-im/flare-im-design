/** Display and action state supplied by the host's card projection. */
export type FlareMessageCardAction =
  | "confirmAnnouncement"
  | "checkIn"
  | "acceptSchedule"
  | "declineSchedule"
  | "joinChain"
  | "openMiniProgram"
  | "acceptGroupInvite"
  | "openDiscussion"
  | "openDraft";

export type FlareMessageCardPresentation = {
  label: string;
  title: string;
  body?: string;
  status?: string;
  previewUrl?: string;
  details?: readonly { label: string; value: string }[];
  actions?: readonly { action: FlareMessageCardAction; label: string }[];
};
