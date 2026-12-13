import { onBeforeUnmount } from "vue";

/**
 * Mirrors the visual viewport height into `--flare-image-preview-viewport-height` while the viewer is open,
 * so the stage fits above an on-screen keyboard or a collapsing browser bar.
 */
export function useImagePreviewViewportHeight() {
  function syncVisualViewport() {
    if (typeof document === 'undefined') return;
    const viewport = window.visualViewport;
    const height = viewport?.height ?? window.innerHeight;
    document.documentElement.style.setProperty('--flare-image-preview-viewport-height', `${Math.max(0, height)}px`);
  }

  function listenVisualViewport() {
    syncVisualViewport();
    window.visualViewport?.addEventListener('resize', syncVisualViewport);
    window.visualViewport?.addEventListener('scroll', syncVisualViewport);
    window.addEventListener('orientationchange', syncVisualViewport);
  }

  function unlistenVisualViewport() {
    window.visualViewport?.removeEventListener('resize', syncVisualViewport);
    window.visualViewport?.removeEventListener('scroll', syncVisualViewport);
    window.removeEventListener('orientationchange', syncVisualViewport);
  }

  onBeforeUnmount(() => {
    if (typeof document === 'undefined') return;
    unlistenVisualViewport();
    document.documentElement.style.removeProperty('--flare-image-preview-viewport-height');
  });

  return { listenVisualViewport, unlistenVisualViewport };
}
