<script setup lang="ts" generic="V extends FlareDatePickerValue = string">
import { ref, computed, onBeforeUnmount } from "vue";
import { NIcon, NPopover } from "naive-ui";
import { CalendarOutline } from "../../shared/icon-glyphs";
import type { FlareControlSize } from "../../shared/contracts";
import { useFlareConfig } from "../../shared/useFlareConfig";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { useFlareAnchoredPanel } from "../../shared/useAnchoredPanel";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import FlareCalendarBody from "./FlareCalendarBody.vue";
import FlareTimeChoice from "./FlareTimeChoice.vue";
import FlareIcon from "../general/FlareIcon.vue";
import {
  dayOf,
  dayStart,
  displayParts,
  formatParts,
  rangeOf,
  type FlareDateParts,
  type FlareDatePickerMode,
  type FlareDatePickerValue,
  type FlareDatePickerValueType,
} from "./date-picker-value";

const props = withDefaults(
  defineProps<{
    placeholder?: string;
    disabled?: boolean;
    /** Falls back to the global config size when omitted. */
    size?: FlareControlSize;
    /** Earliest selectable date "YYYY-MM-DD". */
    min?: string;
    /** Latest selectable date "YYYY-MM-DD". */
    max?: string;
    /** Sheet header title on mobile (defaults to placeholder). */
    title?: string;
    /** `datetime` asks for a time after the day. */
    mode?: FlareDatePickerMode;
    /** v-model is a `[start, end]` pair; the second day picked ends the range. */
    range?: boolean;
    /** `string`: "YYYY-MM-DD" (or "YYYY-MM-DD HH:mm" in datetime mode). `timestamp`: milliseconds, empty is null. */
    valueType?: FlareDatePickerValueType;
    /** Host rule for days that cannot be chosen, given the day's local midnight in ms. */
    isDateDisabled?: (date: number) => boolean;
    /** Minute granularity of the time step in datetime mode. */
    minuteStep?: number;
    /** Draw a clear key while a value is chosen; clearing sets v-model to null in every mode. */
    clearable?: boolean;
    /** Draw the kit sheet (a kit modal on desktop) instead of Naive's popover: for a sandbox that disallows runtime styles. */
    overlay?: boolean;
  }>(),
  { placeholder: "", disabled: false, mode: "date", range: false, valueType: "string", minuteStep: 5, clearable: false, overlay: false },
);
/** v-model: see `valueType` and `range`. */
const value = defineModel<V>({ default: "" as never });
const emit = defineEmits<{ (e: "change", value: V): void; (e: "clear"): void }>();

const config = useFlareConfig();
const { t } = useFlareI18nOptional();
const rsize = computed(() => props.size ?? config.size.value);
// The words around the calendar decide its language: a plugin page mounts the i18n provider, not FlareUiProvider.
const locale = useFlareLocaleOptional();
const adaptive = useFlareAdaptiveSafe();
const asSheet = computed(() => adaptive.isH5.value || props.overlay);

const now = new Date();
const todayStr = dayOf(now);

const open = ref(false);
const root = ref<HTMLElement | null>(null);
const pop = ref<HTMLElement | null>(null);
const panel = useFlareAnchoredPanel(pop, () => open.value && !asSheet.value, () => root.value?.querySelector<HTMLElement>(".flare-dp__trigger"), [
  ".flare-cal__day.is-selected:not(:disabled)",
  ".flare-cal__day.is-today:not(:disabled)",
  ".flare-tp__cell.is-selected",
]);
const viewY = ref(now.getFullYear());
const viewM = ref(now.getMonth());

// The steps of one choice: the day (or the two days of a range), then their times in datetime mode.
type Stage = "start" | "end" | "startTime" | "endTime";
const stage = ref<Stage>("start");
const draft = ref<(FlareDateParts | null)[]>([null, null]);

const current = computed(() => rangeOf(value.value, props.range));
const display = computed(() => {
  const [start, end] = current.value;
  if (!props.range) return displayParts(start, props.mode);
  return start && end ? t("datePicker.range", { start: displayParts(start, props.mode), end: displayParts(end, props.mode) }) : "";
});
const stepLabel = computed(() => {
  if (stage.value === "startTime") return props.range ? t("datePicker.startTime") : t("datePicker.time");
  if (stage.value === "endTime") return t("datePicker.endTime");
  if (!props.range) return "";
  return stage.value === "end" ? t("datePicker.endDate") : t("datePicker.startDate");
});
const dayRule = computed(() => (props.isDateDisabled ? (day: string) => props.isDateDisabled!(dayStart(day)) : undefined));
const timing = computed(() => stage.value === "startTime" || stage.value === "endTime");
const timeValue = computed(() => draft.value[stage.value === "endTime" ? 1 : 0]?.time ?? "00:00");

