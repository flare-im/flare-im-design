<script setup lang="ts" generic="M extends FlareSelectModel = string">
import { ref, computed, nextTick, onMounted, onUpdated, watch } from "vue";
import { NSelect, type SelectProps } from "naive-ui";
import type { FlareSelectOption, FlareSelectOptionGroup, FlareSelectModel, FlareSelectValue, FlareControlSize } from "../../shared/contracts";
import { useFlareConfig } from "../../shared/useFlareConfig";
import { useFlareFormControl } from "../../shared/useFlareFormField";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareIcon from "../general/FlareIcon.vue";

const props = withDefaults(
  defineProps<{
    /** Options, optionally in labelled groups (`{ type: 'group', key, label, children }`). */
    options: ReadonlyArray<FlareSelectOption<FlareSelectValue> | FlareSelectOptionGroup>;
    placeholder?: string;
    /** Trigger id; inside FlareFormField the field's id is used when omitted. */
    id?: string;
    /** Ids of the text describing this control; inside FlareFormField its hint / error when omitted. */
    ariaDescribedby?: string;
    /** Accessible name when no field label names the trigger; wins over `title` and `placeholder`. */
    ariaLabel?: string;
    /** Hover hint on the trigger (the native tooltip). Never the accessible name. */
    tooltip?: string;
    disabled?: boolean;
    /** Falls back to the global config size when omitted. */
    size?: FlareControlSize;
    /** Sheet header title on mobile presentation. */
    title?: string;
    /** Use the kit’s modal surface on desktop. Suitable for sandboxes that disallow runtime styles. */
    overlay?: boolean;
    /** v-model is an array; picking toggles an option and keeps the menu open. */
    multiple?: boolean;
    /** Draw a clear key while something is chosen. */
    clearable?: boolean;
    /** Typing (desktop) or a search field above the options (sheet) narrows them by label. */
    filterable?: boolean;
    /** With `filterable`: a typed text that matches no option can be chosen as a new string value. */
    tag?: boolean;
    /** Options are still arriving: the trigger spins and the menu says so. */
    loading?: boolean;
  }>(),
  { placeholder: "", disabled: false, multiple: false, clearable: false, filterable: false, tag: false, loading: false },
);
const value = defineModel<M>({ default: "" as never });
const emit = defineEmits<{ (e: "change", value: M): void; (e: "clear"): void }>();

const config = useFlareConfig();
const { t } = useFlareI18nOptional();
const control = useFlareFormControl(props);
const rsize = computed(() => props.size ?? config.size.value);
// Under a field label the trigger reads "label, value"; otherwise it names itself.
const valueId = computed(() => (control.value.id ? `${control.value.id}-value` : undefined));
const labelledBy = computed(() => (control.value.labelId && valueId.value ? `${control.value.labelId} ${valueId.value}` : undefined));
const adaptive = useFlareAdaptiveSafe();
// Desktop/tablet → Naive's NSelect, whose menu floats in a body layer so no clipping ancestor
// (filter bar, table, drawer) can hide it; phone (H5) / native app → bottom sheet.
const asSheet = computed(() => adaptive.isH5.value || props.overlay);
const naiveSize = computed(() => ({ sm: "small", md: "medium", lg: "large" } as const)[rsize.value]);

const open = ref(false);
const root = ref<HTMLElement | null>(null);
const query = ref("");
const searchField = ref<HTMLInputElement | null>(null);

type Option = FlareSelectOption<FlareSelectValue>;
const isGroup = (entry: Option | FlareSelectOptionGroup): entry is FlareSelectOptionGroup => (entry as FlareSelectOptionGroup).type === "group";
const flat = computed<Option[]>(() => props.options.flatMap((entry) => (isGroup(entry) ? entry.children : [entry])));
const chosen = computed<FlareSelectValue[]>(() => {
  const v = value.value as FlareSelectModel | undefined;
  if (Array.isArray(v)) return v;
  return v === undefined || v === null || v === "" ? [] : [v];
});
const isChosen = (v: FlareSelectValue) => chosen.value.includes(v);
// A value typed in with `tag` has no option; it reads as itself.
const labelOf = (v: FlareSelectValue) => flat.value.find((o) => o.value === v)?.label ?? String(v);
const display = computed(() => chosen.value.map(labelOf).join(", "));

