<script setup lang="ts">
import { useListScrollOffset } from "../../composables/useListScrollOffset";
import { useContactIndex } from "./contact-index";
import { useContactWindow } from "./useContactWindow";
import { computed, getCurrentInstance, nextTick, ref, useId, watch } from "vue";
import { groupDetailMemberRole } from "../../shared/contracts/group-permissions";
import type { MemberRoles } from "./member-role";
import FlareContactItem from "./FlareContactItem.vue";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareEmptyState from "../general/FlareEmptyState.vue";
import FlareSectionTitle from "../layout/FlareSectionTitle.vue";
import type { FlareContact, FlareGroupSummary } from "../../shared/contracts";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { flareMeAppCopy } from "../../utils/meMenu";
import { compareContactIndexLetters, compareContactNames, contactIndexLetter, contactIndexVisibleLetters } from "../../utils/contactIndex";

const props = withDefaults(
  defineProps<{
    items: readonly FlareContact[];
    indexed?: boolean;
    /** A roster keeps its supplied order instead of grouping by initial. */
    roles?: MemberRoles;
    loading?: boolean;
    /** Picker mode: every row carries a checkbox and a tap emits `toggleSelect` instead of `select`. */
    selectable?: boolean;
    /** Ids of the checked rows in picker mode. */
    selectedIds?: readonly string[];
    /** Selected identities across all filtered pages, for removable selection chips. selectedIds stays authoritative. */
    selectedItems?: readonly FlareContact[];
    /** 右边那一栏正在显示的那个人。两栏布局下左列要看得出对应关系（同会话列表的 activeId）。 */
    activeId?: string;
    /** Joined groups matching the host's search, listed under the friends with a 群聊 heading (prototype C1). */
    groupMatches?: readonly FlareGroupSummary[];
  }>(),
  { indexed: true, loading: false, selectable: false, selectedIds: () => [], selectedItems: () => [], activeId: "", groupMatches: () => [] },
);
const emit = defineEmits<{
  (e: "select", c: FlareContact): void;
  (e: "toggleSelect", id: string): void;
  /** One of `groupMatches` was chosen. */
  (e: "selectGroup", group: FlareGroupSummary): void;
  /** ArrowUp on the first row lets a host return to its search field. */
  (e: "focusSearch"): void;
}>();
const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();

// Rows are buttons only when the host handles `select` (see FlareContactItem).
const instance = getCurrentInstance();
const canSelect = computed(() => Boolean(instance?.vnode.props?.onSelect));
const checked = computed(() => new Set(props.selectedIds));
const chosen = computed(() => props.selectable ? props.selectedItems.filter((item, index, all) => checked.value.has(item.id) && all.findIndex(other => other.id === item.id) === index) : []);

// Groups by index letter (Chinese names by pinyin initial), A to Z then "#", names in pinyin order.
const groups = computed<[string, FlareContact[]][]>(() => {
  if (props.roles) return [["", [...props.items]]];
  const map = new Map<string, FlareContact[]>();
  for (const c of props.items) {
    const l = contactIndexLetter(c.name, c.indexKey);
    (map.get(l) ?? map.set(l, []).get(l)!).push(c);
  }
  return [...map.entries()]
    .sort((a, b) => compareContactIndexLetters(a[0], b[0]))
    .map(([l, people]) => [l, [...people].sort((a, b) => compareContactNames(a.name, b.name))]);
});
// Jump targets belong to this list, so two lists on one page never jump into each other.
const groupIdPrefix = `flare-contact-group-${useId()}`;
const scroller = ref<HTMLElement | null>(null);
const scrollOffset = defineModel<number>("scrollOffset");
const { visible, measure, measureScroll, reveal } = useContactWindow(scroller, groups);
const rememberOffset = useListScrollOffset(scroller, scrollOffset, () => !props.loading && props.items.length > 0, measureScroll);
const { jump, stop: stopJump } = useContactIndex(scroller);
watch(groups, stopJump);

