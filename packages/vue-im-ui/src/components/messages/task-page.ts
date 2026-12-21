import { flareLayout } from "../../design-system/theme/layout-tokens";

export type FlareTaskLayoutState = "detail" | "list" | "split";

/** Minimum inline width (px) for side-by-side list + detail (= layout.readableWidth). */
export const FLARE_TASK_SPLIT_MIN_WIDTH = flareLayout.readableWidth;
/** Minimum viewport height (px) to keep side-by-side list + detail; shorter windows switch screen-by-screen. */
export const FLARE_TASK_SPLIT_MIN_HEIGHT = 560;

export const FLARE_TASK_DRAWER_WIDTHS = {
  narrow: "var(--flare-component-sheet-width, var(--flare-size-component-sheet-width))",
  split: "var(--flare-size-layout-directory-content-max-width)",
} as const;

export function canFlareTaskSplit(viewportWidth: number, viewportHeight: number): boolean {
  return viewportWidth - flareLayout.touchTarget >= FLARE_TASK_SPLIT_MIN_WIDTH &&
    viewportHeight >= FLARE_TASK_SPLIT_MIN_HEIGHT;
}

export function resolveFlareTaskLayout(input: {
  taskId?: string;
  selectedTaskId?: string;
  canSplit: boolean;
}): FlareTaskLayoutState {
  if (input.taskId) return "detail";
  if (!input.selectedTaskId) return "list";
  return input.canSplit ? "split" : "detail";
}

export function flareTaskDrawerWidth(layout: FlareTaskLayoutState): string {
  return layout === "split" ? FLARE_TASK_DRAWER_WIDTHS.split : FLARE_TASK_DRAWER_WIDTHS.narrow;
}

export interface FlareTaskRow {
  version: number;
  attachments: FlareTaskAttachment[];
  history: FlareTaskRevision[];
  historyCount: number;
  taskId: string;
  title: string;
  status: string;
  description?: string | null;
  creatorId: string;
  deadlineMs?: number | null;
  cancelledBy?: string | null;
  assigneeIds: readonly string[];
  assigneeCount: number;
  doneCount: number;
  done: readonly { userId: string }[];
  pending: readonly { userId: string }[];
  viewerAction: string;
  canManage: boolean;
}

export interface FlareTaskAttachment { fileId: string; name: string; contentType: string; sizeBytes: number }
export interface FlareTaskRecipient { userId: string; kind: string }
export interface FlareTaskUpdate { taskId: string; version: number; actorId: string; kind: string; atMs: number }
export interface FlareTaskRevision {
  version: number;
  atMs: number;
  actorId: string;
  changes: { field: string; before?: string | null; after?: string | null; added: string[]; removed: string[] }[];
  recipients: FlareTaskRecipient[];
}
export interface FlareTaskDraft {
  title: string;
  description?: string;
  deadlineMs?: number;
  assigneeIds: string[];
  attachments: FlareTaskAttachment[];
}
export type FlareTaskReader = (file: FlareTaskAttachment) => Promise<Blob>;
export type FlareTaskPeople = ReadonlyMap<string, { name: string; avatar?: string }>;
