<script setup lang="ts">
import { computed, getCurrentInstance, inject, onBeforeUnmount, onMounted, ref } from "vue";
import { flareSearchFilters } from "../../shared/search-filters";
import FlareIcon from "./FlareIcon.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
const props = withDefaults(
  defineProps<{
    modelValue?: string;
    placeholder?: string;
    loading?: boolean;
    autofocus?: boolean;
    dismissesKeyboardOnOutsideTap?: boolean;
    /** Entry mode: the same bar without a text field (no caret, no clear). With an `activate` listener it is one button that opens search; without one it only displays. */
    readOnly?: boolean;
    /**
     * Milliseconds of quiet before `search` fires with the settled query (FR-098): every app was
     * writing this timer itself. 0 fires on every keystroke. Clearing, submitting or unmounting
     * cancels whatever is pending, so a search never runs for words nobody is looking at any more.
     */
    debounce?: number;
    /** Local filters retain the last confirmed text while an IME replaces a word. */
    committedOnly?: boolean;
    /**
     * `filled`(默认)是自带浅色圆角底的那颗药丸 —— 浮在内容之上的搜索用它。
     * `quiet` 不画底、不画圆角:一条常驻在列表顶上的搜索,用药丸时会和它下面的筛选、
     * 再下面的列表叠成三层各自为政的面;安静版让整屏读起来是一块。
     * 放弃的只有那块底色,放大镜、占位文字、44px 触达区和按下反馈都还在。
     * 与 FlareFilterTabs 的 `appearance` 同一套词(filled / quiet):两边问的是同一个问题 ——
     * 这个控件自己画不画一块面。
     * `palette` 是桌面搜索面板的输入行:没有底和边,主色放大镜、17px 字,离开键是行内的「Esc」。
     */
    appearance?: "filled" | "quiet" | "palette";
    /** Compact list search; touch devices retain the minimum touch target. */
    density?: "normal" | "compact";
    /** An open suggestions list navigated from this field, without moving focus off the query. */
    listbox?: { id: string; activeId?: string; onKeydown: (event: KeyboardEvent) => void };
  }>(),
  { modelValue: "", loading: false, autofocus: false, readOnly: false, debounce: 300, appearance: "filled", density: "normal" },
);
const { t } = useFlareI18n();
const strings = computed(() => ({
  placeholder: props.placeholder ?? t("common.search"),
  clear: t("searchBar.clear"),
  cancel: t("searchBar.cancel"),
  entry: props.placeholder || t("common.search"),
}));
const emit = defineEmits<{
  (e: "update:modelValue", v: string): void;
  /** A composition invalidates remote results before the first input event. */
  (e: "composing"): void;
  (e: "submit"): void;
  (e: "clear"): void;
  (e: "activate"): void;
  /** The typing settled (or the person pressed Return): search for this. */
  (e: "search", query: string): void;
  /** The person left search: a host closes its panel and drops what is in flight. */
  (e: "cancel"): void;
}>();
const instance = getCurrentInstance();
const canActivate = computed(() => Boolean(instance?.vnode.props?.onActivate));
/** The bar searches only for a host that listens; otherwise it is a plain field. */
const searches = computed(() => Boolean(instance?.vnode.props?.onSearch));
/** The cancel key exists only where leaving search means something to the host. */
const canCancel = computed(() => Boolean(instance?.vnode.props?.onCancel));
const palette = computed(() => props.appearance === "palette");
// The autofocus attribute is ignored for fields inserted after the page loaded (a panel that opens
// later), so focus it when it mounts.
const input = ref<HTMLInputElement | null>(null);
const searchRow = ref<HTMLElement | null>(null);
const filters = inject(flareSearchFilters, null);
function onOutsideTap(event: MouseEvent): void {
  if (filters?.value && event.composedPath().includes(filters.value)) return;
  const field = input.value;
  if (props.dismissesKeyboardOnOutsideTap && field && document.activeElement === field &&
      searchRow.value && !event.composedPath().includes(searchRow.value)) field.blur();
}
onMounted(() => {
  if (props.autofocus && !props.readOnly) input.value?.focus({ preventScroll: true });
  document.addEventListener("click", onOutsideTap, true);
});
/** Put the caret back in the field (a host that just acted on something outside it). Nothing to focus in entry mode. */
function focus(): void { input.value?.focus({ preventScroll: true }); }
defineExpose({ focus });
// One timer, owned here: the bar is the only thing that knows when the typing settled.
let pending: ReturnType<typeof setTimeout> | null = null;
function cancelPending(): void {
  if (pending === null) return;
  clearTimeout(pending);
  pending = null;
}
function scheduleSearch(query: string): void {
  cancelPending();
  if (!searches.value) return;
  if (props.debounce <= 0) { emit("search", query); return; }
  pending = setTimeout(() => { pending = null; emit("search", query); }, props.debounce);
}
onBeforeUnmount(() => {
  cancelPending();
  document.removeEventListener("click", onOutsideTap, true);
});

