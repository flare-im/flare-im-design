// A message bubble's media key: download, downloading or show in folder, on the bubble (pictures, videos, voice) or
// inline on a file card, as the menu policy and the host's download state allow.
import { computed, type Component, type ComputedRef } from "vue";
import type { MessageMediaDownloadUiState } from "../../shared/contracts/media";
import { DownloadOutline, FolderOpenOutline, RefreshOutline } from "../../shared/icon-glyphs";
import { useFlarePlatformSafe } from "../../shared/platform/useFlarePlatform";
import type { MessageLike } from "../../shared/contracts/messageRow";
import {
  isMessageMenuActionEnabled,
  mergeMessageMenuConfig,
  type MessageMenuConfig,
  type MessageMenuMediaAction,
} from "../../shared/config/messageMenu";
import { buildMessageMenuContext } from "../../utils/buildMessageMenuOptions";

export type MediaHoverActionModel = {
  id: MessageMenuMediaAction;
  action: "download" | "openFolder" | null;
  label: string;
  icon: Component;
  state: MessageMediaDownloadUiState;
};

export function useMessageBubbleMediaAction(
  props: {
    readonly message: MessageLike;
    readonly currentUserId: string;
    readonly menuConfig?: MessageMenuConfig;
    readonly mediaDownloadState?: MessageMediaDownloadUiState;
  },
  bubble: {
    contentType: ComputedRef<string>;
    showMenuChrome: ComputedRef<boolean>;
    t: (key: string) => string;
  },
) {
  const { contentType, showMenuChrome, t } = bubble;
  function translateOrFallback(key: string, fallback: string): string {
    const resolved = t(key);
    return resolved === key ? fallback : resolved;
  }

  function mediaActionModel(id: MessageMenuMediaAction): MediaHoverActionModel {
    if (id === "locate") {
      return {
        id,
        action: "openFolder",
        label: translateOrFallback("common.showInFolder", "Open containing folder"),
        icon: FolderOpenOutline,
        state: "openFolder",
      };
    }
    return {
      id,
      action: "download",
      label: contentType.value === "audio"
        ? t("media.downloadAudio")
        : translateOrFallback("messageMenu.downloadMedia", "Download"),
      icon: DownloadOutline,
      state: "idle",
    };
  }

  function mediaStateModel(state: MessageMediaDownloadUiState): MediaHoverActionModel | null {
    if (state === "downloading") {
      return {
        id: "save",
        action: null,
        label: t("messageMenu.downloadingMedia"),
        icon: RefreshOutline,
        state,
      };
    }
    // Saved: the key shows the file in its folder, never a spent "downloaded" tick.
    if (state === "downloaded" || state === "openFolder") {
      return mediaActionModel("locate");
    }
    return null;
  }

  function mediaActionIdFor(pictureIndex?: number): MessageMenuMediaAction | null {
    if (!showMenuChrome.value) return null;
    const merged = mergeMessageMenuConfig(props.menuConfig);
    const ctx = buildMessageMenuContext(props.message, props.currentUserId, pictureIndex);
    if (!ctx.hasDownloadableMedia) return null;
    const id = merged.resolveMediaAction?.(ctx);
    if (!id || !isMessageMenuActionEnabled(merged, id, ctx)) return null;
    return id;
  }
  const resolvedMediaActionId = computed(() => mediaActionIdFor());
  /**
   * P6-8: what the host's save offers for one album picture — its download, or its folder once saved — so the
   * album's preview saves and locates through the app as the menu does. Null when the host offers no save.
   */
  function pictureMediaAction(index: number): "download" | "openFolder" | null {
    const id = mediaActionIdFor(index);
    return id === "locate" ? "openFolder" : id === "save" ? "download" : null;
  }

  const messagePlatform = useFlarePlatformSafe();
  const mediaHoverAction = computed<MediaHoverActionModel | null>(() => {
    // On phones, voice saving remains in the long-press menu.
    if (contentType.value === "audio" && messagePlatform.capabilities.value.bottomSheet) return null;
    if (!["image", "video", "audio"].includes(contentType.value)) {
      return null;
    }
    const stateModel = mediaStateModel(props.mediaDownloadState ?? "idle");
    if (stateModel) return stateModel;
    return resolvedMediaActionId.value ? mediaActionModel(resolvedMediaActionId.value) : null;
  });
  const mediaActionClassNames = computed(() => {
    const action = mediaHoverAction.value;
    if (!action) return [];
    const surface = contentType.value === "audio" ? "message-voice-action" : "message-media-hover-action";
    return [surface, `${surface}--${action.state}`, { [`${surface}--folder`]: action.action === "openFolder" }];
  });

  // Files show the action inline; pictures and videos offer it inside their full-screen preview and player.
  const fileInlineMediaAction = computed<MediaHoverActionModel | null>(() => {
    if (!["file", "image", "video"].includes(contentType.value)) return null;
    const stateModel = mediaStateModel(props.mediaDownloadState ?? "idle");
    if (stateModel) return stateModel;
    return resolvedMediaActionId.value ? mediaActionModel(resolvedMediaActionId.value) : null;
  });
  // P6-8: a saved file that is no longer there, or a download that failed, is said on the message itself with the
  // way back (save again, retry); never as a toast. Both run the download again.
  const mediaIssue = computed(() => {
    const state = props.mediaDownloadState;
    if (state === "moved") return { state, label: t("common.fileMoved"), action: t("common.resave") };
    if (state === "failed") return { state, label: t("common.downloadFailed"), action: t("common.retry") };
    return null;
  });
  return { mediaHoverAction, mediaActionClassNames, fileInlineMediaAction, mediaIssue, pictureMediaAction };
}
