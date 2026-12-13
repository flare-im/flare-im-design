/** A local result kind of the global search page (spec/global-search-layout-vectors.json, PLAN D3). */
export type FlareGlobalSearchKind = "friends" | "groups" | "messages" | "services";

export interface FlareGlobalSearchSection {
  kind: FlareGlobalSearchKind | "recent";
  ids: string[];
}

export interface FlareGlobalSearchLayout {
  sections: FlareGlobalSearchSection[];
  /** Show the 查找用户或群号 row; the remote search starts only when it is chosen. */
  lookup: boolean;
  /** A non-empty query with no local hit: say only this device was searched. */
  localEmpty: boolean;
}

const RESULT_ORDER: readonly FlareGlobalSearchKind[] = ["friends", "groups", "messages", "services"];

/**
 * The page for `query`: the recent queries when it is blank, else the non-empty local kinds in the fixed order
 * (friends, groups, messages, services) with their ids unchanged, then the lookup row. The kit never sends the
 * query to the server by itself.
 */
export function flareLayoutGlobalSearch(
  query: string,
  results: Partial<Record<FlareGlobalSearchKind, readonly string[]>>,
  recent: readonly string[],
): FlareGlobalSearchLayout {
  if (!query.trim()) {
    return { sections: recent.length ? [{ kind: "recent", ids: [...recent] }] : [], lookup: false, localEmpty: false };
  }
  const sections = RESULT_ORDER.filter((kind) => results[kind]?.length).map((kind) => ({ kind, ids: [...results[kind]!] }));
  return { sections, lookup: true, localEmpty: sections.length === 0 };
}
