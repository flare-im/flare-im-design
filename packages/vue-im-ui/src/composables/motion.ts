import { onScopeDispose, readonly, ref, type ObjectDirective } from "vue";

const query = "(prefers-reduced-motion: reduce)";
const reduced = ref(false);
let preference: MediaQueryList | undefined;
let subscribers = 0;
function syncPreference() {
  reduced.value = preference?.matches ?? false;
}

/** One listener for the open and closed surfaces in the same Vue app. */
export function useReducedMotion() {
  if (typeof window === "undefined" || !window.matchMedia) return readonly(ref(false));
  if (!subscribers++) {
    preference = window.matchMedia(query);
    syncPreference();
    preference.addEventListener?.("change", syncPreference);
  }
  onScopeDispose(() => {
    if (--subscribers) return;
    preference?.removeEventListener?.("change", syncPreference);
    preference = undefined;
  });
  return readonly(reduced);
}

export function usePageVisible() {
  const visible = ref(true);
  if (typeof document !== "undefined") {
    const update = () => { visible.value = !document.hidden; };
    update();
    document.addEventListener("visibilitychange", update);
    onScopeDispose(() => document.removeEventListener("visibilitychange", update));
  }
  return readonly(visible);
}

type Speed = "fast" | "normal" | "slow" | "launcher";

/** Generated transitions are one CSS shorthand, including the easing function. */
export function motionTiming(el: Element, speed: Speed) {
  const view = el.ownerDocument.defaultView;
  const still = { duration: 0, easing: "linear" };
  if (!view || view.matchMedia?.(query).matches) return still;
  const token = view.getComputedStyle(el).getPropertyValue(`--flare-transition-${speed}`).trim();
  const pair = /^(\d+)ms\s+(.+)$/.exec(token);
  return pair ? { duration: Number(pair[1]), easing: pair[2] } : still;
}

const speeds = {
  sent: "fast", peer: "fast", thread: "fast", search: "fast", push: "slow",
  back: "normal", inspector: "normal", login: "normal", register: "normal",
} as const;
type Kind = keyof typeof speeds;
type Motion = { key: string | number | boolean; kind: Kind; appear?: boolean };

export function startFrame(el: HTMLElement, kind: Kind): Keyframe {
  const alpha = kind === "login" || kind === "register" ? "form" : kind;
  const opacity = `var(--flare-opacity-${alpha})`;
  if (kind === "peer") return { opacity };
  const horizontal = kind === "push" || kind === "back" || kind === "inspector";
  const rtl = horizontal && getComputedStyle(el).direction === "rtl";
  const negative = (kind === "back" || kind === "login") !== rtl;
  const offset = `var(--flare-size-component-${kind}-offset)`;
  // A final inline paragraph must still share its last line with the receipt. Inline boxes ignore translate.
  if (kind === "sent" && getComputedStyle(el).display === "inline") return { opacity, position: "relative", top: offset };
  const distance = negative ? `calc(-1 * ${offset})` : offset;
  return { opacity, translate: horizontal ? distance : `0 ${distance}` };
}

const running = new WeakMap<HTMLElement, () => void>();
export function stopMotion(el: HTMLElement) {
  running.get(el)?.();
}

/** Paint the newly committed content only. No leaving copy, replacement key or delayed action. */
export function playMotion(el: HTMLElement, kind: Kind) {
  animateFlare(el, startFrame(el, kind), speeds[kind]);
}

export function animateFlare(el: HTMLElement, from: Keyframe, speed: Speed, to: Keyframe = {}) {
  animateFlareFrames(el, [from, to], motionTiming(el, speed));
}

export function animateFlareFrames(el: HTMLElement, frames: Keyframe[], timing: KeyframeAnimationOptions) {
  stopMotion(el);
  if (!timing.duration || !el.animate || document.hidden || el.closest("[inert]")) return;
  const media = window.matchMedia?.(query);
  const animation = el.animate(frames, timing);
  function clear() {
    media?.removeEventListener?.("change", cancel);
    document.removeEventListener("visibilitychange", cancel);
    if (running.get(el) === cancel) running.delete(el);
  }
  function cancel() {
    clear();
    animation.cancel();
  }
  running.set(el, cancel);
  media?.addEventListener?.("change", cancel);
  document.addEventListener("visibilitychange", cancel);
  animation.addEventListener("finish", clear, { once: true });
  animation.addEventListener("cancel", clear, { once: true });
}

export const vFlareMotion: ObjectDirective<HTMLElement, Motion | undefined> = {
  mounted(el, { value }) {
    if (value?.appear) playMotion(el, value.kind);
  },
  updated(el, { value, oldValue }) {
    if (!value) stopMotion(el);
    else if (value.key !== oldValue?.key) playMotion(el, value.kind);
  },
  beforeUnmount: stopMotion,
};
