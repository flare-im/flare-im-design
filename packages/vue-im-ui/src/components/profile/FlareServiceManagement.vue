<script setup lang="ts">
/** Render only the host's latest projection. Reordering is confirmed when the host updates the list. */
import { computed, nextTick, ref, watch } from "vue";
import { ArrowDownOutline, Star, StarOutline } from "../../shared/icon-glyphs";
import { useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import {
  FLARE_SERVICE_PIN_LIMIT, flareMeAppCopy, flareServiceGroupLabel, type FlareMeServices, type FlareServiceAction,
} from "../../utils/meMenu";
import FlareButton from "../general/FlareButton.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareSectionTitle from "../layout/FlareSectionTitle.vue";
import FlareSettingsNotice from "../layout/FlareSettingsNotice.vue";

const props = defineProps<{ services: FlareMeServices | null; busy?: boolean; error?: string | null }>();
const emit = defineEmits<{ action: [action: FlareServiceAction, id: string] }>();
const locale = useFlareLocaleOptional();
const copy = (key: string) => flareMeAppCopy(locale.value, `me.service${key}`);
const label = (key: string, name: string) => copy(key).replace("{name}", () => name);
const groups = computed(() => {
  const pins = props.services?.items ?? [];
  const pinned = new Set(pins.map(item => item.key));
  const hidden = props.services?.hidden ?? [];
  const count = String(pins.length);
  return [
    { key: "pinned", title: copy("PinnedCount").replace("{count}", count),
      ariaLabel: copy("PinnedCountLabel").replace("{count}", count), items: pins },
    { key: "others", title: copy("Others"), items: props.services?.catalog.filter(item => !pinned.has(item.key)) ?? [] },
    ...(hidden.length ? [{ key: "hidden", title: copy("Hidden"), items: hidden }] : []),
  ];
});

const list = ref<HTMLElement>();
const limitId = ref<string>();
let moving: { action: "movePinUp" | "movePinDown"; id: string } | undefined;
watch(() => props.services, () => { limitId.value = undefined; });
watch([() => props.services, () => props.busy], () => {
  if (!moving || props.busy) return;
  const { action, id } = moving;
  moving = undefined;
  const index = props.services?.items.findIndex(item => item.key === id) ?? -1;
  const row = list.value?.querySelectorAll(".flare-service-management__row")[index];
  // The triggering arrow disappears at the boundary. Focus its opposite in the same row.
  const arrow = row?.querySelector<HTMLButtonElement>(`[data-move="${action}"]`) ?? row?.querySelector<HTMLButtonElement>("[data-move]");
  arrow?.focus();
}, { flush: "post" });

function send(action: FlareServiceAction, id: string) {
  if (props.busy || !props.services) return;
  if (action === "pin" && props.services.items.length >= FLARE_SERVICE_PIN_LIMIT) {
    limitId.value = id;
    nextTick(() => list.value?.querySelector('[role="status"]')?.scrollIntoView({ block: "nearest" }));
    return;
  }
  limitId.value = undefined;
  if (action === "movePinUp" || action === "movePinDown") moving = { action, id };
  emit("action", action, id);
}
function moveByKey(event: KeyboardEvent, id: string, index: number, count: number) {
  if (!event.altKey || event.metaKey || event.ctrlKey || event.shiftKey || props.busy) return;
  if (event.key === "ArrowUp" && index > 0) send("movePinUp", id);
  else if (event.key === "ArrowDown" && index + 1 < count) send("movePinDown", id);
  else return;
  event.preventDefault();
}
</script>

<template>
  <div ref="list" class="flare-service-management" :aria-busy="busy">
    <FlareSettingsNotice :text="copy('ManageHint')" />
    <FlareSettingsNotice v-if="error" role="alert" :text="error" />
    <section v-for="group in groups" :key="group.key" class="flare-service-management__section">
      <FlareSectionTitle :title="group.title" :ariaLabel="group.ariaLabel" />
      <TransitionGroup name="flare-service">
        <div v-for="(item, index) in group.items" :key="item.key">
          <div
            class="flare-service-management__row" :class="{ 'is-hidden': group.key === 'hidden' }"
            role="group" :aria-label="item.label"
            @keydown="group.key === 'pinned' && moveByKey($event, item.key, index, group.items.length)"
          >
            <FlareIconButton
              v-if="group.key !== 'hidden'" :icon="group.key === 'pinned' ? Star : StarOutline"
              :ariaLabel="label(group.key === 'pinned' ? 'Unpin' : 'Pin', item.label)"
              :background="group.key === 'pinned' ? 'transparent' : undefined"
              toggle :active="group.key === 'pinned'" :custom-size="44" :disabled="busy"
              @click="send(group.key === 'pinned' ? 'unpin' : 'pin', item.key)"
            />
            <div class="flare-service-management__name">
              <div :title="item.label">{{ item.label }}</div>
              <div>{{ flareServiceGroupLabel(locale, services?.groups.get(item.key) ?? 'other') }}</div>
            </div>
            <FlareIconButton
              v-if="group.key === 'pinned' && index > 0" data-move="movePinUp"
              :icon="ArrowDownOutline" :custom-size="44" :disabled="busy" aria-keyshortcuts="Alt+ArrowUp"
              :ariaLabel="label('MoveUpLabel', item.label)" @click="send('movePinUp', item.key)"
            />
            <FlareIconButton
              v-if="group.key === 'pinned' && index < group.items.length - 1" data-move="movePinDown"
              :icon="ArrowDownOutline" :custom-size="44" :disabled="busy" aria-keyshortcuts="Alt+ArrowDown"
              :ariaLabel="label('MoveDownLabel', item.label)" @click="send('movePinDown', item.key)"
            />
            <FlareButton
              variant="text" appearance="text" :disabled="busy"
              :aria-label="label(group.key === 'hidden' ? 'RestoreLabel' : 'HideLabel', item.label)"
              :label="copy(group.key === 'hidden' ? 'Restore' : 'Hide')"
              @click="send(group.key === 'hidden' ? 'restore' : 'hide', item.key)"
            />
          </div>
          <FlareSettingsNotice v-if="limitId === item.key" role="status" :text="copy('PinLimit')" />
        </div>
      </TransitionGroup>
    </section>
  </div>
</template>

<style scoped>
.flare-service-management__section + .flare-service-management__section {
  border-top: var(--flare-size-spacing-sm) solid var(--flare-color-bg-secondary);
}
.flare-service-management__row {
  display: flex; align-items: center;
  min-height: var(--flare-size-component-list-row-min-height);
  padding: var(--flare-size-spacing-xs);
  padding-inline-end: var(--flare-size-spacing-sm);
}
.flare-service-management__row.is-hidden { padding-inline-start: var(--flare-size-layout-control-pad-xmd); }
.flare-service-management__name { flex: 1; min-width: 0; color: var(--flare-color-text-primary); font-size: var(--flare-size-font-size-xl); }
.flare-service-management__name > div { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }
.flare-service-management__name > div + div { color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-md); }
.flare-service-management__row [data-move="movePinUp"] :deep(.flare-icon) { transform: rotate(180deg); }
.flare-service-management__row .flare-button { min-height: var(--flare-size-layout-touch-target-min); padding-inline: var(--flare-size-spacing-xs); }
.flare-service-move { transition: transform var(--flare-transition-fast); }
@media (prefers-reduced-motion: reduce) {
  .flare-service-move { transition-property: none; }
}
</style>
