import { inject, onMounted, onScopeDispose, ref, watch, type Ref } from "vue";
import { animateFlare, playMotion, stopMotion } from "../../../composables/motion";
import { flareKeyboardInset } from "../../../shared/keyboard-inset";

/** Only the part of a docked tray not already occupied by the keyboard takes space. */
export function useComposerTray(
  mobile: Ref<boolean>, panel: () => string | null, focused: Ref<boolean>, conversation: () => string | undefined,
) {
  const tray = ref<HTMLElement | null>(null);
  const inset = inject(flareKeyboardInset, ref(0));
  let height = 0;
  let held = 0;
  let keyboardHeight = 0;
  let transfer = 0;
  let settle = 0;
  let observer: ResizeObserver | undefined;
  let surface: HTMLElement | null = null;
  const toolbar = () => tray.value?.parentElement?.querySelector<HTMLElement>(".composer-toolbar");

  function stop() {
    if (surface) stopMotion(surface);
    const bar = toolbar();
    if (bar) stopMotion(bar);
    if (settle) cancelAnimationFrame(settle);
    settle = 0;
  }
  onScopeDispose(() => { stop(); observer?.disconnect(); });

  function resize() {
    if (!tray.value) return;
    height = surface?.getBoundingClientRect().height ?? 0;
    const extra = transfer
      ? (held || height) * Math.max(0, 1 - inset.value / transfer)
      : Math.max(0, (held || height) - inset.value);
    tray.value.style.height = mobile.value && (held || inset.value) ? extra + "px" : "";
    tray.value.inert = mobile.value && Boolean(inset.value) && extra === 0;
  }
  function measureSurface() {
    observer?.disconnect();
    surface = tray.value?.querySelector<HTMLElement>(".composer-surface") ?? null;
    if (surface && mobile.value && typeof ResizeObserver !== "undefined") {
      observer = new ResizeObserver(resize);
      observer.observe(surface);
    }
  }
  onMounted(() => { measureSurface(); resize(); });
  function handBack() {
    // Wait for stable geometry, including a hardware keyboard that never changes the inset.
    settle = requestAnimationFrame(() => {
      settle = requestAnimationFrame(() => {
        held = settle = transfer = 0;
        resize();
      });
    });
  }
  watch([panel, mobile, inset, focused, conversation] as const,
    ([key, docked, keyboard, editing, chat], [old, wasDocked, prior, , oldChat]) => {
      const slot = tray.value;
      if (!slot) return;
      const previous = height;
      const changed = chat !== oldChat || docked !== wasDocked;
      stop();
      if (key !== old || changed) measureSurface();
      if (changed) keyboardHeight = transfer = 0;
      if (editing && keyboard) keyboardHeight = keyboard;
      if (key || !editing || changed) {
        held = 0;
        if (!keyboard || !key) transfer = 0;
        else if (!old) transfer = keyboard;
      } else if (old && docked) {
        held = previous;
        transfer = keyboardHeight;
      }
      resize();
      if (held) handBack();
      if (changed || key === old || keyboard || prior || held) return;
      if (!docked) {
        if (surface) animateFlare(surface, {
          scale: "var(--flare-size-component-tool-panel-scale)", translate: "0 var(--flare-size-component-tool-panel-offset)",
          opacity: "var(--flare-opacity-tool-panel)",
        }, "fast");
        return;
      }
      if (old && surface) return playMotion(surface, "peer");
      const cap = "var(--flare-size-component-tray-max-offset)";
      const delta = height - previous;
      if (surface && delta > 0) animateFlare(surface, {
        opacity: "var(--flare-opacity-tray)",
        translate: `0 clamp(var(--flare-size-component-tray-min-offset), ${delta}px, ${cap})`,
      }, "normal");
      const bar = toolbar();
      if (bar && delta) animateFlare(bar, {
        translate: `0 clamp(calc(-1 * ${cap}), ${delta}px, ${cap})`,
      }, delta > 0 ? "normal" : "fast");
    }, { flush: "post" });
  return tray;
}
