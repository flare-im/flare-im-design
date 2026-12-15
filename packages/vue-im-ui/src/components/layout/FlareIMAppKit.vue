<script setup lang="ts">
import { flareKeyboardInset } from "../../shared/keyboard-inset";
import { provide, computed, onBeforeUnmount, onMounted, ref, watch } from "vue";
import {
  resolveApplicationResponsiveMode,
  resolveNavigationVisit,
  resolveNavigationWidth,
  resolvePaneMode,
  type FlareApplicationResponsiveMode,
  type FlareIMAppConfiguration,
  type FlareNavigationIntent,
} from "../../shared/contracts/application";
import { resolveDesktopShortcut, type DesktopShortcutAction } from "../../shared/contracts/interaction-state";
import { vFlareMotion } from "../../composables/motion";
import { provideFlareShell } from "../../composables/useFlareShell";
import { hasFlareModalSurface } from "../../shared/useModalSurface";
import FlareAdaptiveNavigation from "./FlareAdaptiveNavigation.vue";
import FlareShellDestination from "./FlareShellDestination.vue";

// The application shell (FR-095). It measures its own box — not the window — for the responsive mode and hands
// that mode down, draws the navigation the mode calls for, and renders one destination per navigation item
// through the `destination` slot. A destination arranges its own panes (AppLayout, WorkspaceFrame,
// ConversationWorkspace), keeps what it had when the person comes back to it, and hides the phone navigation
// while it shows a page beyond its root.
const props = withDefaults(defineProps<{
  configuration: FlareIMAppConfiguration;
  activeNavigationId: string;
  /** A persisted destination is the initial screen, not a navigation action. */
  restoring?: boolean;
  label?: string;
  /** Give the workspace rail and active mobile icon their own surfaces. */
  appearance?: "default" | "workspace";
  /** Dispatch this navigation action on Control/Command+K on pointer layouts. */
  searchAction?: string;
  /** The navigation action drawn as the brand ＋; Control/Command+N opens its menu. */
  newAction?: string;
  /**
   * The desktop shortcuts (resolveDesktopShortcut names) this shell takes on pointer layouts; the rest stay the
   * browser's. `commandPalette` dispatches `searchAction`, `newConversation` opens the `newAction` menu, and any
   * other is handed to the host as `shortcut`.
   */
  shortcuts?: readonly DesktopShortcutAction[];
}>(), {
  label: "",
  shortcuts: () => ["commandPalette"],
});

const emit = defineEmits<{
  /**
   * A destination, an action or a menu entry was chosen. The root already shown, chosen again while it shows a page
   * beyond its root, arrives here too: the host returns that root to its root page (drafts stay).
   */
  (event: "navigate", id: string, source?: MouseEvent): void;
  (event: "intent", intent: FlareNavigationIntent): void;
  (event: "shortcut", action: DesktopShortcutAction): void;
}>();

defineSlots<{
  /** One destination: rendered once for every navigation item the person has opened, and kept. */
  destination(props: { id: string; active: boolean; emitIntent: (intent: FlareNavigationIntent) => void }): unknown;
  appBar?(): unknown;
  overlay?(): unknown;
  floating?(): unknown;
  command?(): unknown;
}>();

