import { computed, reactive, watch, type ComputedRef } from "vue";
import type { MessageMenuConfig, MessageMenuResolveContext } from "../../shared/config/messageMenu";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import type { MessageMediaDownloadUiState } from "../../shared/contracts/media";
import { listMessageMediaDownloadSources, type MessageMediaDownloadSource } from "../../utils/messageMedia";

/**
 * What the host does for a message list's pictures, videos and files. The kit never touches the SDK: these are the
 * three calls it needs, each keyed by the source's `fileId` (the stored file's id, else its address) — the key the
 * core records a save under when the host passes no `downloadKey`.
 */
export interface MessageMediaSaveHost {
  /** Save the file. Return false if a browser handles the download without a filesystem receipt. */
  save(source: MessageMediaDownloadSource, message: MessageLike): Promise<void | false>;
  /** Whether `key` is saved on this device and still there. Asked once per key when its message shows up. */
  isSaved(key: string): Promise<boolean>;
  /**
   * Shows the saved file of `key` — in the file manager, or wherever the platform can say it is. False when the file
   * is gone: its key becomes a download again.
   */
  reveal(key: string, source: MessageMediaDownloadSource, message: MessageLike): Promise<boolean>;
}

export interface MessageMediaSaves {
  /** For `FlareMessageList`'s `mediaDownloadStates`. */
  states: ComputedRef<Record<string, MessageMediaDownloadUiState>>;
  /** For `FlareMessageList`'s `menuConfig`: the menu offers "show in folder" for a saved file, else a download. */
  menuConfig: MessageMenuConfig;
  /** For `FlareMessageList`'s `mediaAction` event; `pictureIndex` names an album's picture. */
  onMediaAction(messageId: string, action: "download" | "openFolder", pictureIndex?: number): Promise<void>;
}

/**
 * A message list's save keys: a download until the file is saved, then its folder; a folder whose file is gone says
 * so in place (`moved`) and saving it again makes it a folder once more; a failed download says so in place
 * (`failed`) with a retry, never a toast (P6-8). Messages that carry the same file share the state. An album saves
 * the picture its menu was opened on; its message shows the state of the picture it last acted on, so the in-place
 * retry saves that picture again.
 */
export function useMessageMediaSaves(options: {
  messages: () => readonly MessageLike[];
  host: MessageMediaSaveHost;
  /** The signed-in user: a local path in their own message may be the save source. */
  currentUserId?: () => string | undefined;
}): MessageMediaSaves {
  const saved = reactive(new Set<string>());
  const downloading = reactive(new Set<string>());
  const failed = reactive(new Set<string>());
  const moved = reactive(new Set<string>());
  /** The album picture each album message last acted on. */
  const lastPicture = reactive(new Map<string, number>());
  const asked = new Set<string>();

  function sourcesOf(message: MessageLike): MessageMediaDownloadSource[] {
    return listMessageMediaDownloadSources(message, { currentUserId: options.currentUserId?.() });
  }
  /** The file an action on `message` is about: its one file, or the album picture named (else the last one acted on). */
  function sourceOf(message: MessageLike, pictureIndex?: number): MessageMediaDownloadSource | undefined {
    const sources = sourcesOf(message);
    if (!sources.some((source) => source.imageIndex !== undefined)) return sources.length === 1 ? sources[0] : undefined;
    const index = pictureIndex ?? lastPicture.get(resolveMessageId(message));
    return index === undefined ? undefined : sources.find((source) => source.imageIndex === index);
  }
  function stateOf(key: string): MessageMediaDownloadUiState | undefined {
    if (downloading.has(key)) return "downloading";
    if (failed.has(key)) return "failed";
    if (moved.has(key)) return "moved";
    return saved.has(key) ? "openFolder" : undefined;
  }

  const states = computed(() => {
    const out: Record<string, MessageMediaDownloadUiState> = {};
    for (const message of options.messages()) {
      const key = sourceOf(message)?.fileId;
      const state = key ? stateOf(key) : undefined;
      if (state) out[resolveMessageId(message)] = state;
    }
    return out;
  });

  // One question per key, one at a time: a long history must not fan out a lookup per row at once.
  let queue: Promise<void> = Promise.resolve();
  watch(
    () => options.messages().flatMap((message) => sourcesOf(message).map((source) => source.fileId)),
    (keys) => {
      for (const key of keys) {
        if (asked.has(key)) continue;
        asked.add(key);
        queue = queue.then(async () => {
          if (saved.has(key) || downloading.has(key)) return;
          if (await options.host.isSaved(key).catch(() => false)) saved.add(key);
        });
      }
    },
    { immediate: true },
  );

  async function download(message: MessageLike, source: MessageMediaDownloadSource): Promise<void> {
    const key = source.fileId;
    if (downloading.has(key)) return;
    downloading.add(key);
    failed.delete(key);
    try {
      if (await options.host.save(source, message) !== false) {
        saved.add(key);
        moved.delete(key);
      }
    } catch {
      // Said in place on the message; the key stays a download.
      failed.add(key);
    } finally {
      downloading.delete(key);
    }
  }

  async function onMediaAction(messageId: string, action: "download" | "openFolder", pictureIndex?: number): Promise<void> {
    const message = options.messages().find((m) => resolveMessageId(m) === messageId);
    const source = message ? sourceOf(message, pictureIndex) : undefined;
    if (!message || !source) return;
    if (source.imageIndex !== undefined) lastPicture.set(messageId, source.imageIndex);
    if (action === "download" || !saved.has(source.fileId)) {
      await download(message, source);
      return;
    }
    if (!(await options.host.reveal(source.fileId, source, message).catch(() => true))) {
      saved.delete(source.fileId);
      moved.add(source.fileId);
    }
  }

  const menuConfig: MessageMenuConfig = {
    resolveMediaAction: (ctx: MessageMenuResolveContext) => {
      const key = sourceOf(ctx.message, ctx.pictureIndex)?.fileId;
      return key && stateOf(key) === "openFolder" ? "locate" : "save";
    },
  };

  return { states, menuConfig, onMediaAction };
}
