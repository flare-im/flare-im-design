<script setup lang="ts">
import { getCurrentInstance } from "vue";
import FlareIcon from "../../general/FlareIcon.vue";
import MsgIcon from "./MsgIcon.vue";
// Presentational — emits `open`; the host opens the link.
withDefaults(defineProps<{ title?: string; domain?: string; source?: string; warning?: boolean; thumb?: string; description?: string; disabled?: boolean }>(), { title: "link", domain: "" });
const instance = getCurrentInstance();
const actionable = () => Boolean(instance?.vnode.props?.onOpen);
const emit = defineEmits<{ (e: "open"): void }>();
</script>
<template>
  <component :is="actionable() ? 'button' : 'div'" :type="actionable() ? 'button' : undefined"
    class="fm-link" :disabled="actionable() && disabled" @click="actionable() && emit('open')">
    <div v-if="source" class="source">
      <FlareIcon :name="warning ? 'warning' : 'file'" size="sm" />{{ source }}
    </div>
    <img v-if="thumb" class="thumb" :src="thumb" alt="" />
    <div class="meta">
      <b>{{ title }}</b>
      <span v-if="description" class="desc">{{ description }}</span>
      <small v-if="domain">{{ domain }}<MsgIcon name="chevronRight" size="sm" /></small>
    </div>
  </component>
</template>
<style scoped>
.fm-link {
  display: flex; flex-direction: column; gap: var(--flare-size-spacing-xs);
  width: 300px; max-width: 100%; box-sizing: border-box;
  padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-2sm);
  border-radius: 16px 16px 16px 4px; background: var(--flare-color-bg-primary);
  border: 1px solid var(--flare-color-border-secondary);
  text-align: start; color: inherit; font: inherit; overflow-wrap: anywhere;
}
.thumb { width: 100%; max-height: 144px; object-fit: cover; border-radius: var(--flare-size-radius-md); }
.meta { min-width: 0; display: grid; gap: var(--flare-size-spacing-xs); }
.meta b { font-size: var(--flare-size-font-size-lg); font-weight: 700; color: var(--flare-color-text-primary); }
.meta .desc { font-size: var(--flare-size-font-size-sm); color: var(--flare-color-text-secondary); }
.source, .meta small { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); color: var(--flare-color-primary-text); }
.source { font-weight: 600; font-size: var(--flare-size-font-size-sm); }
</style>
