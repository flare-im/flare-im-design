import { nextTick, onScopeDispose, watch } from "vue";
import { motionTiming, startFrame, useReducedMotion } from "../../composables/motion";

const speed = {
  sheet: "slow", modal: "normal", search: "fast", inspector: "normal", detail: "normal",
  push: "slow", menu: "fast", launcher: "launcher", fade: "fast", media: "normal",
} as const;
type Surface = keyof typeof speed;

function origin(panel: HTMLElement, kind: Surface): Keyframe {
  switch (kind) {
    case "media":
    case "fade": return { opacity: 0 };
    case "sheet": return { transform: "translateY(100%)" };
    case "modal": return { transform: "translateY(6px) scale(0.982)", opacity: 0.5 };
    case "launcher": return { transform: "scale(var(--flare-size-component-launcher-scale))", opacity: 0 };
    case "menu": return { transform: "scale(var(--flare-size-component-menu-scale))", opacity: "var(--flare-opacity-menu)" };
    case "search": return startFrame(panel, kind);
    case "detail": return startFrame(panel, "inspector");
    case "inspector":
    case "push": {
      const frame = startFrame(panel, kind);
      if (panel.dataset.flarePlacement === "start") frame.translate = `calc(-1 * ${frame.translate})`;
      return frame;
    }
  }
}

// The existing Vue Transition owns removal. Animation completion can only retire paint,
// never dismiss a route, submit an action, release a lock or choose the next focus.
export function useOverlayMotion(surface: () => Surface) {
  const reduced = useReducedMotion();
  let clocks: Animation[] = [];
  let remove: (() => void) | undefined;
  function stop() {
    const done = remove;
    remove = undefined;
    for (const clock of clocks) clock.cancel();
    clocks = [];
    done?.();
  }
  watch(reduced, value => { if (value) stop(); }, { flush: "sync" });
  onScopeDispose(stop);

  function play(root: Element, action: "enter" | "reset" | "leave", done?: () => void) {
    const kind = surface();
    const leave = action === "leave";
    const menu = kind === "launcher" || kind === "menu";
    const layered = !menu && kind !== "detail" && kind !== "fade" && kind !== "media";
    const panel = (layered ? root.firstElementChild : root) as HTMLElement;
    const timing = motionTiming(root, action === "enter" ? speed[kind] : "fast");
    if (!timing.duration || !panel?.animate) {
      stop();
      done?.();
      return;
    }
    const frame = origin(panel, kind);
    const current: Keyframe = {};
    let scrim: Keyframe = {};
    if (action !== "enter" && !menu) {
      const style = getComputedStyle(panel);
      for (const key of Object.keys(frame)) current[key] = style.getPropertyValue(key);
      scrim = { backgroundColor: getComputedStyle(root).backgroundColor };
      if (leave) timing.duration *= clocks[0]?.effect?.getComputedTiming?.().progress ?? 1;
    }
    stop();
    remove = done;
    if (leave && menu) {
      // Keep the background and icons solid until all lines have disappeared.
      for (const text of root.querySelectorAll(".flare-action-menu__text, .flare-action-menu__badge")) {
        clocks.push(text.animate([{ opacity: 0 }, {}], { ...timing, direction: "reverse" }));
      }
    } else {
      const direction = leave ? "reverse" : "normal";
      const frames = action === "reset" ? [current, {}] : [frame, current];
      clocks.push(panel.animate(frames, { ...timing, direction }));
      if (layered && kind !== "search") {
        const dim = motionTiming(root, "fast");
        const clear = { backgroundColor: "transparent" };
        clocks.push(root.animate(action === "reset" ? [scrim, {}] : [clear, scrim], {
          ...dim, duration: Math.min(dim.duration, timing.duration), direction,
        }));
      }
    }
    const active = clocks;
    const finish = () => { if (active === clocks) stop(); };
    void Promise.all(active.map(clock => clock.finished)).then(finish, finish);
  }

  function leave(root: Element, done: () => void) {
    const focused = root.ownerDocument.activeElement;
    if (focused instanceof HTMLElement && root.contains(focused)) focused.blur();
    root.setAttribute("inert", "");
    root.setAttribute("aria-hidden", "true");
    play(root, "leave", done);
  }
  return {
    enter: (root: Element) => play(root, "enter"),
    reset: (root: Element) => play(root, "reset"),
    leave,
    stop,
  };
}

/** Only an explicit dismissal may fade. Host revocation and source loss remove every pixel immediately. */
export function useDismissibleOverlayMotion(surface: "media" | "modal", close: () => void) {
  const motion = useOverlayMotion(() => surface);
  let dismissed = false;
  function requestClose() {
    if (dismissed && surface === "media") return;
    dismissed = true;
    close();
    void nextTick(() => { dismissed = false; });
  }
  function leave(el: Element, done: () => void) {
    if (dismissed) return motion.leave(el, done);
    motion.stop();
    done();
  }
  return { enter: motion.enter, leave, requestClose };
}