function show(): void {
  if (props.disabled) return;
  draft.value = current.value.map((parts) => (parts ? { ...parts } : null));
  stage.value = "start";
  const d = draft.value[0] ? new Date(`${draft.value[0].day}T00:00:00`) : now;
  if (!Number.isNaN(d.getTime())) {
    viewY.value = d.getFullYear();
    viewM.value = d.getMonth();
  }
  open.value = true;
}
function close(): void {
  panel.returnFocus();
  open.value = false;
}
function nav(delta: number): void {
  const m = viewM.value + delta;
  viewY.value += Math.floor(m / 12);
  viewM.value = ((m % 12) + 12) % 12;
}
function commit(): void {
  const ends = draft.value.map((parts) => (parts ? formatParts(parts, props.mode, props.valueType) : null));
  const next = props.range ? [ends[0], ends[1]] : ends[0] ?? (props.valueType === "timestamp" ? null : "");
  value.value = next as V;
  emit("change", next as V);
  close();
}
// Empty is null whatever the mode: a cleared range is null, never [null, null]. "" still reads as empty.
function clear(): void {
  if (props.disabled) return;
  value.value = null as V;
  emit("change", null as V);
  emit("clear");
}
function pick(day: string): void {
  if (stage.value === "end") {
    const start = draft.value[0]!;
    // Picking a day before the start turns the range around rather than refusing it.
    draft.value = day < start.day ? [{ day, time: draft.value[1]?.time ?? "00:00" }, { ...start }] : [start, { day, time: draft.value[1]?.time ?? "00:00" }];
    if (props.mode === "datetime") stage.value = "startTime";
    else commit();
    return;
  }
  draft.value = [{ day, time: draft.value[0]?.time ?? "00:00" }, props.range ? null : draft.value[1]];
  if (props.range) stage.value = "end";
  else if (props.mode === "datetime") stage.value = "startTime";
  else commit();
}
function pickTime(time: string): void {
  const index = stage.value === "endTime" ? 1 : 0;
  const parts = draft.value[index];
  if (parts) draft.value[index] = { ...parts, time };
  if (stage.value === "startTime" && props.range) stage.value = "endTime";
  else commit();
}
function goToday(): void {
  viewY.value = now.getFullYear();
  viewM.value = now.getMonth();
  pick(todayStr);
}
// Outside-click (capture phase) + Escape for the desktop popover only.
function onDocPointer(e: MouseEvent): void {
  if (asSheet.value || !open.value) return;
  const target = e.target as Node;
  // The panel is drawn outside the root (teleported), so a click in it is not outside.
  if (root.value && !root.value.contains(target) && !pop.value?.contains(target)) open.value = false;
}
// 用掉 Escape 就要 preventDefault:下面可能还有一层上下文层(多选工具条)在听同一下键。
// 键盘监听挂在捕获阶段:弹层放在 Drawer / Modal 里时,面的冒泡监听比这里先注册,
// 冒泡阶段它会先把这下 Escape 当成「返回 / 关闭」。捕获阶段先到这里,面看到
// defaultPrevented 就不再处理。不 stopPropagation —— 别的层还靠 defaultPrevented 判断。
function onDocKey(e: KeyboardEvent): void {
  if (e.key === "Escape" && !asSheet.value && open.value) {
    e.preventDefault();
    panel.returnFocus();
    open.value = false;
  }
}
if (typeof document !== "undefined") {
  document.addEventListener("click", onDocPointer, true);
  document.addEventListener("keydown", onDocKey, true);
}
onBeforeUnmount(() => {
  if (typeof document !== "undefined") {
    document.removeEventListener("click", onDocPointer, true);
    document.removeEventListener("keydown", onDocKey, true);
  }
});
</script>

