<script setup lang="ts">
import { ref, computed, getCurrentInstance, onMounted, onUnmounted, watch } from "vue";
import FlareIcon from "../general/FlareIcon.vue";
import { ChevronBackOutline } from "../../shared/icon-glyphs";
import { flareLayout } from "../../design-system/theme/layout-tokens";
import { resolvePaneMode, type FlareLayoutChange } from "../../shared/contracts/application";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlareNativeBack } from "../../shared/platform/useFlareNativeBack";
import { dismissTopFlareContextualLayer } from "../../shared/useContextualLayer";
import { useFlareDestinationDepth } from "../../composables/useFlareShell";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";

type Pane = "list" | "chat" | "detail";
const props = withDefaults(
  defineProps<{
    hasDetail?: boolean;
    listWidth?: number;
    detailWidth?: number;
    textScale?: number;
    backLabel?: string;
    activePane?: Pane;
    /**
     * Suppress the phone back-bar. Set this when the chat/detail slot renders its
     * own header with a back control (e.g. FlareChatHeader `back`), so the app
     * shows ONE header instead of a redundant "‹ Back" bar stacked above it.
     */
    hideMobileBar?: boolean;
    /** Keep the hidden compact list mounted, preserving the host list's scroll position. */
    preserveList?: boolean;
  }>(),
  { hasDetail: false, activePane: "list", hideMobileBar: false, listWidth: flareLayout.primaryPaneDefaultWidth, detailWidth: flareLayout.detailPaneDefaultWidth, textScale: 1},
);
const { t } = useFlareI18n();
const { isH5 } = useFlareAdaptiveSafe();
const strings = computed(() => ({
  backLabel: props.backLabel ?? t("responsiveLayout.back"),
}));
const emit = defineEmits<{
  (e: "paneChange", pane: Pane): void;
  /** The panes in use once the layout knows its width, in the same words AppLayout reports: `singlePane` means the chat or detail replaced the list and the host owns the way back. */
  (e: "layoutChange", layout: FlareLayoutChange): void;
}>();

const root = ref<HTMLElement>();
const width = ref<number>();
let observer: ResizeObserver | undefined;
onMounted(() => {
  if (!root.value) return;
  width.value = root.value.clientWidth;
  observer = new ResizeObserver(entries => { width.value = entries[0].contentRect.width; });
  observer.observe(root.value);
});
onUnmounted(() => observer?.disconnect());
// The one pane rule (FR-110): the list beside a usable chat, the detail beside both when it fits too.
const paneMode = computed(() => resolvePaneMode(width.value ?? 0, props.hasDetail, {
  textScale: props.textScale, primaryWidth: props.listWidth, detailWidth: props.detailWidth,
}));
// A detail that is not beside the chat takes a pane's place when the host opens it.
const detailMode = computed(() => paneMode.value === "triplePane" ? "inline" : props.hasDetail ? "route" : "hidden");
const listVisible = computed(() => paneMode.value !== 'singlePane' || props.activePane === 'list');
const detailVisible = computed(() => props.hasDetail && (paneMode.value === 'triplePane' || props.activePane === 'detail'));
const chatVisible = computed(() => paneMode.value === 'triplePane' || (!detailVisible.value && (paneMode.value !== 'singlePane' || props.activePane !== 'list')));
watch([paneMode, detailMode, () => width.value !== undefined], ([mode, detail, measured]) => {
  if (measured) emit("layoutChange", { paneMode: mode, detailMode: detail });
}, { immediate: true });
function goBack(): void {
  // 单栏里返回先退当前 pane 里的上下文层(多选);跨断点 resize 会让这里重新认领平台返回、
  // 压到工具条上面,所以这一问不能省。
  if (dismissTopFlareContextualLayer(root.value ?? null)) return;
  emit('paneChange', props.activePane === 'detail' ? 'chat' : 'list');
}
const instance = getCurrentInstance();
// The platform back does what the phone back-bar does.
useFlareNativeBack(
  () => paneMode.value === 'singlePane' && props.activePane !== 'list' && !props.hideMobileBar && Boolean(instance?.vnode.props?.onPaneChange),
  goBack,
);
// The chat or the detail in the list's place is a page beyond the destination's root.
useFlareDestinationDepth(() => width.value !== undefined && paneMode.value === "singlePane" && props.activePane !== "list");
const columns = computed(() => ({ '--list-width': `${Math.max(0, props.listWidth)}px`, '--detail-width': `${Math.max(0, props.detailWidth)}px` }));
</script>

<template>
  <div ref="root" class="flare-rl" :class="{ 'flare-rl--single': paneMode === 'singlePane' }" :data-pane-mode="paneMode" :style="columns">
      <div v-if="paneMode === 'singlePane' && activePane !== 'list' && !hideMobileBar" key="bar" class="flare-rl__bar">
        <button class="flare-rl__back" type="button" @click="goBack">
          <FlareIcon :glyph="ChevronBackOutline" :size="isH5 ? 'lg' : 'md'" /><span>{{ strings.backLabel }}</span>
        </button>
      </div>
    <div v-if="listVisible || preserveList" v-show="listVisible" key="list" class="flare-rl__list"><slot name="list" /></div>
    <div v-if="chatVisible" key="chat" class="flare-rl__chat"><slot name="chat" /></div>
    <!-- The detail has one stable keyed location. Moving between inline and routed
         layouts changes its dimensions, not its component or its navigation stack. -->
    <div v-if="detailVisible" key="detail" class="flare-rl__detail" :class="{ 'is-route': paneMode !== 'triplePane' }"><slot name="detail" /></div>
  </div>
</template>

<style scoped>
.flare-rl { display: flex; width: 100%; height: 100%; }
.flare-rl--single { flex-direction: column; }
/* The separator is drawn inside the column it bounds, so a column is exactly its width (the pane rule counts no separators). */
.flare-rl__list { width: var(--list-width); flex: none; box-sizing: border-box; border-inline-end: 1px solid var(--flare-color-border-primary); overflow: hidden; }
.flare-rl__chat { flex: 1; min-width: 0; min-height: 0; }
.flare-rl__detail { width: var(--detail-width); flex: none; box-sizing: border-box; border-inline-start: 1px solid var(--flare-color-border-primary); overflow: hidden; }
.flare-rl__detail.is-route { width: auto; flex: 1; min-width: 0; min-height: 0; border: none; }
.flare-rl--single .flare-rl__list { width: 100%; flex: 1; min-height: 0; border: none; }
.flare-rl__bar { border-bottom: 1px solid var(--flare-color-border-primary); }
.flare-rl__back {
  display: inline-flex; align-items: center; gap: 4px;
  min-width: 48px; min-height: 48px; border: none; background: none; padding: var(--flare-size-spacing-2sm) var(--flare-size-spacing-2md);
  color: var(--flare-color-primary-text); font-size: 14px; cursor: pointer;
}
.flare-rl__back:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
</style>
