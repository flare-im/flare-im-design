import { onBeforeUnmount, onMounted, ref, type ComputedRef } from "vue";

export const voiceHintMs = 1800;

interface Contact {
  id: number;
  x: number;
  y: number;
  timer: ReturnType<typeof setTimeout>;
}

/** The toolbar retains focus and pointer capture for the entire gesture. */
export function useVoicePress(mobile: ComputedRef<boolean>, actions: {
  blocked: () => boolean;
  start: () => void;
  release: () => void;
  cancel: () => void;
  interrupt: () => void;
  tip: (phone: boolean) => string;
}) {
  const hint = ref("");
  const phone = ref(false);
  const holding = ref(false);
  const cancelling = ref(false);
  let contact: Contact | undefined;
  let expiry: ReturnType<typeof setTimeout> | undefined;

  function hideHint() {
    clearTimeout(expiry);
    hint.value = "";
  }
  function showHint(message = actions.tip(mobile.value)) {
    hideHint();
    hint.value = message;
    expiry = setTimeout(hideHint, voiceHintMs);
  }
  function reset() {
    clearTimeout(contact?.timer);
    contact = undefined;
    holding.value = cancelling.value = false;
    hideHint();
  }
  function down(event: PointerEvent) {
    if (contact || event.isPrimary === false || event.button !== 0 || actions.blocked()) return;
    event.preventDefault();
    const key = event.currentTarget as HTMLElement;
    phone.value = mobile.value || event.pointerType === "touch";
    key.setPointerCapture?.(event.pointerId);
    contact = {
      id: event.pointerId, x: event.clientX, y: event.clientY,
      timer: setTimeout(() => {
        if (!key.isConnected || actions.blocked()) return reset();
        holding.value = true;
        actions.start();
      }, 280),
    };
  }
  function move(event: PointerEvent) {
    if (!contact || event.pointerId !== contact.id) return;
    const dy = contact.y - event.clientY;
    if (holding.value) cancelling.value = dy > (phone.value ? 80 : 48);
    else if (Math.hypot(event.clientX - contact.x, dy) > 15) reset();
  }
  function up(event: PointerEvent) {
    move(event);
    if (!contact || event.pointerId !== contact.id) return;
    event.preventDefault();
    if (document.hidden) return actions.interrupt();
    if (holding.value) return actions.release();
    reset();
    showHint(actions.tip(phone.value));
  }
  function lost(event: PointerEvent) {
    if (contact && event.pointerId === contact.id) actions.interrupt();
  }
  function activate() {
    if (contact || actions.blocked()) return;
    hideHint();
    phone.value = mobile.value;
    actions.start();
  }
  function keydown(event: KeyboardEvent) {
    if (event.key !== "Enter" && event.key !== " ") return;
    event.preventDefault();
    if (!event.repeat && !event.isComposing) activate();
  }
  function escape(event: KeyboardEvent) {
    hideHint();
    if (event.key !== "Escape" || !contact || event.isComposing) return;
    event.preventDefault();
    event.stopPropagation();
    if (holding.value) actions.cancel();
    else reset();
  }
  const bindings = {
    onPointerdown: down, onPointermove: move, onPointerup: up,
    onPointercancel: lost, onLostpointercapture: lost,
    onContextmenu: (event: Event) => event.preventDefault(),
    onKeydown: keydown,
    onClick(event: MouseEvent & { pointerType?: string }) {
      // Native pointer clicks follow pointerup. Only assistive activation starts here.
      if (event.detail === 0 && !event.pointerType) activate();
    },
  };
  onMounted(() => {
    window.addEventListener("keydown", escape, true);
    document.addEventListener("pointerdown", hideHint, true);
    document.addEventListener("input", hideHint, true);
  });
  onBeforeUnmount(() => {
    reset();
    window.removeEventListener("keydown", escape, true);
    document.removeEventListener("pointerdown", hideHint, true);
    document.removeEventListener("input", hideHint, true);
  });
  return { hint, phone, holding, cancelling, bindings, reset, showHint };
}