// P4-7: every index key is at least the touch-target height and grows with the text. When the keys do not all fit
// the list's height, evenly spaced letters are drawn and a drag over the index reaches every letter; the folded
// ones stay named buttons for assistive technology and show while focused.
const indexNav = ref<HTMLElement | null>(null);
const scrollbarWidth = ref(0);
const indexCapacity = ref(Number.POSITIVE_INFINITY);
const letters = computed(() => groups.value.map(([l]) => l));
const shownLetters = computed(() => contactIndexVisibleLetters(letters.value, indexCapacity.value));
function measureIndex(): void {
  const list = scroller.value;
  if (!list) return;
  measure();
  scrollbarWidth.value = list.offsetWidth - list.clientWidth;
  const key = indexNav.value?.querySelector<HTMLElement>("button:not(.is-folded)");
  const height = list.clientHeight;
  indexCapacity.value = key && key.offsetHeight > 0 && height > 0 ? Math.floor(height / key.offsetHeight) : Number.POSITIVE_INFINITY;
}
watch(scroller, (list, _, onCleanup) => {
  if (!list || typeof ResizeObserver === "undefined") return;
  const observer = new ResizeObserver(measureIndex);
  observer.observe(list);
  onCleanup(() => observer.disconnect());
});
watch(letters, () => void nextTick(measureIndex));
let dragPointer: number | null = null;
let dragLetter = "";
let pressedLetter = "";
let startY = 0;
function letterAt(clientY: number): string | undefined {
  const rect = indexNav.value?.getBoundingClientRect();
  if (!rect || rect.height <= 0) return undefined;
  const at = Math.floor(((clientY - rect.top) / rect.height) * letters.value.length);
  return letters.value[Math.max(0, Math.min(letters.value.length - 1, at))];
}
function onIndexPointerDown(event: PointerEvent): void {
  if (event.button > 0 || dragPointer !== null) return;
  stopJump();
  // The nav captures the release. Its proportional map includes folded keys,
  // while a tap belongs to the actual button under the initial press.
  pressedLetter = event.target instanceof HTMLButtonElement ? event.target.value : "";
  startY = event.clientY;
  dragPointer = event.pointerId;
  dragLetter = "";
  (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);
}
function onIndexPointerMove(event: PointerEvent): void {
  if (dragPointer !== event.pointerId) return;
  if (!dragLetter && event.clientY === startY) return;
  const l = letterAt(event.clientY);
  if (!l || l === dragLetter) return;
  dragLetter = l;
  jump(l, true);
}
function onIndexPointerEnd(event: PointerEvent): void {
  if (dragPointer !== event.pointerId) return;
  dragPointer = null;
  if (event.type !== "pointerup") return;
  const letter = !dragLetter && pressedLetter ? pressedLetter : letterAt(event.clientY);
  if (letter && letter !== dragLetter) jump(letter, Boolean(dragLetter));
}

function rowControls(): HTMLElement[] {
  return Array.from(scroller.value?.querySelectorAll<HTMLElement>(
    'button.flare-contact-item__main, .flare-contact-item__main button[role="checkbox"]',
  ) ?? []).filter((element) => !element.matches(':disabled, [aria-disabled="true"]'));
}
function focusControl(control: HTMLElement | undefined): boolean {
  if (!control) return false;
  control.focus({ preventScroll: true });
  control.scrollIntoView({ block: "nearest" });
  return true;
}
/** Move focus without opening a profile or changing a picker selection. */
const ordered = computed(() => groups.value.flatMap(([, people]) => people.map(person => person.id)));
function focusFirst(): boolean {
  return ordered.value.length && (canSelect.value || props.selectable)
    ? focusContact(ordered.value[0]) : focusControl(rowControls()[0]);
}
function focusLast(): boolean {
  const id = ordered.value.at(-1);
  return id && !props.groupMatches.length ? focusContact(id) : focusControl(rowControls().at(-1));
}
function focusContact(id: string): boolean {
  const find = () => rowControls().find(control => control.closest<HTMLElement>("[data-contact-id]")?.dataset.contactId === id);
  if (focusControl(find())) return true;
  if ((!canSelect.value && !props.selectable) || !reveal(id)) return false;
  void nextTick(() => focusControl(find()));
  return true;
}
function onKeydown(event: KeyboardEvent): void {
  if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
  const controls = rowControls();
  const index = controls.indexOf(event.target as HTMLElement);
  // Trailing actions, index buttons and selection chips keep their own keyboard behavior.
  if (index < 0 || !["ArrowDown", "ArrowUp", "Home", "End"].includes(event.key)) return;
  event.preventDefault();
  event.stopPropagation();
  if (event.key === "Home") focusFirst();
  else if (event.key === "End") focusLast();
  else {
    const step = event.key === "ArrowDown" ? 1 : -1;
    const id = controls[index].closest<HTMLElement>("[data-contact-id]")?.dataset.contactId;
    const next = id && ordered.value[ordered.value.indexOf(id) + step];
    if (next) focusContact(next);
    else if (step < 0 && index === 0) emit("focusSearch");
    else focusControl(controls[index + step]);
  }
}
defineExpose({ focusFirst, focusLast, focusContact });
</script>

