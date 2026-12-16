<script setup lang="ts">
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import type { FlareConnectionStatus } from "../../utils/connectionNotice";
import FlareConnectionLabel from "../shell/FlareConnectionLabel.vue";
// Screen-level large-title header — the quiet top bar for a tab surface
// (inbox / directory / me). Distinct from ChatHeader (conversation chrome).
withDefaults(defineProps<{
  title: string;
  eyebrow?: string;
  meta?: string;
  compact?: boolean;
  wrap?: boolean;
  appearance?: "destination";
  as?: "header" | "div";
  /**
   * A short passing state ("同步中"): a 14px spinning ring and 13px secondary text, announced politely. It sits just
   * before the actions when there are any, else beside the title — never a banner that pushes the content down.
   */
  status?: string;
  /**
   * The latest `connection://status`: a FlareConnectionLabel in the status's place (连接中… / 等待网络… / 收取中…
   * once an outage or a catch-up lasts 2 s), showing `status` while quiet. It never moves the header.
   */
  connection?: FlareConnectionStatus | null;
}>(), { as: "header", connection: undefined });
const { isH5 } = useFlareAdaptiveSafe();
</script>

<template>
  <component :is="as" class="flare-screen-header" :class="{ 'flare-screen-header--compact': compact, 'flare-screen-header--destination': appearance === 'destination', 'flare-screen-header--embedded': as === 'div', 'flare-screen-header--wrap': wrap, 'is-phone': isH5 }">
    <!-- Back, a profile avatar, a picker: what the screen is reached through, before its title. -->
    <div v-if="$slots.leading" class="flare-screen-header__leading"><slot name="leading" /></div>
    <div class="flare-screen-header__heading" :class="{ 'is-hugging': (status || connection !== undefined) && !$slots.actions }">
      <span v-if="eyebrow" class="flare-screen-header__eyebrow">{{ eyebrow }}</span>
      <h1 class="flare-screen-header__title">{{ title }}</h1>
      <span v-if="meta" class="flare-screen-header__meta">{{ meta }}</span>
    </div>
    <FlareConnectionLabel v-if="connection !== undefined" class="flare-screen-header__connection" :status="connection">
      <span v-if="status" class="flare-screen-header__status" role="status"><i class="flare-screen-header__ring" aria-hidden="true" />{{ status }}</span>
    </FlareConnectionLabel>
    <span v-else-if="status" class="flare-screen-header__status" role="status"><i class="flare-screen-header__ring" aria-hidden="true" />{{ status }}</span>
    <div class="flare-screen-header__actions flare-header-actions" :class="{ 'is-phone': isH5 }">
      <slot name="actions" />
    </div>
  </component>
</template>

<style scoped>
.flare-screen-header {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: var(--flare-size-spacing-2md) 16px;
  background: var(--flare-color-bg-primary);
}
.flare-screen-header__leading {
  display: flex;
  flex: 0 0 auto;
  align-items: center;
}
.flare-screen-header__heading {
  flex: 1;
  display: grid;
  gap: 2px;
  min-width: 0;
}
/* With no actions the status follows the title instead of sitting at the far edge. */
.flare-screen-header__heading.is-hugging { flex: 0 1 auto; }
.flare-screen-header__status {
  display: inline-flex;
  flex: none;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  margin-inline-end: var(--flare-size-spacing-2xs);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-md);
  line-height: 20px;
  white-space: nowrap;
}
.flare-screen-header__ring {
  flex: none;
  width: 14px;
  height: 14px;
  box-sizing: border-box;
  border: 2px solid var(--flare-color-bg-selected);
  border-top-color: var(--flare-color-primary);
  border-radius: 50%;
  animation: flare-screen-header-turn var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-screen-header-turn { to { transform: rotate(1turn); } }
@media (prefers-reduced-motion: reduce) {
  .flare-screen-header__ring { animation: none; border-color: var(--flare-color-primary); background: var(--flare-color-bg-selected); }
}
.flare-screen-header__eyebrow {
  color: var(--flare-color-text-tertiary);
  font-size: 11px;
  font-weight: 700;
  line-height: 1.2;
  text-transform: uppercase;
}
.flare-screen-header__title {
  margin: 0;
  font-size: var(--flare-size-font-size-5xl);
  font-weight: 700;
  line-height: 1.2;
  color: var(--flare-color-text-primary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-screen-header__meta {
  overflow: hidden;
  color: var(--flare-color-text-tertiary);
  font-size: 12px;
  font-weight: 500;
  line-height: 1.35;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-screen-header--wrap .flare-screen-header__title,
.flare-screen-header--wrap .flare-screen-header__meta { white-space: normal; overflow-wrap: anywhere; }
.flare-screen-header__actions {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  flex: 0 0 auto;
}
.flare-screen-header--compact { min-height: 56px; box-sizing: border-box; padding-block: 6px; }
.flare-screen-header--compact.is-phone { padding-block: var(--flare-size-spacing-xs); }
.flare-screen-header--compact .flare-screen-header__title { font-size: var(--flare-size-font-size-4xl); }
/* A root page's header (消息, 通讯录, 圈子, 我): 60 tall with a 19/600 title on wide layouts, 56 with 24/600 on phones;
   the title starts on the rows' avatar edge (18 / 19). */
.flare-screen-header--destination {
  min-height: var(--flare-size-layout-header-height);
  padding: calc(var(--flare-size-spacing-2xs) + env(safe-area-inset-top)) var(--flare-size-spacing-2sm) var(--flare-size-spacing-2xs) 18px;
  box-sizing: border-box;
  gap: 3px;
}
.flare-screen-header--destination.is-phone:not(.flare-screen-header--embedded) {
  min-height: calc(var(--flare-size-layout-header-height-mobile) + env(safe-area-inset-top));
  padding: calc(var(--flare-size-spacing-xs) + env(safe-area-inset-top)) var(--flare-size-spacing-md) var(--flare-size-spacing-xs) 19px;
}
.flare-screen-header--destination .flare-screen-header__leading {
  justify-content: center;
  min-width: var(--flare-size-layout-touch-target-min);
  min-height: var(--flare-size-layout-touch-target-min);
}
.flare-screen-header--destination .flare-screen-header__title {
  font-size: var(--flare-text-screen-title-font-size);
  font-weight: var(--flare-text-screen-title-weight);
  line-height: var(--flare-text-screen-title-line-height);
}
.flare-screen-header--destination.is-phone .flare-screen-header__title {
  font-size: var(--flare-text-screen-title-mobile-font-size);
  font-weight: var(--flare-text-screen-title-mobile-weight);
  line-height: var(--flare-text-screen-title-mobile-line-height);
  letter-spacing: 0.01em;
}
.flare-screen-header--destination .flare-screen-header__actions { gap: 0; }
.flare-screen-header--embedded {
  width: 100%;
  min-height: 0;
  padding: 0;
  padding-inline-end: var(--flare-size-spacing-sm);
  background: transparent;
}
/* A destination header inside a page header: the page header's own padding is the whole inset. */
.flare-screen-header--embedded.flare-screen-header--destination { padding-inline-end: 0; }
</style>
