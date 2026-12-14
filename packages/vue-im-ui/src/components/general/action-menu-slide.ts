import { nextTick, onScopeDispose, ref, watch, type ComputedRef } from "vue";

interface SlideMenu {
  id: string;
  open: ComputedRef<boolean>;
  available: () => boolean;
  show: () => void;
  dismiss: () => void;
  select: (id: string) => void;
}

/** The trigger keeps pointer capture, so only hit-test the menu at the live screen coordinates. */
export function useActionMenuSlide(menu: SlideMenu) {
  const sliding = ref(false);
  const highlighted = ref<string>();
  let pointer: PointerEvent | undefined;
  let suppressClick = false;

  function itemAt(event: PointerEvent) {
    const element = document.elementFromPoint(event.clientX, event.clientY);
    const row = element?.closest<HTMLElement>("[data-action-menu-item]");
    if (!row || row.closest('[role="menu"]')?.id !== menu.id || row.getAttribute("aria-disabled") === "true") return;
    return row.dataset.actionId;
  }

  function reset() {
    if (!pointer) return;
    pointer = undefined;
    sliding.value = false;
    highlighted.value = undefined;
    window.removeEventListener("pointermove", move, true);
    window.removeEventListener("pointerup", release, true);
    window.removeEventListener("pointercancel", cancel, true);
    window.removeEventListener("lostpointercapture", cancel, true);
    window.removeEventListener("blur", cancel);
  }

  function cancel(event: Event) {
    if ("pointerId" in event && event.pointerId !== pointer?.pointerId) return;
    if (sliding.value) menu.dismiss();
    reset();
  }

  function move(event: PointerEvent) {
    if (!pointer || event.pointerId !== pointer.pointerId) return;
    if (sliding.value) {
      highlighted.value = itemAt(event);
      return;
    }
    const dx = event.clientX - pointer.clientX;
    const dy = event.clientY - pointer.clientY;
    if (Math.abs(dx) > 12 || dy < -10) suppressClick = true;
    // On a rail the first row can be level with the pointer. Also allow sliding directly towards it.
    const towardsRailMenu = menuOnSide && (rtl ? -dx : dx) >= 10;
    if (dy < 10 && !towardsRailMenu) return;
    suppressClick = true;
    sliding.value = true;
    menu.show();
    void nextTick(() => {
      if (sliding.value) highlighted.value = itemAt(event);
    });
  }

  function release(event: PointerEvent) {
    if (event.pointerId !== pointer?.pointerId) return;
    if (sliding.value) {
      const id = itemAt(event);
      if (id !== undefined) menu.select(id);
      else menu.dismiss();
    }
    reset();
  }

  let menuOnSide = false;
  let rtl = false;
  function press(event: PointerEvent, side: boolean) {
    if (pointer || event.button !== 0 || !event.isPrimary) return;
    suppressClick = false;
    if (menu.open.value || !menu.available()) return;
    const trigger = event.currentTarget as HTMLElement;
    if (trigger.matches(":disabled")) return;
    menuOnSide = side;
    rtl = getComputedStyle(trigger).direction === "rtl";
    pointer = event;
    trigger.setPointerCapture?.(event.pointerId);
    window.addEventListener("pointermove", move, true);
    window.addEventListener("pointerup", release, true);
    window.addEventListener("pointercancel", cancel, true);
    window.addEventListener("lostpointercapture", cancel, true);
    window.addEventListener("blur", cancel);
  }

  // Captured drags can synthesize a click on the trigger after the action has closed the menu.
  function onClickCapture(event: MouseEvent) {
    if (suppressClick && event.detail) {
      event.preventDefault();
      event.stopImmediatePropagation();
    }
    suppressClick = false;
  }

  watch(menu.open, (open) => { if (!open) reset(); });
  onScopeDispose(reset);
  return { press, onClickCapture, sliding, highlighted };
}
