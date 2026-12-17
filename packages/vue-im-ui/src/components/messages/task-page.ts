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
