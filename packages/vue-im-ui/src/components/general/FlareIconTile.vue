<script setup lang="ts">
/**
 * A registry icon on a rounded tile of its tone (`flareTileTone`): a row's leading tile (`row`, 35, radius `lg`, glyph
 * 20) or a quick tile (`quick`, 46, radius `xl`, glyph 24). Decorative: the row or tile around it carries the name.
 */
import { computed } from "vue";
import { flareTileTone, type FlareTileTone } from "../../shared/icons";
import FlareGlyph from "./FlareGlyph.vue";

const props = withDefaults(defineProps<{ icon: string; tone?: FlareTileTone; size?: "row" | "quick" }>(), { size: "row" });
const tone = computed(() => props.tone ?? flareTileTone(props.icon));
</script>

<template>
  <span class="flare-icon-tile" :class="`flare-icon-tile--${size}`" :style="{ '--flare-icon-tile-bg': `var(--flare-color-tile-${tone}-background)`, '--flare-icon-tile-fg': `var(--flare-color-tile-${tone}-foreground)` }" :data-tile-tone="tone" aria-hidden="true">
    <FlareGlyph :icon="icon" :size="size === 'quick' ? 'lg' : 'md'" />
  </span>
</template>

<style scoped>
.flare-icon-tile {
  flex: none;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-component-icon-tile-size);
  height: var(--flare-size-component-icon-tile-size);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-icon-tile-bg);
  color: var(--flare-icon-tile-fg);
  line-height: 1;
}
.flare-icon-tile :deep(.flare-icon) { color: inherit; }
.flare-icon-tile--quick {
  width: var(--flare-size-component-quick-tile-size);
  height: var(--flare-size-component-quick-tile-size);
  border-radius: var(--flare-size-radius-xl);
}
</style>