const root = ref<HTMLElement | null>(null);
const width = ref<number>();
let observer: ResizeObserver | undefined;
const keyboardViewportHeight = ref<number>();
const keyboardInset = ref(0);
let heightBeforeEditing = 0;
function measureKeyboard(): void {
  const viewport = window.visualViewport;
  const active = document.activeElement;
  const editing = active instanceof HTMLElement && root.value?.contains(active) &&
    (active.isContentEditable || active.matches("textarea, input:is([type=search], [type=text], [type=email], [type=password], [type=tel], [type=url], [type=number], :not([type]))"));
  const height = viewport?.height ?? window.innerHeight;
  // Browser chrome also changes the visible viewport; only an editing-sized loss counts as a keyboard.
  const unzoomed = Math.abs((viewport?.scale ?? 1) - 1) < 0.01;
  const loss = Math.max(heightBeforeEditing, window.innerHeight) - height;
  const occluded = unzoomed && loss > (keyboardInset.value ? 0 : 80);
  if (occluded && (editing || keyboardViewportHeight.value !== undefined)) {
    keyboardInset.value = loss;
    keyboardViewportHeight.value = height;
  } else {
    if (!editing) heightBeforeEditing = window.innerHeight;
    keyboardInset.value = 0;
    keyboardViewportHeight.value = undefined;
  }
}
const measureAfterFocus = () => queueMicrotask(measureKeyboard);
const rail = ref<InstanceType<typeof FlareAdaptiveNavigation> | null>(null);
function onShortcut(event: KeyboardEvent): void {
  if (!responsiveMode.value || mobile.value || hasFlareModalSurface()) return;
  if (event.defaultPrevented || event.isComposing || event.repeat || event.altKey || event.shiftKey || !(event.ctrlKey || event.metaKey)) return;
  const shortcut = resolveDesktopShortcut({ key: event.key, primary: true });
  if (!shortcut || !props.shortcuts.includes(shortcut)) return;
  if (shortcut === "commandPalette") openSearch(event);
  else if (shortcut === "newConversation") {
    if (!props.newAction) return;
    event.preventDefault();
    void rail.value?.openMenu(props.newAction);
  } else {
    event.preventDefault();
    emit("shortcut", shortcut);
  }
}
function openSearch(event: KeyboardEvent): void {
  const action = props.configuration.navigationActions?.find(({ id }) => id === props.searchAction);
  if (!action || action.disabled) return;
  event.preventDefault();
  const active = document.activeElement;
  // Give the search surface a usable return target when a shortcut starts from the document: the key that
  // advertises the shortcut, in the rail or in a destination's title row.
  if (!active || active === document.body || active === document.documentElement) {
    const visible = (el: HTMLElement) => el.getClientRects().length > 0;
    const keys = [...(root.value?.querySelectorAll<HTMLElement>('[aria-keyshortcuts~="Meta+K"]') ?? [])];
    keys.find(visible)?.focus({ preventScroll: true });
  }
  emit("navigate", action.id);
}
function measure(): void {
  width.value = root.value?.clientWidth || undefined;
}
onMounted(() => {
  measure();
  measureKeyboard();
  window.addEventListener("resize", measureKeyboard);
  document.addEventListener("keydown", onShortcut);
  window.visualViewport?.addEventListener("resize", measureKeyboard);
  if (typeof ResizeObserver !== "undefined" && root.value) {
    observer = new ResizeObserver(measure);
    observer.observe(root.value);
  }
});
onBeforeUnmount(() => {
  observer?.disconnect();
  window.removeEventListener("resize", measureKeyboard);
  document.removeEventListener("keydown", onShortcut);
  window.visualViewport?.removeEventListener("resize", measureKeyboard);
});

const responsiveMode = computed<FlareApplicationResponsiveMode | undefined>(() =>
  width.value === undefined ? undefined : resolveApplicationResponsiveMode(width.value));

const mobile = computed(() => responsiveMode.value === "mobile");
provide(flareKeyboardInset, computed(() => mobile.value ? keyboardInset.value : 0));

// Every destination opened so far stays mounted; one whose navigation item is gone is dropped, and when that was the
// active one the host is asked to show the root resolveNavigationVisit picks (spec/navigation-visit-vectors.json).
const navigationIds = computed(() => props.configuration.navigation.flatMap((group) =>
  group.items.filter((item) => item.visible !== false).map((item) => item.id)));
const visited = ref<string[]>([]);
const entered = ref("");
watch(() => props.activeNavigationId, (id, previous) => {
  entered.value = !props.restoring && navigationIds.value.includes(previous) ? id : "";
});
watch([() => props.activeNavigationId, navigationIds], ([id, items]) => {
  const visit = resolveNavigationVisit(items, id, visited.value);
  visited.value = visit.visited;
  if (visit.active !== id) emit("navigate", visit.active);
}, { immediate: true });
// Mounted in navigation order, not visit order: moving a kept destination in the DOM would lose its scroll positions.
const mounted = computed(() => [
  ...navigationIds.value.filter((id) => visited.value.includes(id)),
  ...visited.value.filter((id) => !navigationIds.value.includes(id)),
]);

// Pages beyond the root, per destination. The phone navigation steps aside while the active one has any.
const depths = ref<Record<string, number>>({});
function onDepth(id: string, depth: number): void {
  if ((depths.value[id] ?? 0) !== depth) depths.value = { ...depths.value, [id]: depth };
}
// Budget the rail even when hidden, so removing it cannot trigger a resize loop.
const navigationHidden = computed(() => {
  if (mobile.value && keyboardViewportHeight.value !== undefined) return true;
  if (!depths.value[props.activeNavigationId] || !responsiveMode.value || !width.value) return false;
  return mobile.value || resolvePaneMode(width.value, false, {
    navigationWidth: resolveNavigationWidth(responsiveMode.value),
  }) === "singlePane";
});
provideFlareShell(computed(() => navigationHidden.value ? "mobile" : responsiveMode.value));
function forwardNavigation(...args: [id: string, source?: MouseEvent]): void {
  const [id] = args;
  // The active root again: while it shows a page beyond its root, `navigate` to it asks the host for its root page;
  // at its root page the shell scrolls it to the top instead. Drafts are left alone.
  if (id === props.activeNavigationId && navigationIds.value.includes(id) && !(depths.value[id] ?? 0)) scrollToTop(id);
  else emit("navigate", ...args);
}
/** Scrolls the root page's own scroll areas to the top; a chat open beside the list (the frame's main pane) keeps its place. */
function scrollToTop(id: string): void {
  const destination = [...(root.value?.querySelectorAll<HTMLElement>("[data-destination]") ?? [])].find((el) => el.dataset.destination === id);
  for (const element of destination?.querySelectorAll<HTMLElement>("*") ?? []) {
    const owner = element.closest('main, [role="main"]');
    if (element.scrollTop > 0 && !(owner && owner !== destination && destination!.contains(owner))) element.scrollTop = 0;
  }
}
const emitIntent = (intent: FlareNavigationIntent) => emit("intent", intent);
</script>

