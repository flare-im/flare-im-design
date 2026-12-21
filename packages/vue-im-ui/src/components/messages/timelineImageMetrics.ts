import { inject, provide, readonly, ref, type InjectionKey, type Ref } from "vue";
import {
  IMAGE_FRAME_MAX_WIDTH,
  resolveTimelineImageMaxHeight,
  resolveTimelineImageMaxWidth,
} from "../../utils/imageFrame";

export interface TimelineImageMetrics {
  timelineWidth: number;
  viewportHeight: number;
  maxWidth: number;
  maxHeight: number;
}

export interface TimelineViewportSample {
  width: number;
  height: number;
  windowWidth: number;
  windowHeight: number;
  visualViewportHeight?: number | null;
  desktop: boolean;
  editableFocused: boolean;
  /**
   * True only when the host's DOM layout container actually shrunk into the visual viewport above the soft
   * keyboard (e.g. a `100dvh` or JS-resized container). Defaults to false for iOS Safari / standard browsers
   * where `visualViewport` shrinks independently of the layout viewport, preventing double-counting the inset.
   */
  layoutResizesWithVisualViewport?: boolean;
}

const KEYBOARD_VIEWPORT_DELTA_PX = 100;

/**
 * Distinguishes transient soft-keyboard / multiline-composer height compression from genuine window
 * resize or orientation change so timeline pictures never jump while the reader is typing.
 */
export class TimelineViewportStabilityTracker {
  private stableViewportHeight = 0;
  private lastWidth = 0;
  private lastWindowWidth = 0;
  private lastWindowHeight = 0;
  private lastObservedChrome: number | null = null;

  private didLayoutShrinkForVisualKeyboard(
    height: number,
    keyboardInset: number,
    windowHeight: number,
    vvHeight: number | null,
    layoutResizesWithVisualViewport: boolean,
  ): boolean {
    if (keyboardInset <= KEYBOARD_VIEWPORT_DELTA_PX || !layoutResizesWithVisualViewport) return false;
    if (vvHeight != null && height > vvHeight) return false;
    if (windowHeight > 0 && height + keyboardInset > windowHeight) return false;
    if (this.lastObservedChrome != null && windowHeight > 0) {
      const minChrome = Math.min(this.lastObservedChrome * 0.5, 80);
      if (windowHeight - (height + keyboardInset) < minChrome) return false;
    }
    return true;
  }

  update(sample: TimelineViewportSample): TimelineImageMetrics {
    const width = Number.isFinite(sample.width) && sample.width > 0 ? sample.width : 0;
    const height = Number.isFinite(sample.height) && sample.height > 0 ? sample.height : 0;
    const windowWidth = Number.isFinite(sample.windowWidth) && sample.windowWidth > 0 ? sample.windowWidth : 0;
    const windowHeight = Number.isFinite(sample.windowHeight) && sample.windowHeight > 0 ? sample.windowHeight : 0;
    const vvHeight =
      sample.visualViewportHeight != null && Number.isFinite(sample.visualViewportHeight) && sample.visualViewportHeight > 0
        ? sample.visualViewportHeight
        : null;

    const widthUnchanged = this.lastWidth > 0 && Math.abs(width - this.lastWidth) <= 1;
    const windowUnchanged =
      this.lastWindowWidth > 0 &&
      this.lastWindowHeight > 0 &&
      Math.abs(windowWidth - this.lastWindowWidth) <= 1 &&
      Math.abs(windowHeight - this.lastWindowHeight) <= 1;

    const keyboardInset = vvHeight != null && windowHeight > 0 ? Math.max(0, windowHeight - vvHeight) : 0;
    const visualKeyboardOpen = keyboardInset > KEYBOARD_VIEWPORT_DELTA_PX;
    const mobileInputShrink =
      !sample.desktop &&
      sample.editableFocused &&
      widthUnchanged &&
      this.stableViewportHeight > 0 &&
      height > 0 &&
      height < this.stableViewportHeight;
    const composerExpandShrink =
      windowUnchanged &&
      widthUnchanged &&
      sample.editableFocused &&
      this.stableViewportHeight > 0 &&
      height > 0 &&
      height < this.stableViewportHeight;

    if (height > 0) {
      if (!visualKeyboardOpen && windowHeight > height) {
        this.lastObservedChrome = windowHeight - height;
      }
      if ((visualKeyboardOpen || mobileInputShrink || composerExpandShrink) && this.stableViewportHeight > 0 && widthUnchanged) {
        // Keep the baseline viewport height locked across transient keyboard / composer compression.
      } else {
        const layoutShrank = this.didLayoutShrinkForVisualKeyboard(
          height,
          keyboardInset,
          windowHeight,
          vvHeight,
          Boolean(sample.layoutResizesWithVisualViewport),
        );
        this.stableViewportHeight = layoutShrank ? height + keyboardInset : height;
        this.lastWidth = width;
        if (windowWidth > 0) this.lastWindowWidth = windowWidth;
        if (windowHeight > 0) this.lastWindowHeight = windowHeight;
      }
    }

    const viewportHeight = this.stableViewportHeight;
    return {
      timelineWidth: width,
      viewportHeight,
      maxWidth: resolveTimelineImageMaxWidth(width || null),
      maxHeight: resolveTimelineImageMaxHeight(viewportHeight || null, width || null, { desktop: sample.desktop }),
    };
  }
}

