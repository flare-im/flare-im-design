<script setup lang="ts">
/**
 * The top of a wide navigation rail (FlareAdaptiveNavigation), the same on four kits: the person's avatar, the
 * actions under it (a ＋ that opens its menu to the right, search), then a short divider above the roots. Pointer
 * hover and keyboard focus show each control's name in a tip beside it. Every choice reaches the host through
 * `navigate`; the avatar reports `profile`.
 */
import { nextTick, ref } from "vue";
import type { FlareNavigationIdentity, FlareNavigationItem } from "../../shared/contracts/application";
import { flareLayout } from "../../design-system/theme/layout-tokens";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareGlyph from "../general/FlareGlyph.vue";

const props = defineProps<{
  identity?: FlareNavigationIdentity;
  actions: readonly FlareNavigationItem[];
  /** The action the search shortcut opens: it advertises the shortcut to assistive technology. */
  searchAction?: string;
  /** The action drawn as the brand ＋ (a filled circle with a white plus). */
  newAction?: string;
}>();
const emit = defineEmits<{ (event: "navigate", id: string, source?: MouseEvent): void }>();

const openMenus = ref<Record<string, boolean>>({});
const root = ref<HTMLElement | null>(null);

/** Opens an action's menu as its button would (the ＋ shortcut): focus goes to the button first, so Escape returns there. */
async function openMenu(id: string): Promise<boolean> {
  const action = props.actions.find((item) => item.id === id);
  const button = root.value?.querySelector<HTMLElement>(`[data-rail-action="${id}"]`);
  if (!action?.menu?.length || action.disabled || !button) return false;
  button.focus({ preventScroll: true });
  await nextTick();
  openMenus.value = { ...openMenus.value, [id]: true };
  return true;
}
defineExpose({ openMenu });

// One tip for the whole header, outside the rail (the rail scrolls, so it would clip a tip drawn inside it).
// shortcut: placed to the inline-end in LTR only; an RTL host would need it on the left.
const tip = ref<{ text: string; top: number; left: number } | null>(null);
function showTip(event: Event, text: string): void {
  const target = event.currentTarget;
  if (!(target instanceof HTMLElement) || !text) return;
  const box = target.getBoundingClientRect();
  tip.value = { text, top: box.top + box.height / 2, left: box.right };
}
function hideTip(): void { tip.value = null; }
function onAction(action: FlareNavigationItem, event: MouseEvent): void {
  hideTip();
  if (action.id === props.searchAction) emit("navigate", action.id, event);
  else emit("navigate", action.id);
}
</script>

<template>
  <div ref="root" class="flare-navigation-rail-header" @keydown.esc="hideTip">
    <button
      v-if="identity"
      type="button"
      class="flare-navigation-rail-header__identity"
      :aria-label="identity.accessibilityLabel || identity.displayName"
      @click="hideTip(); emit('navigate', 'profile', $event)"
      @mouseenter="showTip($event, identity.displayName)"
      @focus="showTip($event, identity.displayName)"
      @mouseleave="hideTip"
      @blur="hideTip"
    >
      <FlareAvatar :user-id="identity.userId" :display-name="identity.displayName" :avatar-url="identity.avatarUrl" :local-path="identity.avatarLocalPath" :size="flareLayout.avatarSize" />
    </button>
    <template v-for="action in actions" :key="action.id">
      <!-- An action with a menu: the rail anchors it on its own button (the host cannot reach that button); a chosen
           entry still reaches the host through navigate. -->
      <FlareActionMenu
        v-if="action.menu?.length"
        v-model:open="openMenus[action.id]"
        :items="[...action.menu]"
        :label="action.label"
        :quick="action.id === newAction"
        placement="right-start"
        :width="action.id === newAction ? undefined : '206px'"
        @select="emit('navigate', $event)"
      >
        <button
          type="button"
          class="flare-navigation-rail-header__action"
          :class="{ 'is-open': openMenus[action.id], 'is-new': action.id === newAction }"
          :data-rail-action="action.id"
          :disabled="action.disabled"
          :aria-label="action.accessibilityLabel || action.label"
          @pointerdown="hideTip"
          @mouseenter="showTip($event, action.label)"
          @focus="showTip($event, action.label)"
          @mouseleave="hideTip"
          @blur="hideTip"
        >
          <span v-if="action.id === newAction" class="flare-navigation-rail-header__new"><FlareGlyph icon="add" /></span>
          <FlareGlyph v-else :icon="action.icon || 'add'" size="lg" />
        </button>
      </FlareActionMenu>
      <button
        v-else
        type="button"
        class="flare-navigation-rail-header__action"
        :data-rail-action="action.id"
        :disabled="action.disabled"
        :aria-label="action.accessibilityLabel || action.label"
        :aria-keyshortcuts="action.id === searchAction ? 'Control+K Meta+K' : undefined"
        @click="onAction(action, $event)"
        @mouseenter="showTip($event, action.label)"
        @focus="showTip($event, action.label)"
        @mouseleave="hideTip"
        @blur="hideTip"
      >
        <FlareGlyph :icon="action.icon || 'add'" size="lg" />
      </button>
    </template>
    <hr class="flare-navigation-rail-header__divider" />
    <Teleport to="body">
      <span
        v-if="tip"
        class="flare-navigation-rail-header__tip"
        role="tooltip"
        :style="{ top: `${tip.top}px`, left: `${tip.left}px` }"
      >{{ tip.text }}</span>
    </Teleport>
  </div>
