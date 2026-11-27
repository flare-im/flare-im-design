import { computed, onBeforeUnmount, ref, watch, type Ref } from "vue";
import { FLARE_BREAKPOINT_TABLET_MIN } from "../../../shared/contracts/layout";
import { useOptionalViewport } from "../../../composables/useViewport";
import type { FlareComposerPanelFormFactor } from "../FlareComposerActionPanel.vue";

/**
 * How wide the composer itself is — not how wide the window is. A chat in a 380px pane of a wide
 * desktop is a phone-shaped composer, and `window.innerWidth` would dress it as a desktop one.
 *
 * Everything inside the composer asks the `flare-composer` container query (composer-studio.css
 * names the container); a container query cannot style its own container, so the bar's own padding,
 * gap and background read this instead. Defaults to the desktop shape, the same side a composer
 * with no layout yet used to land on, so first paint is not a phone bar that jumps.
 */
export function useComposerWidth(root: Ref<HTMLElement | null>, formFactor: () => FlareComposerPanelFormFactor | undefined) {
  const isWide = ref(true);
  const viewport = useOptionalViewport();
  const mobilePanels = computed(() => formFactor()
    ? formFactor() === "mobile"
    : (viewport?.isMobile.value ?? !isWide.value) ||
      (typeof window !== "undefined" && window.matchMedia("(hover: none) and (pointer: coarse)").matches));
  const phoneToolbar = computed(() => mobilePanels.value && !isWide.value);
  let widthObserver: ResizeObserver | undefined;
  watch(root, (element) => {
    widthObserver?.disconnect();
    widthObserver = undefined;
    if (!element) return;
    const measure = () => {
      const width = element.getBoundingClientRect().width;
      // A 0 means "not laid out yet" (hidden tab, pre-paint), not "very narrow".
      if (width === 0) return;
      // 量的是**自己这个容器**的宽度，所以门槛也要用容器级的那一档。
      // 原来比的是窗口级的 900：聊天栏永远比窗口窄（左侧栏 72 + 会话列表 320 + 内距
      // 约 400），于是 1280 的笔记本上这里只有 874 —— composer 永远进不了桌面形态，
      // 工具条一直是手机那条 7 等分的键盘栏，横向摊在近 900px 上。
      const wide = width >= FLARE_BREAKPOINT_TABLET_MIN;
      if (wide !== isWide.value) isWide.value = wide;
    };
    measure();
    if (typeof ResizeObserver !== "undefined") {
      widthObserver = new ResizeObserver(measure);
      widthObserver.observe(element);
    }
  }, { flush: "post", immediate: true });
  onBeforeUnmount(() => widthObserver?.disconnect());
  return { isWide, mobilePanels, phoneToolbar };
}
