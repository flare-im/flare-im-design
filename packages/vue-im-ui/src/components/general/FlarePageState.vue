<script setup lang="ts">
import FlareButton from "./FlareButton.vue";
import FlareSkeleton from "./FlareSkeleton.vue";
import FlareStatusBanner from "./FlareStatusBanner.vue";

defineProps<{
  loading?: boolean;
  ready?: boolean;
  loadingLabel?: string;
  error?: string;
  retryLabel?: string;
  backLabel?: string;
  shape?: "card" | "list" | "form";
}>();
const emit = defineEmits<{ retry: []; back: [] }>();
</script>

<template>
  <div v-if="error" class="flare-page-state">
    <FlareStatusBanner :text="error" tone="danger" :dot="false" />
    <div v-if="retryLabel || backLabel" class="flare-page-state__actions">
      <FlareButton v-if="retryLabel" wrap :loading="loading" @click="emit('retry')">{{ retryLabel }}</FlareButton>
      <FlareButton v-if="backLabel" wrap variant="secondary" @click="emit('back')">{{ backLabel }}</FlareButton>
    </div>
  </div>
  <div v-else-if="loading && !ready" role="status" :aria-label="loadingLabel" aria-busy="true">
    <FlareSkeleton :variant="shape ?? 'list'" />
  </div>
  <slot v-if="ready" />
</template>

<style scoped>
.flare-page-state { display: grid; gap: var(--flare-size-spacing-sm); margin-block-end: var(--flare-size-spacing-md); }
.flare-page-state__actions { display: flex; gap: var(--flare-size-spacing-sm); flex-wrap: wrap; }
</style>
