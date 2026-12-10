<script setup lang="ts">
import { computed, type Component } from "vue";
import { flareIcons, type FlareIconName } from "../../shared/icons";

const props = withDefaults(
  defineProps<{
    /** A canonical Flare icon name (see the gallery). */
    name?: FlareIconName;
    /** A component provided by an icon button or a composition slot. */
    glyph?: Component;
    /** Token size for product UI; numeric sizes remain available for media overlays. */
    size?: "sm" | "md" | "lg" | "xl" | "inherit" | number;
    /**
     * The icon's own accessible name. Leave it unset for the common case — an
     * icon inside an already-labelled control — and the icon is hidden from
     * assistive technology instead of being announced as an unnamed image.
     */
    ariaLabel?: string;
  }>(),
  { size: "md", ariaLabel: undefined },
);
const shape = computed(() => props.glyph ?? (props.name ? flareIcons[props.name] : undefined));
const resolvedSize = computed(() => {
  if (typeof props.size === "number") return `${props.size}px`;
  return props.size === "inherit" ? undefined : `var(--flare-size-icon-size-${props.size})`;
});
const decorative = computed(() => !props.ariaLabel);
</script>

<template>
  <!-- A stable class so hosts style the icon without reaching for the icon runtime's own class name. -->
  <i
    class="flare-icon"
    :style="{ fontSize: resolvedSize }"
    role="img"
    :aria-hidden="decorative ? 'true' : undefined"
    :aria-label="ariaLabel"
  ><component :is="shape" /></i>
</template>

<style scoped>
.flare-icon { display: inline-flex; align-items: center; justify-content: center; flex: none; line-height: 1; vertical-align: middle; }
</style>
