import { CardErrorReason, cardErrorReasonOf } from "@flare-im/im-typescript-sdk";

export function cardFailureReasonOf(error: unknown): CardErrorReason | undefined {
  if (!error || typeof error !== "object" || !("machineReason" in error)) return undefined;
  return cardErrorReasonOf(typeof error.machineReason === "string" ? error.machineReason : undefined);
}

/** Selects the copy for a rejected friend request from a card using the SDK's structured reason. */
export function cardRequestFailureKey(error: unknown): "app.card.addDisabled" | "app.card.expired" | null {
  switch (cardFailureReasonOf(error)) {
    case CardErrorReason.ImCardAddDisabled: return "app.card.addDisabled";
    case CardErrorReason.ImCardShareNotFound:
    case CardErrorReason.ImCardReferralInvalid: return "app.card.expired";
    default: return null;
  }
}
