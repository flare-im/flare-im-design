<script setup lang="ts">
/**
 * Joins kit controls into one row: an input with a button after it, a select before an input.
 * The children keep their own behaviour; the group only removes the inner corners and the
 * doubled borders between neighbours. It is a `group` for assistive technology, named by `label`.
 */
defineProps<{
  /** Accessible name of the group, when the row needs one beyond its controls' own names. */
  label?: string;
}>();
</script>

<template>
  <div class="flare-input-group" role="group" :aria-label="label">
    <slot />
  </div>
</template>

<style>
/* Unscoped on purpose: the group reshapes the box of the child components it holds. */
.flare-input-group {
  display: flex;
  align-items: stretch;
  min-width: 0;
}
.flare-input-group > * { min-width: 0; }
.flare-input-group > .flare-input { flex: 1 1 auto; width: auto; }
.flare-input-group > :not(:first-child) { margin-inline-start: -1px; }
.flare-input-group > :not(:first-child):is(.flare-button, .flare-select, .flare-dp),
.flare-input-group > :not(:first-child) :is(.flare-input__field, .flare-select__trigger, .n-base-selection, .flare-dp__trigger) {
  border-start-start-radius: 0;
  border-end-start-radius: 0;
}
.flare-input-group > :not(:last-child):is(.flare-button, .flare-select, .flare-dp),
.flare-input-group > :not(:last-child) :is(.flare-input__field, .flare-select__trigger, .n-base-selection, .flare-dp__trigger) {
  border-start-end-radius: 0;
  border-end-end-radius: 0;
}
/* The focused member draws its ring over its neighbours. */
.flare-input-group > :focus-within { position: relative; z-index: 1; }
.flare-input-group > .flare-button { height: auto; min-height: 100%; }
</style>
