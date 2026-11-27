<script setup lang="ts">
import { computed, ref, watch } from "vue";

const props = withDefaults(
  defineProps<{
    userId: string;
    displayName?: string;
    avatarUrl?: string;
    size?: number;
  }>(),
  { displayName: "", avatarUrl: "", size: 40 },
);

const imageFailed = ref(false);

const initials = computed(() => {
  const source = props.displayName || props.userId || "U";
  return source.trim().slice(0, 1).toUpperCase();
});

const color = computed(() => {
  const palette = ["#2f6bff", "#0891b2", "#12b76a", "#f59e0b", "#64748b", "#6b94ff"];
  let hash = 0;
  for (const char of props.userId || props.displayName || "user") {
    hash = char.charCodeAt(0) + ((hash << 5) - hash);
  }
  return palette[Math.abs(hash) % palette.length];
});

watch(
  () => props.avatarUrl,
  () => {
    imageFailed.value = false;
  },
);
</script>

<template>
  <span
    class="im-avatar"
    :style="{ width: `${size}px`, height: `${size}px` }"
  >
    <img
      v-if="avatarUrl && !imageFailed"
      class="im-avatar__image"
      :src="avatarUrl"
      :alt="displayName || userId"
      @error="imageFailed = true"
    />
    <span
      v-else
      class="im-avatar__fallback"
      :style="{ backgroundColor: color }"
    >
      {{ initials }}
    </span>
  </span>
</template>

<style scoped>
.im-avatar {
  display: inline-flex;
  flex-shrink: 0;
  border-radius: 50%;
  overflow: hidden;
}
.im-avatar__image,
.im-avatar__fallback {
  display: grid;
  place-items: center;
  width: 100%;
  height: 100%;
  color: #fff;
  font-weight: 600;
  object-fit: cover;
}
</style>
