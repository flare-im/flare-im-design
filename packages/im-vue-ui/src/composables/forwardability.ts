import { shallowRef } from "vue";

/** The facts of this moment `message.action_availability` needs and the message itself does not carry. */
export interface MessageActionContext {
  multiSelectMode: boolean;
  /** Not acknowledged by the server yet. */
  isPending: boolean;
  isFailed: boolean;
  isPinned: boolean;
  isConnected: boolean;
}

/**
 * What one message allows right now, as Core's `message.action_availability` answers it. Core's TypeScript package has
 * no typed model for it yet, so the kit names the fields its menu reads.
 */
export interface MessageActionAvailability {
  canReply: boolean;
  /** False for a recalled or deleted message, a pending one, and a plugin card whose contribution does not declare
   * `forwardable` (a red packet). `message.forward` refuses the same sources. */
  canForward: boolean;
  canCopy: boolean;
  canEdit: boolean;
  canDelete: boolean;
  canRecall: boolean;
  canPin: boolean;
  canUnpin: boolean;
  canReact: boolean;
  canMultiSelect: boolean;
  canSave: boolean;
  canResend: boolean;
}

type AvailabilityPort = {
  actionAvailability(messageId: string, context: MessageActionContext): Promise<MessageActionAvailability | null>;
};

/** A loaded message as the forwardability reader sees it. */
export interface ForwardabilitySource {
  /** The id the host's views name it by (the kit's message id). */
  id: string;
  /** The id Core finds it by: its client message id, else its server id. */
  coreId: string;
  /**
   * Changes when a fact the answer depends on changes (its status, recalled, edited, its server id, pinned, the
   * connection): the answer is read again.
   */
  revision?: string | number;
  /**
   * The facts of this moment Core's answer depends on and the message does not carry (pending, failed, pinned,
   * connected). A source that gives them gets Core's whole answer as its menu availability (撤回, 置顶, 删除, 重发 …),
   * as the native kits' message menu reads it. One without is read with neutral facts, and its menu only loses 转发
   * where Core refuses it.
   */
  context?: Partial<MessageActionContext>;
}

// Only the message's own facts decide whether it can be forwarded; pending, pinned and the connection are the
// views' facts, so they are left neutral unless the host gives them.
const NEUTRAL: MessageActionContext = { multiSelectMode: false, isPending: false, isFailed: false, isPinned: false, isConnected: true };

/**
 * How long an answer is trusted. Core may judge a rule by the moment it is read (a recall window): an older answer is
 * read again, as the native apps' message menu does.
 */
export const MESSAGE_ACTION_SNAPSHOT_MAX_AGE_MS = 30_000;

type KnownAnswer = {
  revision: string;
  at: number;
  answer: MessageActionAvailability;
  source: ForwardabilitySource;
};

/**
 * What Core says the loaded messages allow (`message.action_availability`). Which cannot be forwarded (`canForward`
 * false): a recalled or deleted message, a plugin card whose contribution does not declare `forwardable` (a red
 * packet) — the same rule `createForward` refuses sources by. Hosts pass `menuAvailability` as the kit message menu's
 * `menuConfig.availability` and `unforwardable` to the batch toolbar's `unforwardableIds`, so neither offers a forward
 * Core would refuse. For a source read with its context, `menuAvailability` is Core's whole answer: the menu offers
 * an action only where the kit's own rule and Core both allow it.
 *
 * `menuAvailability` reads the answers reactively, as the kit's menu contract asks: a menu that is open when Core's
 * answer arrives, or when the answer changes (the message was recalled), narrows in place. An answer older than
 * `maxAgeMs` still stands while it is read again, and the open menu then follows the new one.
 *
 * `read` asks only for messages it has no answer for at their revision; a message Core does not store yet is asked
 * again on the next read, and one whose answer is older than `maxAgeMs` when a menu reads it. `reset` (another
 * conversation, sign-out) drops every answer and any read in flight.
 */
