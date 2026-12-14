<script setup lang="ts">
/** Positions the quick menu and blocks taps on the list behind it. The trigger stays tappable. */
import { onBeforeUnmount, onMounted, onUpdated, ref } from "vue";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareNativeBack } from "../../shared/platform/useFlareNativeBack";
import { useFlareOverlayContainer } from "../../shared/useOverlayContainer";
import { useFlareVisibleViewport } from "../../shared/useVisibleViewport";

const props = defineProps<{
  anchor: () => HTMLElement | null;
  label: string;
  side: boolean;
  sliding: boolean;
}>();
const emit = defineEmits<{ (event: "dismiss" | "detach"): void }>();
const { t } = useFlareI18nOptional();
const overlay = useFlareOverlayContainer();
const { style } = useFlareVisibleViewport(() => overlay.value === "body" ||
  (typeof document !== "undefined" && overlay.value === document.body));
const dismiss = () => emit("dismiss");
useFlareNativeBack(true, dismiss);

const shield = ref<HTMLButtonElement | null>(null);
const bounds = ref<HTMLElement | null>(null);
const panel = ref<HTMLElement | null>(null);
let observer: ResizeObserver | undefined;

function place() {
  const button = props.anchor();
  const area = bounds.value?.getBoundingClientRect();
  const box = panel.value;
  const cover = shield.value;
  if (!box || !area || !cover) return;
  if (!button?.isConnected || button.matches(":disabled") || button.closest("[hidden], [inert], [aria-hidden=true]")) {
    emit("detach");
    return;
  }
  const style = getComputedStyle(button);
  const rect = button.getBoundingClientRect();
  if (style.visibility === "hidden" || style.display === "none" || (area.width > 0 && !rect.width && !rect.height)) {
    emit("detach");
    return;
  }
  const rtl = style.direction === "rtl";
  box.dir = rtl ? "rtl" : "ltr";
  const origin = cover.getBoundingClientRect();
  const left = rect.left - origin.left;
  const right = rect.right - origin.left;
  const top = rect.top - origin.top;
  const bottom = rect.bottom - origin.top;
  // Cut the trigger out of the dismiss target. A second tap reaches the same button.
  cover.style.clipPath = `polygon(evenodd, 0 0, 100% 0, 100% 100%, 0 100%, 0 0,
    ${left}px ${top}px, ${right}px ${top}px, ${right}px ${bottom}px, ${left}px ${bottom}px, ${left}px ${top}px)`;

  // The rail menu clears the rail edge by 8px. Phone aligns its inline end with the button.
  const rail = button.closest(".flare-adaptive-navigation")?.getBoundingClientRect() ?? rect;
  const x = props.side ? (rtl ? rail.left - 8 - box.offsetWidth : rail.right + 8)
    : (rtl ? rect.left : rect.right - box.offsetWidth);
  const y = props.side ? rect.top + 4 : rect.bottom + 4;
  box.style.maxHeight = `${Math.max(0, props.side ? area.height : area.bottom - y)}px`;
  box.style.left = `${Math.max(0, Math.min(x - area.left, area.width - box.offsetWidth))}px`;
  box.style.top = `${Math.max(0, Math.min(y - area.top, area.height - box.offsetHeight))}px`;
}

onUpdated(place);
onMounted(() => {
  place();
  if (typeof ResizeObserver !== "undefined") {
    observer = new ResizeObserver(place);
    for (const node of [bounds.value, panel.value, props.anchor()]) {
      if (node) observer.observe(node);
    }
  }
  window.addEventListener("resize", place);
  document.addEventListener("scroll", place, true);
});
onBeforeUnmount(() => {
  observer?.disconnect();
  window.removeEventListener("resize", place);
  document.removeEventListener("scroll", place, true);
});
</script>

<template>
  <Teleport :to="overlay">
    <div class="flare-action-anchor" :style="style" @keydown.esc.prevent.stop="dismiss">
      <button ref="shield" type="button" tabindex="-1" class="flare-action-anchor__dismiss"
        :aria-label="t('common.close') + ' ' + label" @click="dismiss" @contextmenu.prevent />
      <div ref="bounds" class="flare-action-anchor__bounds">
        <div ref="panel" class="flare-action-anchor__panel" :class="{ 'is-side': side, 'is-sliding': sliding }">
          <slot />
        </div>
      </div>
    </div>
  </Teleport>
</template>

<style scoped>
.flare-action-anchor {
  position: fixed;
  inset: 0;
  z-index: var(--flare-z-index-dropdown);
  pointer-events: none;
}
.flare-action-anchor__dismiss {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  padding: 0;
  border: 0;
  background: transparent;
  touch-action: none;
  pointer-events: auto;
}
.flare-action-anchor__bounds {
  position: absolute;
  inset: calc(env(safe-area-inset-top, 0px) + 8px) calc(env(safe-area-inset-right, 0px) + 8px)
         calc(env(safe-area-inset-bottom, 0px) + 8px) calc(env(safe-area-inset-left, 0px) + 8px);
}
.flare-action-anchor__panel {
  position: absolute;
  width: min(100%, 10.5rem);
  transform-origin: top right;
  pointer-events: auto;
}
.flare-action-anchor__panel.is-side { width: min(100%, 12.875rem); transform-origin: top left; }
.flare-action-anchor__panel[dir="rtl"] { transform-origin: top left; }
.flare-action-anchor__panel.is-side[dir="rtl"] { transform-origin: top right; }
@media (prefers-reduced-motion: no-preference) {
  .flare-action-anchor__panel:not(.is-sliding) { animation: quick-open 140ms cubic-bezier(.2, .7, .2, 1); }
}
@keyframes quick-open {
  from { opacity: 0; transform: scale(.965); }
}
</style>
