import { computed, ref, watch, type Ref } from "vue";
import { flareIsTauriAssetAddress } from "../shared/contracts/plugin-ui";
import { useFlareMediaResolver, useResolvedMediaUrl } from "./useMediaResolver";

const looksLikeUrl = (u: string) => /^[a-z][a-z0-9+.-]*:/i.test(u) || u.includes("/");

/**
 * Browser-safe local avatar sources that can be placed directly on `<img src>`.
 * Bare OS filesystem paths (`/cache/a.png`, `C:\...`) are never put on `<img src>` directly:
 * they must be translated by a host media provider (for example Tauri `convertFileSrc`).
 */
export function isRenderableLocalAvatarSrc(value: string): boolean {
  return flareIsTauriAssetAddress(value) || /^(tauri|blob|data):/i.test(value);
}

/**
 * Shared avatar image resolution across `FlareAvatar` and `MessageBubble`:
 * prefers `localPath` (direct browser-safe local URL or translated through the host media provider),
 * falls back seamlessly to `avatarUrl` on error without flashing initials, and resets cleanly when
 * `localPath`, `avatarUrl`, or `retryGeneration` updates.
 */
export function useAvatarSource(
  avatarUrl: Ref<string>,
  localPath: Ref<string>,
  retryGeneration?: Ref<number>,
) {
  const mediaContext = useFlareMediaResolver();
  const hasCustomResolver = !mediaContext.isDefault;

  const rawLocal = computed(() => localPath.value.trim());
  const directLocal = computed(() => (isRenderableLocalAvatarSrc(rawLocal.value) ? rawLocal.value : ""));
  const localMediaRequest = computed(() =>
    rawLocal.value && !directLocal.value && hasCustomResolver
      ? { kind: "image" as const, localPath: rawLocal.value }
      : null,
  );
  const { url: resolvedLocal, loading: localLoading, retry: retryLocalMedia } = useResolvedMediaUrl(localMediaRequest);
  const localSrc = computed(() => {
    if (directLocal.value) return directLocal.value;
    const resolved = resolvedLocal.value.trim();
    if (!resolved || resolved === rawLocal.value) return "";
    return isRenderableLocalAvatarSrc(resolved) || /^https?:\/\//i.test(resolved) ? resolved : "";
  });

  const rawAvatar = computed(() => avatarUrl.value.trim());
  const remoteMediaRequest = computed(() =>
    rawAvatar.value && !looksLikeUrl(rawAvatar.value)
      ? { kind: "image" as const, fileId: rawAvatar.value }
      : null,
  );
  const { url: resolvedRemote, loading: remoteLoading, retry: retryRemoteMedia } = useResolvedMediaUrl(remoteMediaRequest);
  const remoteSrc = computed(() =>
    !rawAvatar.value ? "" : looksLikeUrl(rawAvatar.value) ? rawAvatar.value : resolvedRemote.value,
  );

  const localFailed = ref(false);
  const remoteFailed = ref(false);
  const reloadKey = ref(0);

  const usingLocal = computed(() => Boolean(localSrc.value) && !localFailed.value);
  const displaySrc = computed(() => {
    if (usingLocal.value) return localSrc.value;
    if (remoteSrc.value && !remoteFailed.value) return remoteSrc.value;
    return "";
  });
  const loading = computed(() =>
    (!displaySrc.value) && ((Boolean(localMediaRequest.value) && localLoading.value && !localFailed.value) || (Boolean(remoteMediaRequest.value) && remoteLoading.value && !remoteFailed.value)),
  );

  function onImageError(): void {
    if (usingLocal.value) {
      localFailed.value = true;
    } else {
      remoteFailed.value = true;
    }
  }

  watch([rawLocal, localSrc], () => {
    localFailed.value = false;
  });

  watch(remoteSrc, () => {
    remoteFailed.value = false;
  });

  if (retryGeneration) {
    watch(retryGeneration, () => {
      if (!displaySrc.value && (localFailed.value || remoteFailed.value)) {
        localFailed.value = false;
        remoteFailed.value = false;
        reloadKey.value += 1;
        if (localMediaRequest.value) retryLocalMedia();
        if (remoteMediaRequest.value) retryRemoteMedia();
      } else if (!displaySrc.value && !loading.value) {
        if (localMediaRequest.value) retryLocalMedia();
        if (remoteMediaRequest.value) retryRemoteMedia();
      }
    });
  }

  return { displaySrc, loading, reloadKey, onImageError };
}