// An IME's half-typed text is not a query: pinyin that has not become characters yet would be searched
// for after the pause. The model still follows every keystroke; the search waits for the composition.
// Engines disagree on the order: Chrome sends the last `input` (still composing) and then
// `compositionend`; Safari and Firefox send `compositionend` and then one more `input` with the same
// text. That trailing input is the same commit, not a second one.
let committed: string | null = null;
let composing = false;
function startComposition() {
  composing = true;
  committed = null;
  cancelPending();
  emit("composing");
}
function onInput(e: Event) {
  const value = (e.target as HTMLInputElement).value;
  if (composing || (e as InputEvent).isComposing) {
    if (!props.committedOnly) emit("update:modelValue", value);
    cancelPending();
    return;
  }
  emit("update:modelValue", value);
  if (committed === value) { committed = null; return; }
  committed = null;
  scheduleSearch(value);
}
function onCompositionEnd(e: CompositionEvent) {
  committed = (e.target as HTMLInputElement).value;
  composing = false;
  if (props.modelValue !== committed) emit("update:modelValue", committed);
  scheduleSearch(committed);
}
function clear() {
  cancelPending();
  emit("update:modelValue", "");
  emit("clear");
  if (searches.value) emit("search", "");
}
function submit(event: KeyboardEvent) {
  if (composing || event.isComposing || event.keyCode === 229) return;
  // Return means now: whatever was waiting for the typing to settle happens at once.
  cancelPending();
  if (props.dismissesKeyboardOnOutsideTap) input.value?.blur();
  emit("submit");
  if (searches.value) emit("search", props.modelValue);
}
function cancel() {
  cancelPending();
  emit("cancel");
}
</script>

<template>
  <component
    :is="canActivate ? 'button' : 'div'"
    v-if="readOnly"
    :type="canActivate ? 'button' : undefined"
    class="flare-search is-entry"
    :class="{ 'is-interactive': canActivate, 'is-quiet': appearance === 'quiet', 'is-compact': density === 'compact' }"
    :aria-label="canActivate ? strings.entry : undefined"
    @click="canActivate && emit('activate')"
  >
    <span class="flare-search__ico" aria-hidden="true"><FlareIcon name="search" :size="16" /></span>
    <span class="flare-search__text" :class="{ 'is-placeholder': !modelValue }">{{ modelValue || strings.entry }}</span>
  </component>
  <div v-else ref="searchRow" class="flare-search-row" :class="{ 'has-cancel': canCancel && !palette }">
  <div class="flare-search" :class="{ 'is-quiet': appearance === 'quiet', 'is-palette': palette, 'is-compact': density === 'compact' }">
    <span class="flare-search__ico" aria-hidden="true"><FlareIcon name="search" :size="palette ? 20 : 18" /></span>
    <input
      ref="input"
      type="search"
      class="flare-search__input"
      :role="listbox ? 'combobox' : undefined"
      :aria-expanded="listbox ? true : undefined"
      :aria-autocomplete="listbox ? 'list' : undefined"
      :aria-controls="listbox?.id"
      :aria-activedescendant="listbox?.activeId"
      :value="modelValue"
      :placeholder="strings.placeholder"
      :aria-label="strings.placeholder"
      :autofocus="autofocus"
      spellcheck="false"
      autocorrect="off"
      autocapitalize="off"
      @input="onInput"
      @compositionstart="startComposition"
      @compositionend="onCompositionEnd"
      @keydown="listbox?.onKeydown($event)"
      @keydown.enter.prevent="submit"
    />
    <span v-if="loading" class="flare-search__spin" role="status" :aria-label="t('common.loading')" />
    <button v-else-if="modelValue" type="button" class="flare-search__clear" :aria-label="strings.clear" @click="clear">
      <FlareIcon name="close" size="sm" aria-hidden="true" />
    </button>
    <!-- The palette's way out is the key that also closes it. -->
    <button v-if="canCancel && palette" type="button" class="flare-search__esc" :aria-label="strings.cancel" @click="cancel">Esc</button>
  </div>
  <!-- Leaving search is its own key, beside the field, where a phone keyboard cannot hide it. -->
  <button v-if="canCancel && !palette" type="button" class="flare-search__cancel" @click="cancel">{{ strings.cancel }}</button>
  </div>
</template>

