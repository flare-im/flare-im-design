<script setup lang="ts">
import { onBeforeUnmount, shallowRef } from "vue";
import { FlareIcon, FlareModal, flareIconNameOrFallback, useFlareI18n } from "@flareim/design-vue";
import CorePluginPage from "./CorePluginPage.vue";
import type { CorePluginFlowHostOptions } from "./context";
import type { CorePluginCapabilityRequestFeed, CorePluginCapabilityResult, CorePluginIdentity } from "./capabilityRequests";
import type { CorePluginPageEntry } from "./pluginPage";

const props = defineProps<{
  options: CorePluginFlowHostOptions;
  requests: CorePluginCapabilityRequestFeed;
  complete: (requestId: number, result: CorePluginCapabilityResult) => Promise<void>;
  pluginIdentity?: (pluginId: string, locale: string) => CorePluginIdentity | undefined | Promise<CorePluginIdentity | undefined>;
}>();
const { t } = useFlareI18n();
type FlowEntry = CorePluginPageEntry & { flowId: string; requestId: number; identity?: CorePluginIdentity; ending?: boolean };
const stack = shallowRef<FlowEntry[]>([]);
// A delayed copy of a pending request must never reopen a settled modal.
const seen = new Set<string>();
const maxDepth = 3;

function remove(flowId: string): void {
  const at = stack.value.findIndex(entry => entry.flowId === flowId);
  if (at >= 0) stack.value = stack.value.slice(0, at);
}
async function reply(entry: FlowEntry, result: CorePluginCapabilityResult): Promise<void> {
  if (entry.ending || !stack.value.includes(entry)) return;
  entry.ending = true;
  stack.value = [...stack.value];
  try { await props.complete(entry.requestId, result); } catch { /* The engine may already have closed it. */ }
  finally { remove(entry.flowId); }
}
const stop = props.requests(({ method, request, requestId }) => {
  if (method !== "openFlow" && method !== "closeFlow") return;
  const { flowId, pluginId, page, arguments: args, parentFlowId, conversationId, locale } = request;
  if (method === "closeFlow") {
    if (typeof flowId === "string") {
      seen.add(flowId);
      remove(flowId);
    }
    return;
  }
  if (typeof flowId === "string" && seen.has(flowId)) return;
  if (typeof flowId === "string" && flowId) seen.add(flowId);
  const parent = stack.value.at(-1);
  if (!props.options.port || !flowId || typeof flowId !== "string" || !pluginId || typeof pluginId !== "string"
      || !page || typeof page !== "string" || typeof locale !== "string"
      || (conversationId !== null && typeof conversationId !== "string")
      || !args || typeof args !== "object" || Array.isArray(args) || (args as Record<string, unknown>).flowId !== flowId
      || parent?.ending || parentFlowId !== (parent?.flowId ?? null) || stack.value.length >= maxDepth) {
    void props.complete(requestId, { unavailable: true }).catch(() => undefined);
    return;
  }
  const entry: FlowEntry = {
    flowId, requestId, pluginId, page, title: "", args: args as Record<string, unknown>,
    ...(conversationId ? { conversationId } : {}),
  };
  stack.value = [...stack.value, entry];
  if (props.pluginIdentity) {
    void Promise.resolve().then(() => props.pluginIdentity?.(pluginId, locale)).then(identity => {
      if (identity && stack.value.includes(entry)) {
        entry.identity = identity;
        stack.value = [...stack.value];
      }
    }).catch(() => undefined);
  }
});
onBeforeUnmount(() => {
  stop();
  for (const entry of [...stack.value].reverse()) {
    if (!entry.ending) void props.complete(entry.requestId, { cancelled: true }).catch(() => undefined);
  }
  stack.value = [];
});
</script>

<template>
  <FlareModal v-for="(entry, index) in stack" :key="entry.flowId" :open="true"
    :title="entry.identity?.name ?? entry.pluginId" :busy="entry.ending"
    :dismissible="index === stack.length - 1"
    max-height="85dvh" fill :scrollable="false" @close="reply(entry, { cancelled: true })">
    <template #title>
      <span class="flare-plugin-flow-source">
        <FlareIcon :name="flareIconNameOrFallback(entry.identity?.icon) ?? 'plugin'" />
        {{ entry.identity?.name ?? entry.pluginId }}
      </span>
    </template>
    <div class="flare-plugin-flow-content" :inert="index !== stack.length - 1 || entry.ending">
      <CorePluginPage :root="entry" v-bind="options" :load-failed-text="t('pluginRuntime.unavailable')"
        @back="reply(entry, { cancelled: true })"
        @flow-unavailable="reply(entry, { unavailable: true })"
        @flow-complete="remove(entry.flowId)" />
    </div>
  </FlareModal>
</template>

<style scoped>
.flare-plugin-flow-source { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); overflow-wrap: anywhere; }
.flare-plugin-flow-content { height: 100%; min-height: 0; }
</style>
