import type { PluginUiSession } from "@flareim/core-sdk/plugin-ui";

interface PollDraft {
  values?: Record<string, unknown>;
}

// The application replaces the session on every account change. Stale callbacks
// can therefore only address the old account's memory.
const drafts = new WeakMap<PluginUiSession, Map<string, PollDraft>>();

export function openPollDraft(session: PluginUiSession, conversationId: string): PollDraft {
  let recent = drafts.get(session);
  if (!recent) drafts.set(session, recent = new Map());
  const draft = recent.get(conversationId) ?? {};
  recent.delete(conversationId);
  recent.set(conversationId, draft);
  if (recent.size > 32) recent.delete(recent.keys().next().value!);
  return draft;
}
