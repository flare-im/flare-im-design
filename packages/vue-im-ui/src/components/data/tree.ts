/** One node of FlareTree / FlareTreeSelect. Keys are unique across the whole tree. */
export interface FlareTreeNode {
  key: string;
  label: string;
  description?: string;
  /** Cannot be checked or selected; a parent whose every leaf is disabled is disabled too. */
  disabled?: boolean;
  children?: readonly FlareTreeNode[];
}

/** Leaf labels by key, for a trigger that shows what is chosen. */
export function flareTreeLabels(nodes: readonly FlareTreeNode[]): Map<string, string> {
  const out = new Map<string, string>();
  const walk = (list: readonly FlareTreeNode[]) => list.forEach((node) => { out.set(node.key, node.label); walk(node.children ?? []); });
  walk(nodes);
  return out;
}
