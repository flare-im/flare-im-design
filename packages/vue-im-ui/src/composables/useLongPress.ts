import { onBeforeUnmount, toValue, watch, type MaybeRefOrGetter, type Ref } from "vue";

export function useLongPress(
  target: Ref<HTMLElement | null | undefined>,
  options: {
    enabled: MaybeRefOrGetter<boolean>;
    delayMs?: MaybeRefOrGetter<number>;
    onLongPress: (event: TouchEvent) => void;
  },
): void {
  const delayMs = () => toValue(options.delayMs) ?? 500;
  let timer: number | undefined;
  let activeTouchId: number | undefined;

  function resetPress(): void {
    activeTouchId = undefined;
    if (timer !== undefined) {
      window.clearTimeout(timer);
      timer = undefined;
    }
  }

  function onTouchStart(event: TouchEvent): void {
    if (!toValue(options.enabled)) return;
    if (event.touches.length !== 1) return;
    resetPress();
    const touch = event.touches[0];
    if (!touch) return;
    activeTouchId = touch.identifier;
    timer = window.setTimeout(() => {
      timer = undefined;
      options.onLongPress(event);
    }, delayMs());
  }

  function onTouchEnd(event: TouchEvent): void {
    if (activeTouchId === undefined) return;
    if (!Array.from(event.changedTouches).some((t) => t.identifier === activeTouchId)) return;
    // Once the hold fires, the browser would hit-test its click against the newly opened menu.
    if (timer === undefined && event.type === "touchend" && event.cancelable) {
      event.preventDefault();
    }
    resetPress();
  }

  function onTouchMove(): void {
    if (timer !== undefined) resetPress();
  }

  function bind(el: HTMLElement): void {
    el.addEventListener("touchstart", onTouchStart, { passive: true });
    el.addEventListener("touchend", onTouchEnd, { passive: false });
    el.addEventListener("touchcancel", onTouchEnd, { passive: true });
    el.addEventListener("touchmove", onTouchMove, { passive: true });
  }

  function unbind(el: HTMLElement): void {
    el.removeEventListener("touchstart", onTouchStart);
    el.removeEventListener("touchend", onTouchEnd);
    el.removeEventListener("touchcancel", onTouchEnd);
    el.removeEventListener("touchmove", onTouchMove);
  }

  let boundEl: HTMLElement | null = null;

  watch(
    () => target.value,
    (el) => {
      if (boundEl) {
        unbind(boundEl);
        boundEl = null;
      }
      resetPress();
      if (!el) return;
      boundEl = el;
      bind(el);
    },
    { immediate: true },
  );

  onBeforeUnmount(() => {
    resetPress();
    if (boundEl) unbind(boundEl);
  });
}