const needle = computed(() => query.value.trim().toLocaleLowerCase());
const matches = (o: Option) => !needle.value || o.label.toLocaleLowerCase().includes(needle.value);
/** The options on screen, groups kept with only their matching children. */
const sections = computed(() => {
  const out: { key: string; label?: string; options: Option[] }[] = [];
  let loose: Option[] | null = null;
  props.options.forEach((entry, index) => {
    if (isGroup(entry)) {
      loose = null;
      const options = entry.children.filter(matches);
      if (options.length) out.push({ key: `group-${entry.key}`, label: entry.label, options });
    } else if (matches(entry)) {
      if (!loose) {
        loose = [];
        out.push({ key: `loose-${index}`, options: loose });
      }
      loose.push(entry);
    }
  });
  return out;
});
const creatable = computed(() => {
  if (!props.filterable || !props.tag) return "";
  const text = query.value.trim();
  if (!text || flat.value.some((o) => o.label === text || o.value === text) || isChosen(text)) return "";
  return text;
});
const empty = computed(() => !props.loading && !creatable.value && sections.value.length === 0);

function commit(next: FlareSelectValue[] | FlareSelectValue | null): void {
  value.value = next as M;
  emit("change", next as M);
}
function toggle(): void {
  if (props.disabled) return;
  open.value = !open.value;
}
function close(): void {
  open.value = false;
}
watch(open, (isOpen) => {
  if (!isOpen) {
    query.value = "";
    return;
  }
  if (props.filterable) void nextTick(() => searchField.value?.focus());
});
function choose(next: FlareSelectValue): void {
  if (props.multiple) {
    commit(isChosen(next) ? chosen.value.filter((v) => v !== next) : [...chosen.value, next]);
    query.value = "";
    return;
  }
  commit(next);
  open.value = false;
}
function pick(o: Option): void {
  if (o.disabled) return;
  choose(o.value);
}
function clear(): void {
  if (props.disabled) return;
  commit(props.multiple ? [] : typeof value.value === "string" || value.value === undefined ? "" : null);
  emit("clear");
}
// Arrow keys walk the enabled options of the open list; the search field hands over to the first one.
function onListKey(e: KeyboardEvent): void {
  if (e.key !== "ArrowDown" && e.key !== "ArrowUp") return;
  const list = (e.currentTarget as HTMLElement).querySelectorAll<HTMLElement>(".flare-select__option:not(:disabled)");
  if (!list.length) return;
  e.preventDefault();
  const at = [...list].indexOf(document.activeElement as HTMLElement);
  const next = at < 0 ? (e.key === "ArrowDown" ? 0 : list.length - 1) : Math.min(list.length - 1, Math.max(0, at + (e.key === "ArrowDown" ? 1 : -1)));
  list[next].focus();
}
function onTriggerKey(e: KeyboardEvent): void {
  if (e.key !== "ArrowDown" || props.disabled) return;
  e.preventDefault();
  open.value = true;
  void nextTick(() => root.value?.querySelector<HTMLElement>(props.filterable ? ".flare-select__search" : ".flare-select__option:not(:disabled)")?.focus());
}
function onSearchEnter(): void {
  if (creatable.value) choose(creatable.value);
}
// Desktop: NSelect owns the menu, keyboard and filtering; these only map the kit's model and a11y onto it.
const naiveValue = computed(() => (props.multiple ? chosen.value : (chosen.value[0] ?? null)) as SelectProps["value"]);
function onNaiveValue(next: FlareSelectValue | FlareSelectValue[] | null): void {
  commit(next ?? (props.multiple ? [] : typeof value.value === "string" || value.value === undefined ? "" : null));
}
function onNaiveShow(show: boolean): void {
  open.value = show && !props.disabled;
}
const naming = computed(() => ({
  "aria-label": props.ariaLabel || (labelledBy.value ? undefined : props.title || props.placeholder || display.value || undefined),
  "aria-labelledby": props.ariaLabel ? undefined : labelledBy.value,
  "aria-describedby": control.value.describedBy,
  "aria-invalid": control.value.invalid || undefined,
}));
const combobox = computed<Record<string, string | boolean | undefined>>(() => ({
  ...naming.value,
  id: control.value.id,
  role: "combobox",
  "aria-expanded": open.value,
  "aria-haspopup": "listbox",
  "aria-busy": props.loading || undefined,
}));
// NSelect's tab stop is an internal element its props cannot reach (input-props only reach the
// typing field, which is never the tab stop), so the field's id and aria are written onto it here.
const host = ref<HTMLElement | null>(null);
function nameTabStop(): void {
  const stop = host.value?.querySelector<HTMLElement>(".n-base-selection [tabindex]:not(input)");
  if (!stop) return;
  for (const [name, v] of Object.entries(combobox.value)) {
    if (v === undefined || v === false && name !== "aria-expanded") stop.removeAttribute(name);
    else stop.setAttribute(name, String(v));
  }
}
onMounted(nameTabStop);
onUpdated(nameTabStop);
// 用掉 Escape 就要 preventDefault:弹层放在 Drawer / Modal 里时,面的冒泡监听会把这下 Escape
// 当成「返回 / 关闭」。捕获阶段先到这里,面看到 defaultPrevented 就不再处理;不 stopPropagation,
// 别的层(多选工具条)还靠 defaultPrevented 判断,NSelect 自己收到也只是再关一次。
function onNaiveKey(e: KeyboardEvent): void {
  if (e.key === "Escape" && open.value) {
    e.preventDefault();
    close();
  }
}
</script>