<template>
  <section
    ref="root"
    class="flare-im-app-kit"
    :data-appearance="appearance"
    :data-responsive-mode="responsiveMode"
    :data-navigation-hidden="navigationHidden || undefined"
    :aria-label="label || undefined"
    :style="mobile && keyboardViewportHeight ? { maxHeight: `${keyboardViewportHeight}px` } : undefined"
    @focusin="measureAfterFocus"
    @focusout="measureAfterFocus"
  >
    <header v-if="mobile && $slots.appBar" class="flare-im-app-kit__app-bar"><slot name="appBar" /></header>
    <div v-if="responsiveMode && !mobile && !navigationHidden" class="flare-im-app-kit__rail">
      <FlareAdaptiveNavigation
        ref="rail"
        :groups="configuration.navigation"
        :active-id="activeNavigationId"
        :responsive-mode="responsiveMode"
        presentation="rail"
        :label="label"
        :identity="configuration.identity"
        :actions="configuration.navigationActions"
        :search-action="searchAction"
        :new-action="newAction"
        @navigate="forwardNavigation"
      />
    </div>
    <div class="flare-im-app-kit__destinations">
      <FlareShellDestination
        v-for="id in mounted"
        :key="id"
        v-flare-motion="id === entered ? { key: id, kind: 'peer', appear: true } : undefined"
        :data-destination="id"
        :active="id === activeNavigationId"
        @depth="onDepth(id, $event)"
      >
        <slot name="destination" :id="id" :active="id === activeNavigationId" :emit-intent="emitIntent" />
      </FlareShellDestination>
    </div>
    <FlareAdaptiveNavigation
      v-if="mobile && !navigationHidden"
      class="flare-im-app-kit__bottom"
      :groups="configuration.navigation"
      :active-id="activeNavigationId"
      responsive-mode="mobile"
      presentation="bottom"
      :label="label"
      @navigate="forwardNavigation"
    />
    <div class="flare-im-app-kit__overlay"><slot name="overlay" /></div>
    <div class="flare-im-app-kit__floating"><slot name="floating" /></div>
    <div class="flare-im-app-kit__command"><slot name="command" /></div>
  </section>
</template>

<style scoped>
/* One stable grid for every mode, so a destination never moves to another parent (and never remounts) when the
   window crosses a breakpoint. */
.flare-im-app-kit {
  position: relative;
  display: grid;
  width: 100%;
  height: 100%;
  min-width: 0;
  min-height: 0;
  overflow: hidden;
  grid-template-columns: minmax(0, 1fr);
  grid-template-rows: auto minmax(0, 1fr) auto;
  grid-template-areas: "bar" "destinations" "bottom";
  color: var(--flare-color-text-primary);
  background: var(--flare-color-bg-primary);
}
.flare-im-app-kit:not([data-responsive-mode="mobile"]) {
  grid-template-columns: auto minmax(0, 1fr);
  grid-template-rows: minmax(0, 1fr);
  grid-template-areas: "rail destinations";
}
.flare-im-app-kit__app-bar { grid-area: bar; padding-top: env(safe-area-inset-top); border-bottom: 1px solid var(--flare-color-border-primary); }
.flare-im-app-kit__rail { grid-area: rail; min-height: 0; }
.flare-im-app-kit__destinations { grid-area: destinations; position: relative; min-width: 0; min-height: 0; overflow: hidden; }
.flare-im-app-kit__bottom { grid-area: bottom; }
.flare-im-app-kit[data-appearance="workspace"]:not([data-responsive-mode="mobile"]) {
  background: var(--flare-color-bg-secondary);
}
/* The overlay region covers the shell (global search, full-pane pickers); it lets pointer events through
   wherever it has no content. */
.flare-im-app-kit__overlay { position: absolute; inset: 0; z-index: var(--flare-z-index-overlay); pointer-events: none; }
.flare-im-app-kit__overlay > * { pointer-events: auto; }
.flare-im-app-kit__floating,
.flare-im-app-kit__command { display: contents; }
</style>