export function createMessageForwardability(options: {
  messages: () => AvailabilityPort | Promise<AvailabilityPort>;
  onError?: (error: unknown) => void;
  /** How long an answer is trusted (default {@link MESSAGE_ACTION_SNAPSHOT_MAX_AGE_MS}). */
  maxAgeMs?: number;
  /** The clock; tests pass a fixed one. */
  now?: () => number;
}) {
  const maxAgeMs = options.maxAgeMs ?? MESSAGE_ACTION_SNAPSHOT_MAX_AGE_MS;
  const now = options.now ?? (() => Date.now());
  const unforwardable = shallowRef<ReadonlySet<string>>(new Set());
  /** Core's whole answers, for the sources read with their context. */
  const snapshots = shallowRef<ReadonlyMap<string, MessageActionAvailability>>(new Map());
  const known = new Map<string, KnownAnswer>();
  const reading = new Set<string>();
  let generation = 0;

  const revisionOf = (source: ForwardabilitySource) => String(source.revision ?? "");
  const expired = (entry: KnownAnswer) => now() - entry.at >= maxAgeMs;

  function publish() {
    const next = new Set<string>();
    for (const [id, entry] of known) if (!entry.answer.canForward) next.add(id);
    const current = unforwardable.value;
    if (next.size !== current.size || [...next].some((id) => !current.has(id))) unforwardable.value = next;

    const whole = new Map<string, MessageActionAvailability>();
    for (const [id, entry] of known) if (entry.source.context) whole.set(id, entry.answer);
    const shown = snapshots.value;
    if (whole.size !== shown.size || [...whole].some(([id, answer]) => shown.get(id) !== answer)) snapshots.value = whole;
  }

  /** New or moved messages; with `renewExpired`, also those whose answer is past its age (a menu reading it). */
  async function ask(sources: readonly ForwardabilitySource[], renewExpired: boolean): Promise<void> {
    const mine = generation;
    const fresh = sources.filter((source) => {
      if (!source.id || reading.has(source.id)) return false;
      const entry = known.get(source.id);
      return !entry || entry.revision !== revisionOf(source) || (renewExpired && expired(entry));
    });
    if (!fresh.length) return;
    for (const source of fresh) reading.add(source.id);
    try {
      const port = await options.messages();
      await Promise.all(fresh.map(async (source) => {
        try {
          const answer = await port.actionAvailability(source.coreId || source.id, { ...NEUTRAL, ...source.context });
          if (mine !== generation) return;
          if (answer) known.set(source.id, { revision: revisionOf(source), at: now(), answer, source });
          else known.delete(source.id);
        } catch (error) {
          options.onError?.(error);
        }
      }));
    } catch (error) {
      options.onError?.(error);
    } finally {
      if (mine === generation) for (const source of fresh) reading.delete(source.id);
    }
    if (mine === generation) publish();
  }

  /**
   * Asks for the messages it has no answer for at their revision. An answer past its age is not asked for here (every
   * loaded message would be asked again with each change of the window), but when a menu reads it.
   */
  function read(sources: readonly ForwardabilitySource[]): Promise<void> {
    return ask(sources, false);
  }

  function reset() {
    generation += 1;
    known.clear();
    reading.clear();
    if (unforwardable.value.size) unforwardable.value = new Set();
    if (snapshots.value.size) snapshots.value = new Map();
  }

  /**
   * The kit menu's `availability` for the message the views name `id`: Core's whole answer for a message read with its
   * context, else no 转发 where Core refuses it, else no say. An expired answer is read again (after this call, so a
   * menu being drawn is not changed under it) and stands until the new one lands.
   */
  function menuAvailability(id: string): Partial<MessageActionAvailability> | null {
    const whole = snapshots.value.get(id);
    const forwardRefused = unforwardable.value.has(id);
    const entry = known.get(id);
    if (entry && expired(entry) && !reading.has(id)) {
      const source = entry.source;
      queueMicrotask(() => { void ask([source], true); });
    }
    if (whole) return whole;
    return forwardRefused ? { canForward: false } : null;
  }

  return { unforwardable, read, reset, menuAvailability };
}