<template>
  <div class="flare-contact-list" :aria-busy="loading" :class="{ 'has-selection': chosen.length > 0 }">
    <div v-if="chosen.length" class="flare-contact-list__chosen" role="group" :aria-label="t('contactPicker.selectedCount', { count: chosen.length })">
      <button v-for="person in chosen" :key="person.id" type="button" class="flare-contact-list__chip" :aria-label="t('contactPicker.removeSelection', { name: person.name })" :title="person.name" @click="emit('toggleSelect', person.id)">
        <FlareAvatar :user-id="person.id" :display-name="person.name" :avatar-url="person.avatarUrl" :local-path="person.avatarLocalPath" :size="24" />
        <span>{{ person.name }}</span><FlareIcon name="close" size="sm" />
      </button>
    </div>
    <!-- A directory can be empty for a reason only the host knows — a filter, a permission, an
         invitation to add someone. Without the slot the kit's own line is what everyone gets. -->
    <FlareEmptyState v-if="!items.length && loading" loading :title="t('common.loading')" />
    <slot v-else-if="!items.length && !groupMatches.length" name="empty">
      <FlareEmptyState icon="people" :title="t('contact.empty')" />
    </slot>
    <div v-else ref="scroller" @scroll.passive="measureScroll(); rememberOffset()" class="flare-contact-list__scroll"
      @wheel.passive="stopJump" @pointerdown="stopJump" @keydown="stopJump(); onKeydown($event)">
      <div v-for="{ letter: l, rows: people, before, after } in visible" :key="l" role="group" :aria-labelledby="l ? `${groupIdPrefix}-${l === '#' ? 'other' : l}` : undefined">
        <div v-if="l" :id="`${groupIdPrefix}-${l === '#' ? 'other' : l}`" class="flare-contact-list__head" :data-index-letter="l">{{ l }}</div>
        <div v-if="before" aria-hidden="true" :style="{ height: before + 'px' }" />
        <FlareContactItem
          v-for="p in people"
          :key="p.id"
          :item="p"
          :member-role="roles && groupDetailMemberRole(roles, p.id)"
          :data-contact-id="p.id"
          :selectable="selectable"
          :selected="selectable && checked.has(p.id)"
          :current="!selectable && Boolean(activeId) && p.id === activeId"
          :onSelect="canSelect ? () => emit('select', p) : undefined"
          @toggle-select="emit('toggleSelect', p.id)"
        >
          <template v-if="$slots.trailing" #trailing><slot name="trailing" :item="p" /></template>
        </FlareContactItem>
        <div v-if="after" aria-hidden="true" :style="{ height: after + 'px' }" />
      </div>
      <div v-if="groupMatches.length" role="group" :aria-labelledby="`${groupIdPrefix}-groups`">
        <FlareSectionTitle :id="`${groupIdPrefix}-groups`" :title="flareMeAppCopy(locale, 'search.groups')" />
        <FlareContactItem
          v-for="g in groupMatches"
          :key="g.id"
          :item="{ id: g.id, name: g.name, avatarUrl: g.avatarUrl, avatarLocalPath: g.avatarLocalPath }"
          group
          :data-group-id="g.id"
          :current="Boolean(activeId) && g.id === activeId"
          @select="emit('selectGroup', g)"
        >
          <template v-if="$slots.groupTrailing" #trailing><slot name="groupTrailing" :group="g" /></template>
        </FlareContactItem>
      </div>
    </div>
    <nav
      v-if="indexed && groups.length > 1"
      ref="indexNav"
      class="flare-contact-list__idx"
      :style="{ insetInlineEnd: `${scrollbarWidth}px` }"
      :aria-label="t('contact.index')"
      @pointerdown="onIndexPointerDown"
      @pointermove="onIndexPointerMove"
      @pointerup="onIndexPointerEnd"
      @pointercancel="onIndexPointerEnd"
      @lostpointercapture="onIndexPointerEnd"
    >
      <button v-for="l in letters" :key="l" :value="l" type="button" :class="{ 'is-folded': !shownLetters.has(l) }" :aria-label="t('contact.jumpTo', { letter: l })" @click="$event.detail === 0 && jump(l)">{{ l }}</button>
    </nav>
  </div>