<template>
  <div ref="root" class="flare-dp" :class="[`flare-dp--${rsize}`, { 'is-open': open, 'is-disabled': disabled, 'is-range': range, 'is-clearable': clearable && Boolean(display) && !disabled }]">
    <!-- Desktop: an anchored popover. Naive draws it outside any dialog's overflow and flips it
         above the trigger when there is no room below. -->
    <NPopover :show="open && !asSheet" trigger="manual" raw :show-arrow="false" placement="bottom-start" :animated="!panel.reduceMotion.value" :style="{ boxShadow: 'none' }">
      <template #trigger>
        <button type="button" class="flare-dp__trigger" :aria-label="title ? `${title} ${display || placeholder}` : undefined" :aria-expanded="open" :disabled="disabled" @click.stop="show">
          <n-icon aria-hidden="true" :size="16" :component="CalendarOutline" class="flare-dp__icon" />
          <span class="flare-dp__value" :class="{ 'is-placeholder': !display }">{{ display || placeholder }}</span>
        </button>
      </template>
      <div ref="pop" class="flare-dp__pop" @click.stop @keydown="panel.onKeydown">
        <p v-if="stepLabel" class="flare-dp__step" aria-live="polite">{{ stepLabel }}</p>
        <FlareTimeChoice v-if="timing" :key="stage" :value="timeValue" :minute-step="minuteStep" @confirm="pickTime" @cancel="close" />
        <FlareCalendarBody
          v-else
          :year="viewY" :month="viewM" :selected="draft[0]?.day ?? ''" :range-end="range ? draft[1]?.day : undefined" :today="todayStr"
          :min="min" :max="max" :is-date-disabled="dayRule" :locale="locale"
          @pick="pick" @nav="nav" @today="goToday" @cancel="close"
        />
      </div>
    </NPopover>
    <button v-if="clearable && display && !disabled" type="button" class="flare-dp__clear" :aria-label="t('common.clear')" @click.stop="clear">
      <FlareIcon name="close" :size="14" />
    </button>

    <!-- Phone / native app: bottom sheet -->
    <!-- 320 wide on desktop: square day cells in the default 480 box grow taller than a plugin dialog. -->
    <FlareBottomSheet v-if="asSheet" :open="open" :title="title || placeholder || undefined" max-height="80vh" dialog-width="320px" @close="close">
      <div class="flare-dp__sheet">
        <p v-if="stepLabel" class="flare-dp__step" aria-live="polite">{{ stepLabel }}</p>
        <FlareTimeChoice v-if="open && timing" :key="stage" sheet :value="timeValue" :minute-step="minuteStep" @confirm="pickTime" @cancel="close" />
        <FlareCalendarBody
          v-else
          :year="viewY" :month="viewM" :selected="draft[0]?.day ?? ''" :range-end="range ? draft[1]?.day : undefined" :today="todayStr"
          :min="min" :max="max" :is-date-disabled="dayRule" :locale="locale"
          @pick="pick" @nav="nav" @today="goToday" @cancel="close"
        />
      </div>
    </FlareBottomSheet>
  </div>
</template>

<style scoped>
.flare-dp { position: relative; display: inline-block; min-width: var(--flare-size-component-date-field-min-width); }
.flare-dp.is-range { min-width: 240px; }
.flare-dp__trigger {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 8px;
  border: 1px solid var(--flare-color-border-primary);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-primary);
  cursor: pointer;
  transition: border-color var(--flare-transition-fast), box-shadow var(--flare-transition-fast);
}
.flare-dp--sm .flare-dp__trigger { height: 32px; padding: 0 var(--flare-size-spacing-2sm); font-size: 13px; }
.flare-dp--md .flare-dp__trigger { height: 40px; padding: 0 12px; font-size: 14px; }
.flare-dp--lg .flare-dp__trigger { height: 48px; padding: 0 var(--flare-size-spacing-2md); font-size: 15px; }
.flare-dp.is-open .flare-dp__trigger {
  border-color: var(--flare-color-primary);
  box-shadow: 0 0 0 3px var(--flare-color-focus-ring);
}
.flare-dp.is-disabled { opacity: 0.55; }
.flare-dp.is-disabled .flare-dp__trigger { cursor: not-allowed; }
/* Room for the clear key over the trigger's end. */
.flare-dp.is-clearable .flare-dp__trigger { padding-inline-end: calc(var(--flare-size-icon-size-md) + var(--flare-size-spacing-md)); }
.flare-dp__clear {
  position: absolute;
  top: 50%;
  inset-inline-end: var(--flare-size-spacing-sm);
  transform: translateY(-50%);
  display: inline-flex;
  min-width: 0;
  min-height: 0;
  padding: var(--flare-size-spacing-3xs);
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  background: none;
  color: var(--flare-color-text-tertiary);
  cursor: pointer;
}
/* The drawn key is small; the hit area grows to the touch target, centred on it. */
.flare-dp__clear::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  width: var(--flare-size-layout-touch-target);
  height: var(--flare-size-layout-touch-target);
}
.flare-dp__clear:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 1px; }
.flare-dp__icon { color: var(--flare-color-text-tertiary); flex: 0 0 auto; }
.flare-dp__value { font-variant-numeric: tabular-nums; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-dp__value.is-placeholder { color: var(--flare-color-text-tertiary); }
.flare-dp__step {
  margin: 0;
  padding: var(--flare-size-spacing-2sm) var(--flare-size-spacing-2sm) 0;
  font-size: var(--flare-text-caption-font-size);
  font-weight: var(--flare-size-font-weight-medium);
  color: var(--flare-color-text-secondary);
}

.flare-dp__pop {
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-primary);
  border: 1px solid var(--flare-color-border-primary);
  box-shadow: var(--flare-shadow-lg);
}
.flare-dp__sheet { padding: 2px 6px 6px; }
</style>
