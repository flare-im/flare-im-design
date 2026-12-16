<script setup lang="ts">
/**
 * Group members (I4): the heading is the host's `title` at 13 / 500 (the group's name in chat details) with the member
 * count at its end. When the host handles `viewAll` a chevron follows the count and the whole heading, at least the
 * touch-target height, opens the roster (the user's 12-16 report overrides R16). One line of member keys follows, the
 * add-member key last. A key is 55 wide: the list avatar (35) over the name in 13 secondary text.
 * `members` may be longer than one line holds; the keys that fit are drawn.
 */
import { flareIcons } from "../../shared/icons";
import { computed, getCurrentInstance, onBeforeUnmount, onMounted, ref } from "vue";
import { NIcon } from "naive-ui";
import FlareIcon from "../general/FlareIcon.vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import type { FlareContact } from "../../shared/contracts";

/** One member key's width (prototype 55) and the gap after it (6). */
const CELL_WIDTH = 55;
const CELL_GAP = 6;
const AVATAR_SIZE = parseFloat(flareDesignTokens.sizes.component.listAvatarSize);

const props = withDefaults(
  defineProps<{
    /** The heading's label: the host names the section (the group's name in chat details). */
    title: string;
    members: FlareContact[];
    showAdd?: boolean;
    /** Members in the group when `members` is a preview of the first few; the roster entry's count uses it. */
    total?: number;
  }>(),
  { showAdd: true },
);
const emit = defineEmits<{
  (e: "select", id: string): void;
  (e: "addMember"): void;
  /** Open the full roster. The heading becomes the entry to it only when the host handles this. */
  (e: "viewAll"): void;
}>();
const instance = getCurrentInstance();
const opensRoster = computed(() => Boolean(instance?.vnode.props?.onViewAll));
const { t } = useFlareI18n();
const count = computed(() => props.total ?? props.members.length);

// How many keys the line holds; unmeasured (0) draws every key passed in.
const line = ref<HTMLElement | null>(null);
const lineWidth = ref(0);
let observer: ResizeObserver | null = null;
onMounted(() => {
  if (!line.value || typeof ResizeObserver === "undefined") return;
  observer = new ResizeObserver(([entry]) => { lineWidth.value = entry.contentRect.width; });
  observer.observe(line.value);
});
onBeforeUnmount(() => observer?.disconnect());
const shown = computed(() => {
  if (!lineWidth.value) return props.members;
  const fit = Math.max(1, Math.floor((lineWidth.value + CELL_GAP) / (CELL_WIDTH + CELL_GAP)));
  return props.members.slice(0, props.showAdd ? Math.max(0, fit - 1) : fit);
});
</script>

<template>
  <div class="flare-member-grid">
    <!-- The spoken name starts with the visible title, then says where it goes (the roster and its count). -->
    <component
      :is="opensRoster ? 'button' : 'div'"
      :type="opensRoster ? 'button' : undefined"
      class="flare-member-grid__head"
      :class="{ 'is-interactive': opensRoster }"
      :aria-label="opensRoster ? `${title}，${t('group.membersTitle', { count })}` : undefined"
      @click="opensRoster && emit('viewAll')"
    >
      <span class="flare-member-grid__title">{{ title }}</span>
      <span class="flare-member-grid__count">{{ t("group.memberCount", { count }) }}</span>
      <span v-if="opensRoster" class="flare-member-grid__chev" aria-hidden="true"><FlareIcon name="chevron-right" size="sm" /></span>
    </component>
    <div v-if="members.length || showAdd" ref="line" class="flare-member-grid__line">
      <button
        v-for="m in shown"
        :key="m.id"
        type="button"
        class="flare-member-grid__cell"
        :title="m.name"
        @click="emit('select', m.id)"
      >
        <FlareAvatar :user-id="m.id" :display-name="m.name" :avatar-url="m.avatarUrl" :size="AVATAR_SIZE" />
        <span class="flare-member-grid__name">{{ m.name }}</span>
      </button>
      <button v-if="showAdd" type="button" class="flare-member-grid__cell flare-member-grid__add" @click="emit('addMember')">
        <span class="flare-member-grid__add-icon"><n-icon aria-hidden="true" size="var(--flare-size-icon-size-md)" :component="flareIcons['add']" /></span>
        <span class="flare-member-grid__name">{{ t("group.addMember") }}</span>
      </button>
    </div>
  </div>
</template>

<style scoped>
/* The heading reads as a section title (FlareSectionTitle: 13 / 500 secondary, 8 18 5, 34 high). */
.flare-member-grid__head {
  display: flex;
  align-items: center;
  box-sizing: border-box;
  width: 100%;
  min-height: 34px;
  padding: var(--flare-size-spacing-sm) var(--flare-size-layout-control-pad-xmd) 5px;
  border: 0;
  background: none;
  font: inherit;
  text-align: start;
}
.flare-member-grid__head.is-interactive { min-height: var(--flare-size-layout-touch-target-min); cursor: pointer; }
.flare-member-grid__head.is-interactive:hover { background: var(--flare-color-bg-hover); }
.flare-member-grid__head.is-interactive:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
.flare-member-grid__title {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: var(--flare-text-section-font-size);
  font-weight: var(--flare-text-section-weight);
  line-height: var(--flare-text-section-line-height);
  color: var(--flare-color-text-secondary);
}
.flare-member-grid__count {
  flex: none;
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-text-section-line-height);
  color: var(--flare-color-text-secondary);
}
.flare-member-grid__chev { flex: none; display: inline-flex; line-height: 1; color: var(--flare-color-text-secondary); }
/* One line of 55 x 61 keys (prototype: 6 12 padding, 6 gap). */
.flare-member-grid__line {
  display: flex;
  gap: 6px;
  min-width: 0;
  padding: 6px var(--flare-size-spacing-md);
  overflow: hidden;
}
.flare-member-grid__cell {
  flex: none;
  width: 55px;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 7px;
  padding: 0;
  border: 0;
  border-radius: var(--flare-size-radius-sm);
  background: none;
  font-family: inherit;
  cursor: pointer;
}
.flare-member-grid__cell:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-member-grid__name {
  max-width: 100%;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-text-list-row-line-height);
  color: var(--flare-color-text-secondary);
}
.flare-member-grid__add-icon {
  display: grid;
  place-items: center;
  width: var(--flare-size-component-list-avatar-size);
  height: var(--flare-size-component-list-avatar-size);
  border-radius: 50%;
  color: var(--flare-color-text-tertiary);
  border: 1px dashed var(--flare-color-border-hover);
  transition: color var(--flare-transition-fast), border-color var(--flare-transition-fast);
}
.flare-member-grid__add:hover .flare-member-grid__add-icon { color: var(--flare-color-primary-text); border-color: var(--flare-color-primary); }
</style>
