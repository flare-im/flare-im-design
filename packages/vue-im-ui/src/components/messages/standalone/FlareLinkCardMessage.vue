<script setup lang="ts">
import { getCurrentInstance } from "vue";
import MsgIcon from "./MsgIcon.vue";
// Presentational — emits `open`; the host opens the link.
withDefaults(defineProps<{ title?: string; domain?: string; thumb?: string; description?: string; disabled?: boolean }>(), { title: "link", domain: "" });
const instance = getCurrentInstance();
const actionable = () => Boolean(instance?.vnode.props?.onOpen);
const emit = defineEmits<{ (e: "open"): void }>();
</script>
<template>
  <component :is="actionable() ? 'button' : 'div'" :type="actionable() ? 'button' : undefined"
    class="fm-link" :disabled="actionable() && disabled" @click="actionable() && emit('open')">
    <div class="thumb"><img v-if="thumb" :src="thumb" alt="" /><MsgIcon v-else name="image" size="lg" /></div>
    <div class="meta">
      <b>{{ title }}</b>
      <span v-if="description" class="desc">{{ description }}</span>
      <small><MsgIcon name="link" size="sm" />{{ domain }}</small>
    </div>
  </component>
</template>
<style scoped>
.fm-link { color: inherit; font: inherit; text-align: start; display: inline-flex; gap: var(--flare-size-spacing-2sm); align-items: center; box-sizing: border-box; max-width: min(300px, 100%); padding: 8px var(--flare-size-spacing-2sm); border-radius: 16px 16px 16px 4px; background: var(--flare-color-bg-primary); border: 1px solid var(--flare-color-border-secondary); cursor: pointer; }
.thumb { width: 48px; height: 48px; border-radius: 8px; flex: none; overflow: hidden; background: var(--flare-color-bg-tertiary); display: grid; place-items: center; color: var(--flare-color-text-tertiary); }
.thumb img { width: 100%; height: 100%; object-fit: cover; }
.meta { min-width: 0; display: flex; flex-direction: column; gap: 3px; }
.meta b { font-size: 14px; font-weight: 500; color: var(--flare-color-text-primary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.meta .desc { font-size: 12px; color: var(--flare-color-text-secondary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.meta small { display: flex; align-items: center; gap: 3px; color: var(--flare-color-text-tertiary); }
</style>