<style scoped>
.flare-search-row { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
.flare-search-row.has-cancel .flare-search { flex: 1; min-width: 0; }
.flare-search__cancel {
  flex: none;
  min-height: var(--flare-size-layout-touch-target-min, 44px);
  padding: 0 var(--flare-size-spacing-sm);
  border: 0;
  background: none;
  color: var(--flare-color-primary-text);
  font: inherit;
  font-size: var(--flare-size-font-size-lg);
  cursor: pointer;
}
.flare-search {
  --flare-search-control-height: var(--flare-size-layout-touch-target-min);
  box-sizing: border-box;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  width: 100%;
  min-height: var(--flare-search-control-height);
  padding: 0 var(--flare-size-spacing-md);
  border: 1px solid transparent;
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-tertiary);
}
/* The entry is a lighter strip than the field it opens: 40 high (35 compact), the placeholder at the field's 15px. */
.flare-search.is-entry {
  --flare-search-control-height: 40px;
  gap: var(--flare-size-spacing-2xs);
}
.flare-search.is-entry.is-compact { --flare-search-control-height: 35px; }
.flare-search.is-entry.is-compact .flare-search__text { font-size: var(--flare-size-font-size-lg); }
.flare-search.is-compact {
  --flare-search-control-height: var(--flare-size-layout-control-height-md);
}
@media (pointer: coarse) {
  .flare-search.is-compact {
    --flare-search-control-height: var(--flare-size-layout-touch-target-min);
  }
}
/* 聚焦时把这块面本身的边描出来,不再在它外面再套一圈 2px 的光环 —— 一条整宽的搜索框
   被「1px 实色描边 + 2px 外发光」框住时,屏幕上最重的东西变成了那个框而不是里面的字。
   与 FlareMentionPicker 的处理同一套:文本域的焦点由它自己的边表达,光标本身也是指示。 */
.flare-search:not(.is-entry):focus-within {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
  box-shadow: none;
}
/* Entry button: a button focus ring, not the look of a focused text field. */
.flare-search.is-interactive {
  font: inherit;
  text-align: start;
  cursor: pointer;
  transition: background var(--flare-transition-fast);
}
.flare-search.is-interactive:hover { background: var(--flare-color-bg-hover); }
/* quiet:去掉那块浅色底和圆角,其余一律不动 —— 放大镜、占位文字、44px 触达区、按下反馈都在,
   所以它仍然一眼看得出是个可以点的搜索。 */
.flare-search.is-quiet {
  /* The magnifier lines up with the avatars of the rows it searches. */
  padding-inline: var(--flare-size-spacing-2md);
  border-color: transparent;
  border-radius: 0;
  background: transparent;
}
/* palette:搜索面板的输入行。聚焦只在下沿画一道淡主色线,面板本身就是框。 */
.flare-search.is-palette {
  --flare-search-control-height: 32px;
  gap: var(--flare-size-spacing-2sm);
  padding: 9px 14px 5px 20px;
  border: 0;
  border-radius: 0;
  background: transparent;
}
.flare-search.is-palette:focus-within {
  outline: none;
  box-shadow: inset 0 -1px color-mix(in srgb, var(--flare-color-primary) 18%, transparent);
}
.flare-search.is-palette .flare-search__ico { color: var(--flare-color-primary-text); }
.flare-search.is-palette .flare-search__input { padding: 6px 0; font-size: 17px; }
.flare-search.is-palette .flare-search__clear { width: 30px; height: 32px; margin: 0; }
.flare-search__esc {
  flex: none;
  min-width: 30px;
  min-height: 32px;
  padding: 0 var(--flare-size-spacing-2xs);
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  background: none;
  color: var(--flare-color-text-tertiary);
  font: inherit;
  font-size: var(--flare-size-font-size-sm);
  font-weight: 500;
  cursor: pointer;
}
.flare-search__esc:hover { background: var(--flare-color-bg-hover); }
.flare-search__esc:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-search.is-interactive:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-search__ico { display: inline-flex; color: var(--flare-color-text-tertiary); }
.flare-search__input {
  flex: 1;
  min-width: 0;
  width: 100%;
  border: none;
  outline: none;
  background: none;
  font: inherit;
  font-size: var(--flare-size-font-size-xl);
  color: var(--flare-color-text-primary);
}
.flare-search__input::-webkit-search-cancel-button { display: none; }
/* Same box as the native search input (1px 2px) so both modes line up. */
.flare-search__text {
  flex: 1;
  min-width: 0;
  padding: 1px 2px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: var(--flare-size-font-size-xl);
  color: var(--flare-color-text-primary);
}
.flare-search__text.is-placeholder { color: var(--flare-color-text-secondary); }
.flare-search__clear {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: var(--flare-search-control-height);
  height: var(--flare-search-control-height);
  margin-block: -1px;
  margin-right: calc(-1 * var(--flare-size-spacing-md));
  padding: 0;
  border: 0;
  color: var(--flare-color-text-tertiary);
  background: transparent;
  cursor: pointer;
}
.flare-search__clear:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -4px; border-radius: var(--flare-size-radius-md); }
.flare-search__spin {
  width: 14px; height: 14px; border-radius: 50%;
  border: 2px solid var(--flare-color-border-primary);
  border-top-color: var(--flare-color-text-tertiary);
  animation: flare-spin var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-spin { to { transform: rotate(360deg); } }
@media (prefers-reduced-motion: reduce) {
  .flare-search__spin { animation: none; }
  .flare-search.is-interactive { transition: none; }
}
</style>
