import type { ObjectDirective } from "vue";

// Only indeterminate work needs an observer. CSS handles live reduced motion.
const releases = new WeakMap<HTMLElement, () => void>();
function release(el: HTMLElement) {
  releases.get(el)?.();
  releases.delete(el);
}
function observe(el: HTMLElement, active: boolean) {
  release(el);
  if (!active) return;
  let visible = typeof IntersectionObserver === "undefined";
  function sync() {
    el.style.setProperty("--flare-loop-state", visible && !document.hidden ? "running" : "paused");
  }
  const observer = visible ? undefined : new IntersectionObserver(entries => {
    visible = entries[entries.length - 1].isIntersecting;
    sync();
  });
  observer?.observe(el);
  document.addEventListener("visibilitychange", sync);
  sync();
  releases.set(el, () => {
    observer?.disconnect();
    document.removeEventListener("visibilitychange", sync);
    el.style.removeProperty("--flare-loop-state");
  });
}

export const vFlareLoop: ObjectDirective<HTMLElement, boolean> = {
  mounted(el, { value }) { observe(el, value); },
  updated(el, { value, oldValue }) { if (value !== oldValue) observe(el, value); },
  beforeUnmount: release,
};