</template>

<style scoped>
.flare-contact-list { position: relative; height: 100%; }
.flare-contact-list__scroll { height: 100%; overflow-y: auto; overflow-anchor: none; scrollbar-width: thin; scrollbar-color: var(--flare-color-border-primary) transparent; }
.flare-contact-list.has-selection { display: flex; flex-direction: column; min-height: 0; }
.flare-contact-list.has-selection .flare-contact-list__scroll { flex: 1; height: auto; min-height: 0; }
.flare-contact-list__chosen { display: flex; flex: none; align-items: center; gap: var(--flare-size-spacing-sm); padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-md); overflow-x: auto; scrollbar-width: none; border-bottom: 1px solid var(--flare-color-border-secondary); }
.flare-contact-list__chosen::-webkit-scrollbar { display: none; }
.flare-contact-list__chip { position: relative; display: inline-flex; flex: none; align-items: center; gap: var(--flare-size-spacing-xs); min-height: var(--flare-size-layout-control-height-sm); max-width: 180px; padding: var(--flare-size-spacing-3xs) var(--flare-size-spacing-sm) var(--flare-size-spacing-3xs) var(--flare-size-spacing-3xs); border: 1px solid var(--flare-color-border-secondary); border-radius: var(--flare-size-radius-full); background: var(--flare-color-bg-selected); color: var(--flare-color-text-primary); font: inherit; font-size: var(--flare-size-font-size-sm); cursor: pointer; }
.flare-contact-list__chip > span { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-contact-list__chip:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
@media (pointer: coarse) { .flare-contact-list__chip::after { content: ""; position: absolute; inset-inline: 0; top: 50%; transform: translateY(-50%); height: var(--flare-size-layout-touch-target); } }

/* A letter heads its rows in the list's own background: a grey band per letter striped a short list. */
/* The letter heading reads as a section title (`textRole.section`, FlareSectionTitle's inset). */
.flare-contact-list__head {
  position: sticky;
  top: 0;
  z-index: 1;
  box-sizing: border-box;
  min-height: 34px;
  padding: var(--flare-size-spacing-sm) var(--flare-size-layout-control-pad-xmd) 5px;
  font-size: var(--flare-text-section-font-size);
  font-weight: var(--flare-text-section-weight);
  line-height: var(--flare-text-list-row-line-height);
  color: var(--flare-color-text-secondary);
  background: var(--flare-screen-background, var(--flare-color-bg-primary));
}
/* Float above sticky headings, just inside the scroller's content edge. */
.flare-contact-list__idx {
  position: absolute;
  z-index: 2;
  top: 50%;
  transform: translateY(-50%);
  display: flex;
  flex-direction: column;
  font-size: var(--flare-size-font-size-2xs);
  font-weight: var(--flare-size-font-weight-medium);
  color: var(--flare-color-text-secondary);
  touch-action: none;
}
/* Draw each letter in the row's trailing padding, outside the chevron. */
.flare-contact-list__idx button {
  position: relative;
  display: grid;
  grid-template-columns: var(--flare-size-layout-control-pad-xmd);
  justify-content: end;
  place-items: center;
  min-width: var(--flare-size-layout-touch-target-min);
  min-height: var(--flare-size-layout-touch-target-min);
  padding: 0;
  border: 0;
  background: transparent;
  color: inherit;
  font: inherit;
  line-height: var(--flare-size-line-height-tight);
  cursor: pointer;
}
/* Precise pointers can click the row's chevron beside the letter. */
@media (pointer: fine) {
  .flare-contact-list__idx button { min-width: var(--flare-size-layout-control-pad-xmd); }
}
.flare-contact-list__idx button:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; border-radius: var(--flare-size-radius-sm); }
/* A folded letter keeps its button for assistive technology and the keyboard; it shows beside the index while focused. */
.flare-contact-list__idx button.is-folded:not(:focus-visible) { position: absolute; width: 1px; min-width: 0; height: 1px; min-height: 0; overflow: hidden; clip-path: inset(50%); }
.flare-contact-list__idx button.is-folded:focus-visible { position: absolute; inset-inline-end: var(--flare-size-layout-touch-target-min); background: var(--flare-color-bg-elevated); }
</style>
