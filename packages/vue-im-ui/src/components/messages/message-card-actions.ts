import type { InjectionKey } from "vue";
import type { FlareMessageCardAction } from "../../shared/contracts/message-card-presentation";

export const messageCardActions: InjectionKey<{
  available: (action: FlareMessageCardAction) => boolean;
  invoke: (action: FlareMessageCardAction, messageId: string) => void;
}> = Symbol("flare-message-card-actions");