<template>
  <div v-if="!asSheet" ref="host" class="flare-select" :class="`flare-select--${rsize}`" :title="tooltip" @keydown.capture="onNaiveKey">
    <NSelect
      :value="naiveValue"
      :options="(options as SelectProps['options'])"
      :size="naiveSize"
      :placeholder="placeholder"
      :disabled="disabled"
      :multiple="multiple"
      :clearable="clearable"
      :filterable="filterable"
      :tag="filterable && tag"
      :loading="loading"
      :show="open"
      :virtual-scroll="false"
      :input-props="naming"
      @update:show="onNaiveShow"
      @update:value="onNaiveValue"
      @clear="emit('clear')"
    />
    <span v-if="valueId" :id="valueId" hidden>{{ display }}</span>
  </div>
  <div v-else ref="root" class="flare-select" :class="[`flare-select--${rsize}`, { 'is-open': open, 'is-disabled': disabled, 'is-clearable': clearable && chosen.length > 0 && !disabled, 'is-overlay': overlay }]">
    <button
      type="button"
      class="flare-select__trigger"
      :id="control.id"
      :disabled="disabled"
      :title="tooltip"
      :aria-label="ariaLabel || (labelledBy ? undefined : title || placeholder || display || undefined)"
      :aria-labelledby="ariaLabel ? undefined : labelledBy"
      :aria-describedby="control.describedBy"
      :aria-invalid="control.invalid || undefined"
      :aria-expanded="open"
      :aria-busy="loading || undefined"
      aria-haspopup="listbox"
      @click.stop="toggle"
      @keydown="onTriggerKey"
    >
      <span :id="valueId" class="flare-select__value" :class="{ 'is-placeholder': !chosen.length }">{{ chosen.length ? display : placeholder }}</span>
      <span v-if="loading" class="flare-select__spinner" aria-hidden="true" />
      <FlareIcon v-else name="chevron-down" size="sm" class="flare-select__chevron" />
    </button>
    <button
      v-if="clearable && chosen.length > 0 && !disabled"
      type="button"
      class="flare-select__clear"
      :aria-label="t('select.clear')"
      @click.stop="clear"
    ><FlareIcon name="close" :size="14" /></button>

    <FlareBottomSheet :open="open" :title="title || placeholder || undefined" @close="close">
        <div class="flare-select__body is-sheet" @keydown="onListKey">
          <input
            v-if="filterable"
            ref="searchField"
            v-model="query"
            class="flare-select__search"
            type="search"
            :placeholder="t('select.search')"
            :aria-label="t('select.search')"
            @keydown.enter.prevent="onSearchEnter"
          />
          <div class="flare-select__list" role="listbox" :aria-multiselectable="multiple || undefined" :aria-busy="loading || undefined">
            <button v-if="creatable" type="button" class="flare-select__option is-create is-sheet" role="option" :aria-selected="false" @click="choose(creatable)">
              <span>{{ t("select.create", { value: creatable }) }}</span>
            </button>
            <div v-for="section in sections" :key="section.key" :role="section.label ? 'group' : undefined" :aria-labelledby="section.label ? `${control.id ?? 'flare-select'}-${section.key}` : undefined">
              <div v-if="section.label" :id="`${control.id ?? 'flare-select'}-${section.key}`" class="flare-select__group">{{ section.label }}</div>
              <button
                v-for="o in section.options"
                :key="String(o.value)"
                type="button"
                class="flare-select__option"
                :class="['is-sheet', { 'is-selected': isChosen(o.value), 'is-disabled': o.disabled }]"
                role="option"
                :aria-selected="isChosen(o.value)"
                :disabled="o.disabled"
                @click="pick(o)"
              >
                <span>{{ o.label }}</span>
                <FlareIcon v-if="isChosen(o.value)" name="check" />
              </button>
            </div>
            <p v-if="loading" class="flare-select__note" role="status">{{ t("select.loading") }}</p>
            <p v-else-if="empty" class="flare-select__note">{{ t("select.empty") }}</p>
          </div>
        </div>
    </FlareBottomSheet>
  </div>
</template>

