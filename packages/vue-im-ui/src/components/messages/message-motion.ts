import { onScopeDispose, ref, watch, type ObjectDirective, type Ref } from "vue";
import { playMotion, stopMotion, usePageVisible, useReducedMotion } from "../../composables/motion";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import { messageContentTypeForUi } from "../../utils/messageContent";
import { localRow } from "../../utils/messageRows";
import { resolveMessageStatus } from "../../utils/messageStatus";
import { escapeSelectorValue } from "./useMessageListAnchor";
import type { MessageListProps } from "./MessageList.vue";

/** Consume at projection time. Only the existing tail follower may bring the body into view. */
export function useMessageEntry(
  props: MessageListProps, rows: Ref<readonly MessageLike[]>, root: Ref<HTMLElement | null>, following: Ref<boolean>,
) {
  const reduced = useReducedMotion();
  const visible = usePageVisible();
  const consumed = new WeakSet<object>();
  if (props.entry) consumed.add(props.entry.occurrence);
  let moving = 0;
  let frame = 0;
  let body: HTMLElement | null = null;
  function clear() {
    if (frame) cancelAnimationFrame(frame);
    frame = 0;
    if (body) stopMotion(body);
    body = null;
  }
  function readerMoves() {
    clear();
    if (moving) cancelAnimationFrame(moving);
    moving = requestAnimationFrame(() => { moving = 0; });
  }
  onScopeDispose(() => {
    clear();
    if (moving) cancelAnimationFrame(moving);
  });
  watch([rows, () => props.entry, () => props.conversationId, () => props.windowId, () => props.currentUserId,
    () => props.hasNewer, () => props.multiSelectMode, reduced, visible] as const,
  ([next, entry, chat, win, user, detached, selecting], [prev, , oldChat, oldWin, oldUser, wasDetached]) => {
    clear();
    if (!entry || consumed.has(entry.occurrence)) return;
    consumed.add(entry.occurrence);
    if (reduced.value || !visible.value || moving || !following.value || selecting || detached || wasDetached ||
        chat !== oldChat || win !== oldWin || user !== oldUser || next.length !== prev.length + 1) return;
    const last = next[next.length - 1];
    if (!user || last.senderId !== user || !last.clientMsgId.trim() || !localRow(last) ||
        last.localState?.isLocal === false || resolveMessageStatus(last) === "failed" || resolveMessageId(last) !== entry.rowId ||
        ["system", "notification", "placeholder", "custom"].includes(messageContentTypeForUi(last.content?.contentType))) return;
    if (prev.some((row, i) => resolveMessageId(row) !== resolveMessageId(next[i]) || resolveMessageId(row) === entry.rowId)) return;
    frame = requestAnimationFrame(() => {
      frame = 0;
      const list = root.value;
      if (!list || !following.value) return;
      const leaf = list.querySelector<HTMLElement>(`[data-message-id="${escapeSelectorValue(entry.rowId)}"] .message-bubble-body`);
      if (!leaf) return;
      const area = list.getBoundingClientRect();
      const box = leaf.getBoundingClientRect();
      if (box.height <= 0 || box.width <= 0 || box.bottom <= area.top || box.top >= area.bottom ||
          box.left >= area.right || box.right <= area.left) return;
      body = leaf;
      playMotion(leaf, "sent");
    });
  });
  const batch = ref(false);
  watch(() => props.selectedIds, (next = [], prev = []) => {
    const before = new Set(prev);
    const added = next.filter(id => !before.has(id)).length;
    batch.value = prev.length - next.length + 2 * added > 1;
  });
  return { readerMoves, batch };
}

// Vue commits all updated leaves in a flush before this microtask. Multiple changes stay static.
const pending = new WeakMap<Element, HTMLElement | null>();
function fadeOne(el: HTMLElement | null) {
  const list = el?.closest(".message-list");
  if (!el || !list) return;
  if (pending.has(list)) {
    pending.set(list, null);
    return;
  }
  pending.set(list, el);
  queueMicrotask(() => {
    const only = pending.get(list);
    pending.delete(list);
    if (only && list.contains(only)) playMotion(only, "peer");
  });
}

export const vMessageStatus: ObjectDirective<HTMLElement, string> = {
  updated(el, { value, oldValue }) {
    if (value !== oldValue) fadeOne(el.querySelector("[data-status-tag]"));
  },
};

export const vMessageChange: ObjectDirective<HTMLElement, MessageLike> = {
  updated(el, { value, oldValue: old }) {
    if (!old || value === old || value.senderId !== old.senderId || el.classList.contains("message-row--selectable")) return;
    if (value.isRecalled !== old.isRecalled || value.lifecycle?.mutation !== old.lifecycle?.mutation ||
        value.lifecycle?.ephemeral !== old.lifecycle?.ephemeral) {
      const hint = el.querySelector<HTMLElement>(".message-recalled-hint");
      if (hint) return fadeOne(hint);
    }
    if (value.isEdited && !old.isEdited) return fadeOne(el.querySelector(".message-meta-row__edited"));
    const status = resolveMessageStatus(value);
    if (status !== resolveMessageStatus(old)) {
      return fadeOne(el.querySelector(status === "failed" ? ".message-failed-badge" : ".message-meta-row__mark"));
    }
    if (!value.reactions?.length || value.reactions === old.reactions) return;
    const before = new Map(old.reactions?.map(item => [item.emoji, Boolean(item.selected)]));
    const changes = value.reactions.filter(item => before.get(item.emoji) !== Boolean(item.selected));
    if (changes.length === 1 && value.reactions.length >= before.size) {
      fadeOne(el.querySelectorAll<HTMLElement>(".flare-reaction-pill")[value.reactions.indexOf(changes[0])]);
    }
  },
};
