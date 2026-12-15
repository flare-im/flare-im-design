import { watch } from "vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { listMessageMediaDownloadSources } from "../../utils/messageMedia";
import { messageTakesFocus } from "./timelineFocus";

type Source = { message: MessageLike; currentUserId: string };

export function messageMenuSource({ message, currentUserId }: Source, picture?: number): string {
  const mutation = message.lifecycle?.mutation;
  if (!messageTakesFocus(message) || mutation === "deleted" || mutation === "recalled") return "";
  const image = picture === undefined ? undefined : listMessageMediaDownloadSources(message, { currentUserId })
    .find(source => source.imageIndex === picture)?.fileId;
  return JSON.stringify([currentUserId, message.conversationId, message.senderId, message.clientMsgId || message.serverId,
    message.content?.contentType, picture, image]);
}

/** Track only the open surface. A pending row may acquire its server id once without moving the menu. */
export function useMessageMenuSource(
  props: Source, active: () => boolean, dismiss: () => void,
  anchor: () => Element | null | undefined, picture?: () => number | undefined,
) {
  watch([active, () => picture?.()], ([open, index], _, cleanup) => {
    if (!open) return;
    const stop = watch(
      [() => messageMenuSource(props, index), () => props.message.serverId],
      ([source], [previous, serverId]) => {
        if (source !== previous || serverId) dismiss();
      },
    );
    function onScroll(event: Event) {
      const el = anchor();
      if (el && event.target instanceof Node && event.target.contains(el)) dismiss();
    }
    window.addEventListener("blur", dismiss);
    window.addEventListener("scroll", onScroll, true);
    document.addEventListener("visibilitychange", dismiss);
    cleanup(() => {
      stop();
      window.removeEventListener("blur", dismiss);
      window.removeEventListener("scroll", onScroll, true);
      document.removeEventListener("visibilitychange", dismiss);
    });
  }, { flush: "sync" });
}
