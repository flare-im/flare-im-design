const STEPS: Record<string, "next" | "previous" | "down" | "up"> = {
  ArrowRight: "next", ArrowLeft: "previous", ArrowDown: "down", ArrowUp: "up",
};

/**
 * P6-5: where an arrow key moves focus in the "+" grid. Left and right go through the tiles in reading order,
 * up and down stay in the column; tiles that cannot be used (disabled, loading squares) are passed over. At the
 * edge focus stays. `enabled` is every tile in reading order, pages joined row after row.
 */
export function nextComposerActionTile(enabled: readonly boolean[], columns: number, from: number, key: string, rtl = false): number {
  const move = STEPS[key];
  if (!move) return from;
  const forward = move === "next" || move === "down";
  const horizontal = move === "next" || move === "previous";
  const step = (horizontal ? 1 : Math.max(1, columns)) * (forward !== (horizontal && rtl) ? 1 : -1);
  for (let at = from + step; at >= 0 && at < enabled.length; at += step) if (enabled[at]) return at;
  return from;
}