<style scoped>
.flare-select { position: relative; display: inline-block; min-width: min(var(--flare-size-component-select-field-min-width), 100%); max-width: 100%; }
.flare-select__trigger {
  box-sizing: border-box;
  min-width: 0;
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  cursor: pointer;
  transition: border-color var(--flare-transition-fast), box-shadow var(--flare-transition-fast);
}
.flare-select--sm .flare-select__trigger { height: 32px; padding: 0 var(--flare-size-spacing-2sm); font-size: 13px; }
.flare-select--md .flare-select__trigger { height: 40px; padding: 0 12px; font-size: 14px; }
.flare-select--lg .flare-select__trigger { height: 48px; padding: 0 var(--flare-size-spacing-2md); font-size: 15px; }
/* Room for the clear key, which sits over the trigger's end beside the chevron. */
.flare-select.is-clearable .flare-select__trigger { padding-inline-end: calc(var(--flare-size-icon-size-md) * 2 + var(--flare-size-spacing-sm)); }
/* §12.22: open or focused, a 1px border.selected border (the compliant layer) under the focus-ring halo, as Input. */
.flare-select.is-open .flare-select__trigger,
.flare-select__trigger:focus-visible {
  outline: none;
  border-color: var(--flare-color-border-selected);
  box-shadow: 0 0 0 3px var(--flare-color-focus-ring);
}
.flare-select.is-disabled { opacity: 0.55; }
.flare-select.is-disabled .flare-select__trigger { cursor: not-allowed; }
.flare-select__value { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-select.is-overlay .flare-select__trigger { height: auto; min-height: var(--flare-size-layout-control-height-md); padding-block: var(--flare-size-spacing-xs); }
.flare-select--lg.is-overlay .flare-select__trigger { min-height: var(--flare-size-layout-control-height-lg); }
.flare-select.is-overlay .flare-select__value { white-space: normal; overflow-wrap: anywhere; text-align: start; }
.flare-select__value.is-placeholder { color: var(--flare-color-text-tertiary); }
.flare-select__chevron { color: var(--flare-color-text-tertiary); flex: 0 0 auto; transition: transform var(--flare-transition-fast); }
.flare-select.is-open .flare-select__chevron { transform: rotate(180deg); }
.flare-select__spinner {
  flex: none;
  width: 14px;
  height: 14px;
  border-radius: 50%;
  border: 2px solid var(--flare-color-text-tertiary);
  border-top-color: transparent;
  animation: flare-select-spin var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-select-spin { to { transform: rotate(360deg); } }
.flare-select__clear {
  position: absolute;
  top: 50%;
  inset-inline-end: calc(var(--flare-size-icon-size-md) + var(--flare-size-spacing-sm));
  transform: translateY(-50%);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 0;
  min-height: 0;
  padding: var(--flare-size-spacing-3xs);
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  background: none;
  color: var(--flare-color-text-tertiary);
  cursor: pointer;
}
.flare-select__clear::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
}
.flare-select__clear:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 1px; }

.flare-select__body.is-sheet { padding: 0 4px 4px; overflow-y: auto; -webkit-overflow-scrolling: touch; }
.flare-select__search {
  box-sizing: border-box;
  width: 100%;
  margin-bottom: 4px;
  padding: 6px var(--flare-size-spacing-2sm);
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  font: inherit;
  font-size: 14px;
}
.flare-select__search:focus-visible { outline: none; border-color: var(--flare-color-border-selected); box-shadow: 0 0 0 2px var(--flare-color-focus-ring); }
.flare-select__group {
  padding: 6px var(--flare-size-spacing-2sm) 2px;
  font-size: var(--flare-text-caption-font-size);
  font-weight: var(--flare-size-font-weight-medium);
  color: var(--flare-color-text-tertiary);
}
.flare-select__note { margin: 0; padding: 8px var(--flare-size-spacing-2sm); font-size: 13px; color: var(--flare-color-text-tertiary); }

.flare-select__option {
  box-sizing: border-box;
  min-width: 0;
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  border: none;
  background: transparent;
  text-align: left;
  font: inherit;
  padding: 8px var(--flare-size-spacing-2sm);
  border-radius: var(--flare-size-radius-md);
  font-size: 14px;
  color: var(--flare-color-text-primary);
  cursor: pointer;
}
.flare-select__option:hover:not(.is-disabled),
.flare-select__option:focus-visible:not(.is-disabled) { background: var(--flare-color-bg-secondary); }
.flare-select__option:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-select__option > span { min-width: 0; overflow-wrap: anywhere; }
.flare-select__option.is-selected { color: var(--flare-color-primary-text); font-weight: 500; }
.flare-select__option.is-create { color: var(--flare-color-primary-text); }
.flare-select__option.is-disabled { opacity: 0.45; cursor: not-allowed; }

.flare-select__option.is-sheet {
  gap: var(--flare-size-spacing-2sm);
  min-height: 52px;
  padding: 0 16px;
  border-radius: var(--flare-size-radius-lg);
  font-size: 16px;
}
.flare-select__option.is-sheet:active:not(.is-disabled) { background: var(--flare-color-bg-secondary); }
.flare-select__option.is-sheet.is-selected { font-weight: 600; }
@media (prefers-reduced-motion: reduce) {
  .flare-select__spinner { animation: none; }
}
</style>
