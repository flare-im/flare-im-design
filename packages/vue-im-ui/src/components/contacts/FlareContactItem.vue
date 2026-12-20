<script setup lang="ts">
import { computed, getCurrentInstance } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareCheckbox from "../form/FlareCheckbox.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareTag from "../general/FlareTag.vue";
import { memberIdentity } from "./member-role";
import type { GroupMemberRole, FlareContact } from "../../shared/contracts";
import { useFlareI18nOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";

/** A directory row's avatar (`component.listAvatarSize`, 35). */
const AVATAR_SIZE = parseFloat(flareDesignTokens.sizes.component.listAvatarSize);

const props = withDefaults(
  defineProps<{
    item: FlareContact;
    memberRole?: GroupMemberRole;
    showPresence?: boolean;
    /** Picker row: a leading checkbox, and a tap toggles instead of selecting. */
    selectable?: boolean;
    /** Checked state of a selectable row. */
    selected?: boolean;
    /**
     * 这一行就是右边那一栏正在显示的人。与 `selected`(勾选)不是一回事:
     * 勾选是「我挑了它」,当前行是「屏幕上另一半在讲它」—— 两栏布局里少了这个,
     * 用户看不出左边哪一行对应右边那一屏。会话行早就有这个态(activeId)。
     */
    current?: boolean;
    /** The row stands for a group (a search match): its avatar is the group's rounded square. */
    group?: boolean;
  }>(),
  { showPresence: false, selectable: false, selected: false, current: false, group: false },
);
const emit = defineEmits<{ (e: "select"): void; (e: "toggleSelect"): void }>();
// A row is drawn inside lists a host may mount without the provider, so the words are optional.
const { t } = useFlareI18nOptional();
const identity = computed(() => memberIdentity(t, props.item.name, props.memberRole));
// Only a relationship worth saying something about gets a tag: "none" is what most rows are.
const relationTag = computed(() => {
  const relation = props.item.relation;
  return relation && relation !== "none" ? t(`relationTag.${relation}`) : "";
});

/** The quiet end hint of a directory row: the person's tags, never the signature (the row has one line). */
const hint = computed(() => props.item.tags?.map(tag => tag.trim()).filter(Boolean).join("、") ?? "");
const { isH5 } = useFlareAdaptiveSafe();

// A plain row is a button only when someone handles `select`; otherwise it is display-only.
const instance = getCurrentInstance();
const interactive = computed(() => Boolean(instance?.vnode.props?.onSelect));
</script>

<template>
  <div class="flare-contact-item" :class="{ 'is-member': memberRole, 'is-selectable': selectable, 'is-current': current, 'is-phone': isH5 }" :aria-current="current ? 'true' : undefined">
    <!-- The checkbox is the row's one focus stop, named by the contact; the whole row is its label. -->
    <FlareCheckbox
      v-if="selectable"
      class="flare-contact-item__main"
      :model-value="selected"
      :aria-label="item.name"
      @update:model-value="emit('toggleSelect')"
    >
      <FlareAvatar :user-id="item.id" :display-name="item.name" :avatar-url="item.avatarUrl" :local-path="item.avatarLocalPath" :size="AVATAR_SIZE" :group="group" :presence="showPresence ? item.presence : undefined" :aria-hidden="!showPresence || undefined" />
      <span class="flare-contact-item__name" :title="item.name">{{ item.name }}</span>
    </FlareCheckbox>
    <component
      :is="interactive ? 'button' : 'div'"
      v-else
      :type="interactive ? 'button' : undefined"
      class="flare-contact-item__main"
      :role="!interactive && identity.tag ? 'group' : undefined"
      :aria-label="identity.tag ? identity.name : undefined"
      :class="{ 'is-interactive': interactive, 'has-role': identity.tag }"
      @click="interactive && emit('select')"
    >
      <FlareAvatar :user-id="item.id" :display-name="item.name" :avatar-url="item.avatarUrl" :local-path="item.avatarLocalPath" :size="AVATAR_SIZE" :group="group" :presence="showPresence ? item.presence : undefined" :aria-hidden="!showPresence || undefined" />
      <span class="flare-contact-item__name" :aria-hidden="identity.tag ? true : undefined" :title="item.name">{{ item.name }}</span>
      <FlareTag v-if="identity.tag" v-bind="identity.tag" aria-hidden="true" />
      <span v-if="hint" class="flare-contact-item__hint" :title="hint">{{ hint }}</span>
      <span v-if="interactive && !$slots.trailing" class="flare-contact-item__chev" aria-hidden="true"><FlareIcon name="chevron-right" size="sm" /></span>
    </component>
    <span v-if="relationTag" class="flare-contact-item__relation">{{ relationTag }}</span>
    <!-- Row-end content (a status, an action): its own focus stops, and its clicks never reach the row. -->
    <div v-if="$slots.trailing" class="flare-contact-item__trailing" @click.stop><slot name="trailing" /></div>
  </div>
</template>

<style scoped>
.flare-contact-item.is-current { background: var(--flare-color-bg-selected); }
.flare-contact-item.is-current .flare-contact-item__name { color: var(--flare-color-primary-text); font-weight: 600; }
/* A directory row (the prototype's `.row`): full-bleed, 18 inset, a 35 avatar, one line of name, a chevron. */
.flare-contact-item {
  display: flex;
  align-items: center;
  width: 100%;
  background: var(--flare-color-bg-primary);
}
.flare-contact-item__main {
  box-sizing: border-box;
  flex: 1;
  min-width: 0;
  min-height: var(--flare-size-component-list-row-min-height);
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-2md);
  padding: var(--flare-size-spacing-md) var(--flare-size-layout-control-pad-xmd);
  border: 0;
  background: transparent;
  color: inherit;
  text-align: left;
  font: inherit;
  font-size: var(--flare-text-list-row-font-size);
  line-height: var(--flare-text-list-row-line-height);
  transition: background var(--flare-transition-fast);
}
.is-phone .flare-contact-item__main { gap: var(--flare-size-spacing-2sm); font-size: var(--flare-text-list-row-mobile-font-size); }
.flare-contact-item__main.is-interactive,
.flare-contact-item.is-selectable .flare-contact-item__main { cursor: pointer; }
.flare-contact-item__main.is-interactive:hover,
.flare-contact-item__main.is-interactive:focus-visible,
.flare-contact-item.is-selectable .flare-contact-item__main:hover {
  background: var(--flare-color-bg-hover);
}
.flare-contact-item__main.is-interactive:focus-visible {
  outline: 2px solid var(--flare-color-border-selected);
  outline-offset: -2px;
}
/* A selectable row is the kit checkbox: its label wraps avatar + name and takes the row width so the name can truncate. */
.flare-contact-item.is-selectable :deep(.flare-checkbox__label) {
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: inherit;
}
.flare-contact-item__name {
  flex: 1;
  min-width: 0;
  color: var(--flare-color-text-primary);
  font-weight: var(--flare-text-list-row-weight);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.is-member .flare-contact-item__name { font-size: max(1em, 0.9375rem); }
.is-member.is-phone .flare-contact-item__name { font-size: max(1em, 1rem); }
.flare-contact-item__main.has-role .flare-contact-item__name { flex: 0 1 auto; }
.flare-contact-item__main .flare-tag { flex: none; margin-inline-end: auto; }
.flare-contact-item__hint {
  flex: 0 1 auto;
  min-width: 0;
  max-width: 40%;
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-text-secondary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.flare-contact-item__chev { flex: none; display: inline-flex; line-height: 1; color: var(--flare-color-text-secondary); }
/* The relationship, said once and quietly: it is context for the name, not an action. */
.flare-contact-item__relation {
  flex: none;
  align-self: center;
  padding: 2px 8px;
  border-radius: var(--flare-size-radius-full);
  background: var(--flare-color-bg-secondary);
  color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-sm);
  white-space: nowrap;
}
.flare-contact-item__trailing {
  flex: none;
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  padding-inline-end: var(--flare-size-layout-control-pad-xmd);
}
@media (prefers-reduced-motion: reduce) { .flare-contact-item__main { transition: none; } }
</style>