</template>

<style scoped>
.flare-navigation-rail-header {
  display: flex;
  flex: none;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-2xs);
}
.flare-navigation-rail-header__identity,
.flare-navigation-rail-header__action {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
  padding: 0;
  border: 0;
  color: inherit;
  background: transparent;
  font: inherit;
  cursor: pointer;
}
.flare-navigation-rail-header__identity { margin-bottom: 5px; border-radius: var(--flare-size-radius-full); }
/* A hairline keeps a light photo off the rail's ground. */
.flare-navigation-rail-header__identity :deep(.im-avatar) { box-shadow: 0 0 0 1px rgba(17, 24, 39, 0.05); }
.flare-navigation-rail-header__action { border-radius: var(--flare-size-radius-card); }
.flare-navigation-rail-header__action :deep(svg) { stroke-width: 2; }
.flare-navigation-rail-header__identity:focus-visible,
.flare-navigation-rail-header__action:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
/* Actions are not destinations: no selected state, only hover and an open menu, which wear the same ground. */
.flare-navigation-rail-header__action:hover:not(:disabled),
.flare-navigation-rail-header__action.is-open { color: var(--flare-color-text-primary); background: var(--flare-color-bg-tertiary); }
.flare-navigation-rail-header__action:disabled { opacity: var(--flare-opacity-disabled); cursor: not-allowed; }
.flare-navigation-rail-header__new {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-layout-navigation-rail-new-size);
  height: var(--flare-size-layout-navigation-rail-new-size);
  border-radius: var(--flare-size-radius-full);
  color: var(--flare-color-message-outgoing-foreground);
  background: var(--flare-color-primary);
}
.flare-navigation-rail-header__new :deep(svg) { stroke-width: 2.25; }
.flare-navigation-rail-header__divider {
  width: var(--flare-size-layout-navigation-rail-divider-width);
  margin: 4px 0 7px;
  border: 0;
  border-block-start: 1px solid color-mix(in srgb, var(--flare-color-text-tertiary) 12%, var(--flare-color-border-primary));
}
.flare-navigation-rail-header__tip {
  position: fixed;
  z-index: var(--flare-z-index-dropdown);
  margin-inline-start: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
  border-radius: var(--flare-size-radius-sm);
  color: var(--flare-color-bg-primary);
  background: var(--flare-color-text-primary);
  box-shadow: var(--flare-shadow-md);
  font-size: var(--flare-size-font-size-sm);
  line-height: 1.4;
  white-space: nowrap;
  pointer-events: none;
  transform: translateY(-50%);
}
</style>
