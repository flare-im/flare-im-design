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
  save(source: MessageMediaDownloadSource, message: MessageLike): Promise<void | false | { fileName: string }>;
  cancel?(source: MessageMediaDownloadSource, message: MessageLike, current: () => boolean): Promise<boolean>;
  /** Whether `key` is saved on this device and still there. Asked once per key when its message shows up. */
  isSaved(key: string, source: MessageMediaDownloadSource, message: MessageLike): Promise<boolean | { fileName: string }>;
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
  conversationId?: () => string;
}): MessageMediaSaves {
  const saved = reactive(new Set<string>());
  const downloading = reactive(new Set<string>());
  const failed = reactive(new Set<string>());
  const moved = reactive(new Set<string>());
  /** The album picture each album message last acted on. */
  const lastPicture = reactive(new Map<string, number>());
  const asked = new Set<string>();
  const names = reactive(new Map<string, string>());
  const cancellations = reactive(new Map<string, Promise<boolean>>());
  let epoch = 0;

  // Voice clips and album cells need their own message authorization even with a reused file id.
  function keyOf(source: MessageMediaDownloadSource) {
    return source.kind === "audio" || source.imageIndex !== undefined ? source.downloadKey : source.fileId;
  }
  function remember(key: string, receipt: boolean | void | { fileName: string }) {
    if (receipt === false) return;
    saved.add(key);
    if (typeof receipt === "object" && receipt.fileName) names.set(key, receipt.fileName);
    moved.delete(key);
  }
  function cancel(key: string, source: MessageMediaDownloadSource, message: MessageLike) {
    if (!options.host.cancel || !downloading.has(key) || cancellations.has(key)) return;
    const current = (): boolean => cancellations.get(key) === pending && downloading.has(key);
    const pending: Promise<boolean> = options.host.cancel(source, message, current).catch(() => false);
    cancellations.set(key, pending);
    void pending.then(accepted => {
      if (!accepted && cancellations.get(key) === pending) cancellations.delete(key);
    });
  }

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
      const source = sourceOf(message);
      const state = source ? stateOf(keyOf(source)) : undefined;
      if (state) out[resolveMessageId(message)] = state;
    }
    return out;
  });

  // One question per key, one at a time: a long history must not fan out a lookup per row at once.
  let queue: Promise<void> = Promise.resolve();
  watch([() => options.currentUserId?.(), () => options.conversationId?.()], () => {
    epoch++;
    for (const index of [asked, names, saved, downloading, cancellations, moved, failed, lastPicture]) index.clear();
    queue = Promise.resolve();
  }, { flush: "sync" });
  watch(
    () => {
      options.conversationId?.();
      options.currentUserId?.();
      return options.messages().flatMap(message => sourcesOf(message).map(source => ({ source, message })));
    },
    (entries) => {
      const started = epoch;
      for (const { message, source } of entries) {
        const key = keyOf(source);
        if (asked.has(key)) continue;
        asked.add(key);
        queue = queue.then(async () => {
          if (started !== epoch || saved.has(key) || downloading.has(key)) return;
          const found = await options.host.isSaved(source.fileId, source, message).catch(() => false);
          if (started === epoch && !downloading.has(key) && !failed.has(key) && !moved.has(key)) remember(key, found);
        });
      }
    },
    { immediate: true },
  );

  async function download(message: MessageLike, source: MessageMediaDownloadSource): Promise<void> {
    const key = keyOf(source);
    const started = epoch;
    if (downloading.has(key)) return;
    downloading.add(key);
    failed.delete(key);
    try {
      const receipt = await options.host.save(source, message);
      if (started === epoch) remember(key, receipt);
    } catch {
      const cancelled = started === epoch && await cancellations.get(key);
      if (started === epoch && !cancelled) failed.add(key);
    } finally {
      if (started === epoch) {
        downloading.delete(key);
        cancellations.delete(key);
      }
    }
  }

  async function onMediaAction(messageId: string, action: "download" | "openFolder", pictureIndex?: number): Promise<void> {
    const message = options.messages().find((m) => resolveMessageId(m) === messageId);
    const source = message ? sourceOf(message, pictureIndex) : undefined;
    if (!message || !source || message.isRecalled) return;
    if (source.imageIndex !== undefined) lastPicture.set(messageId, source.imageIndex);
    const started = epoch;
    const key = keyOf(source);
    if (action === "download" || !saved.has(key)) {
      await download(message, source);
      return;
    }
    if (!(await options.host.reveal(source.fileId, source, message).catch(() => true)) && started === epoch) {
      names.delete(key);
      saved.delete(key);
      moved.add(key);
    }
  }

  const menuConfig: MessageMenuConfig = {
    mediaSave(message, index) {
      const source = sourceOf(message, index);
      if (!source) return undefined;
      const key = keyOf(source);
      const busy = downloading.has(key);
      return {
        fileName: names.get(key) || source.sourcePath?.split(/[\\/]/).pop(),
        downloading: busy,
        cancel: busy && options.host.cancel && !cancellations.has(key) ? () => cancel(key, source, message) : undefined,
        saved: stateOf(key) === "openFolder",
        run: () => void onMediaAction(resolveMessageId(message), saved.has(key) ? "openFolder" : "download", index),
      };
    },
    resolveMediaAction: (ctx: MessageMenuResolveContext) => {
      const source = sourceOf(ctx.message, ctx.pictureIndex);
      return source && stateOf(keyOf(source)) === "openFolder" ? "locate" : "save";
    },
  };

  return { states, menuConfig, onMediaAction };
}
