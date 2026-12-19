/** One message's actions in the sheet's and the pointer menu's three sections (spec/message-menu-layout-vectors.json). */
export interface FlareMessageMenuLayout {
  /** The icon row: at most four ids. */
  quick: string[];
  /** Neutral rows. */
  list: string[];
  /** The red section at the bottom. */
  danger: string[];
}

const QUICK_PRIORITY = ["resend", "reply", "forward", "save", "locate", "copy", "copyImage", "multiSelect", "pin", "unpin"];
const LIST_ORDER = ["edit", "save", "locate", "copy", "copyImage", "multiSelect", "preview", "mark", "pin", "pinSelf", "unpin", "scan", "report"];
const DANGER_IDS = ["recall", "deleteSelf", "deleteForMembers"];

/**
 * Lays out the legal action ids (any order): the first four of the quick priority, the danger ids at the bottom,
 * every other id in list order and then unknown host or plugin ids in their input order. Nothing fills the quick row.
 */
export function flareLayoutMessageMenu(actions: readonly string[]): FlareMessageMenuLayout {
  const present = new Set(actions);
  const danger = DANGER_IDS.filter((id) => present.has(id));
  const quick = QUICK_PRIORITY.filter((id) => present.has(id)).slice(0, 4);
  const placed = new Set([...quick, ...danger]);
  const list = [
    ...LIST_ORDER.filter((id) => present.has(id) && !placed.has(id)),
    ...actions.filter((id, index) => actions.indexOf(id) === index && !placed.has(id) && !LIST_ORDER.includes(id) && !QUICK_PRIORITY.includes(id)),
  ];
  return { quick, list, danger };
}
