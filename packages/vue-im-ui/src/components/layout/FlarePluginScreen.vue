<script setup lang="ts">
import { computed, onMounted, onScopeDispose, ref, watch } from "vue";
import { useFlareAdaptiveProvider } from "../../composables/useAdaptiveMode";
import { flareLayout } from "../../design-system/theme/layout-tokens";
import { resolvePaneMode } from "../../shared/contracts/application";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { ArrowBackOutline } from "../../shared/icon-glyphs";
import { useFlarePlatformProvider } from "../../shared/platform/useFlarePlatform";
import { provideFlareConfig, useFlareConfig } from "../../shared/useFlareConfig";
import { useFlareHostChrome } from "../../shared/hostChrome";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareScreen from "./FlareScreen.vue";
import FlareScreenHeader from "./FlareScreenHeader.vue";

const props = withDefaults(defineProps<{
  title: string;
  /** Use the grouped screen background when the page brings its own cards. */
  surface?: "surface" | "canvas" | "brand";
  textScale?: number;
  /** Leave the body edge to edge when the page supplies its own panes. */
  flush?: boolean;
  phoneFooter?: boolean;
  contentMaxWidth?: number;
  footerMaxWidth?: number;
  backLabel?: string;
  safeArea?: Partial<Record<"top" | "right" | "bottom" | "left", number>>;
}>(), { textScale: 1, flush: false, phoneFooter: false });
const emit = defineEmits<{ back: [] }>();
const { t } = useFlareI18nOptional();
// Opened as a host page: the host's bar shows the title and the way back.
const hostChrome = useFlareHostChrome(() => props.title);
const root = ref<HTMLElement>();
const width = ref(0);
const mode = computed(() => resolvePaneMode(width.value, true, { textScale: props.textScale }));
const phone = computed(() => mode.value === "singlePane");
const insets = computed(() => Object.fromEntries(Object.entries(props.safeArea ?? {})
  .filter(([, value]) => Number.isFinite(value) && value >= 0)
  .map(([side, value]) => [`--flare-screen-safe-${side}`, `${value}px`])));
const adaptive = useFlareAdaptiveProvider("h5");
useFlarePlatformProvider({ adaptive });
provideFlareConfig({ ...useFlareConfig(), size: computed(() => phone.value ? "lg" : "md") });
watch(phone, value => adaptive.setLayoutMode(value ? "h5" : "pc"), { flush: "sync" });

let observer: ResizeObserver | undefined;
onMounted(() => {
  if (!root.value) return;
  width.value = root.value.clientWidth;
  observer = new ResizeObserver(([entry]) => { width.value = entry.contentRect.width; });
  observer.observe(root.value);
});
onScopeDispose(() => observer?.disconnect());
</script>

<template>
  <main ref="root" class="flare-plugin-screen" :data-pane-mode="mode" :style="insets">
    <FlareScreen :padded="!flush" :scroll="!flush" :surface="surface" :content-max-width="contentMaxWidth ?? flareLayout.messageTimelineContentMaxWidth">
      <template v-if="!hostChrome" #header>
        <FlareScreenHeader as="div" :title="title" wrap>
          <template #leading>
            <FlareButton v-if="backLabel" variant="text" wrap @click="emit('back')">{{ backLabel }}</FlareButton>
            <FlareIconButton v-else :icon="ArrowBackOutline" :ariaLabel="t('common.back')" :custom-size="flareLayout.touchTarget" @click="emit('back')" />
          </template>
          <template v-if="$slots.actions" #actions><slot name="actions" /></template>
        </FlareScreenHeader>
      </template>
      <template v-if="hostChrome && $slots.actions" #actions><slot name="actions" /></template>
      <slot :mode="mode" :phone="phone" />
      <div v-if="$slots.footer && !phone && !phoneFooter && !flush" class="flare-plugin-screen__actions is-inline"
        :style="{ maxInlineSize: footerMaxWidth === undefined ? undefined : `${footerMaxWidth}px` }">
        <slot name="footer" :phone="false" />
      </div>
      <template v-if="$slots.footer && (phone || (flush && !phoneFooter))" #footer>
        <div class="flare-plugin-screen__actions"><slot name="footer" :phone="phone" /></div>
      </template>
    </FlareScreen>
  </main>
</template>

<style scoped>
.flare-plugin-screen { height: 100%; min-height: 0; overflow-wrap: anywhere; }
/* A phone-width plugin page reads at arm's length: rows and copy one step up, like the host's own lists. */
.flare-plugin-screen[data-pane-mode="singlePane"] {
  --flare-text-body-font-size: var(--flare-size-font-size-xl);
  --flare-text-caption-font-size: var(--flare-size-font-size-md);
}
.flare-plugin-screen__actions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-md);
}
.flare-plugin-screen[data-pane-mode="singlePane"] .flare-plugin-screen__actions > :slotted(*) { flex: 1 1 0; }
.flare-plugin-screen__actions.is-inline { margin: var(--flare-size-spacing-lg) auto 0; padding: 0; justify-content: flex-end; }
.flare-plugin-screen__actions.is-inline:empty { display: none; }
</style>