export function isEditableElementFocused(): boolean {
  if (typeof document === "undefined") return false;
  const active = document.activeElement;
  if (!active || !(active instanceof Element)) return false;
  const tag = active.tagName.toLowerCase();
  return tag === "textarea" || tag === "input" || active.getAttribute("contenteditable") === "true";
}

const timelineImageMetricsKey: InjectionKey<Readonly<Ref<TimelineImageMetrics>>> = Symbol("flare-timeline-image-metrics");

export interface ProvidedTimelineImageMetrics {
  readonly metrics: Readonly<Ref<TimelineImageMetrics>>;
  measure(element: HTMLElement | null, desktop: boolean, rect?: { width: number; height: number }): void;
}

export function provideTimelineImageMetrics(initialDesktop = true): ProvidedTimelineImageMetrics {
  const tracker = new TimelineViewportStabilityTracker();
  const metrics = ref<TimelineImageMetrics>({
    timelineWidth: 0,
    viewportHeight: 0,
    maxWidth: IMAGE_FRAME_MAX_WIDTH,
    maxHeight: resolveTimelineImageMaxHeight(null, null, { desktop: initialDesktop }),
  });

  function measure(element: HTMLElement | null, desktop: boolean, rect?: { width: number; height: number }): void {
    if (!element) return;
    const width = rect?.width || element.clientWidth;
    const height = rect?.height || element.clientHeight;
    if (width <= 0 && height <= 0) return;
    const windowWidth = typeof window === "undefined" ? 0 : window.innerWidth;
    const windowHeight = typeof window === "undefined" ? 0 : window.innerHeight;
    const vvHeight = typeof window === "undefined" ? null : window.visualViewport?.height ?? null;
    const rectBottom = typeof element.getBoundingClientRect === "function" ? element.getBoundingClientRect().bottom : 0;
    const layoutResizesWithVisualViewport =
      vvHeight != null &&
      windowHeight - vvHeight > KEYBOARD_VIEWPORT_DELTA_PX &&
      rectBottom > 0 &&
      rectBottom <= vvHeight + 2;
    const next = tracker.update({
      width,
      height,
      windowWidth,
      windowHeight,
      visualViewportHeight: vvHeight,
      desktop,
      editableFocused: isEditableElementFocused(),
      layoutResizesWithVisualViewport,
    });
    const current = metrics.value;
    if (
      current.timelineWidth !== next.timelineWidth ||
      current.viewportHeight !== next.viewportHeight ||
      current.maxWidth !== next.maxWidth ||
      current.maxHeight !== next.maxHeight
    ) {
      metrics.value = next;
    }
  }

  const exposed = readonly(metrics);
  provide(timelineImageMetricsKey, exposed);
  return { metrics: exposed, measure };
}

export function injectTimelineImageMetrics(): Readonly<Ref<TimelineImageMetrics>> | null {
  return inject(timelineImageMetricsKey, null);
}
