/** A local result kind of the global search page (spec/global-search-layout-vectors.json, PLAN D3). */
export type FlareGlobalSearchKind = "friends" | "groups" | "messages" | "services";

export interface FlareGlobalSearchSection {
  kind: FlareGlobalSearchKind | "recentConversations";
  ids: string[];
}

export interface FlareGlobalSearchLayout {
  sections: FlareGlobalSearchSection[];
  /** Show the quick access rows (添加好友, 服务中心): an empty query only. */
  quickAccess: boolean;
  /** Show the 查找用户或群号 row; the remote search starts only when it is chosen. */
  lookup: boolean;
  /** A non-empty query with no local hit: say only this device was searched. */
  localEmpty: boolean;
}

const RESULT_ORDER: readonly FlareGlobalSearchKind[] = ["friends", "groups", "messages", "services"];
/** How many recent conversations an empty query lists. */
const RECENT_CONVERSATION_LIMIT = 6;

/**
 * The page for `query`: when it is blank, the first six recent conversations (most recent first) and the quick access
 * rows; else the non-empty local kinds in the fixed order (friends, groups, messages, services) with their ids
 * unchanged, then the lookup row. The kit never sends the query to the server by itself.
 */
export function flareLayoutGlobalSearch(
  query: string,
  results: Partial<Record<FlareGlobalSearchKind, readonly string[]>>,
  recentConversations: readonly string[],
): FlareGlobalSearchLayout {
  if (!query.trim()) {
    const recent = recentConversations.slice(0, RECENT_CONVERSATION_LIMIT);
    return { sections: recent.length ? [{ kind: "recentConversations", ids: recent }] : [], quickAccess: true, lookup: false, localEmpty: false };
  }
  const sections = RESULT_ORDER.filter((kind) => results[kind]?.length).map((kind) => ({ kind, ids: [...results[kind]!] }));
  return { sections, quickAccess: false, lookup: true, localEmpty: sections.length === 0 };
}
