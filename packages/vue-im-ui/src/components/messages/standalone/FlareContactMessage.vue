<script setup lang="ts">
import { computed, getCurrentInstance } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import FlareAvatar from "../../conversation/FlareAvatar.vue";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import FlareIcon from "../../general/FlareIcon.vue";
import MsgIcon from "./MsgIcon.vue";
// A contact card (P6-10): the avatar, the name and a free secondary line, over a footer that names the kind of card.
// A person's card (`personal`, the default) is about 300 wide with a 48 avatar and ends in 「个人名片 ›」; with an `open`
// listener it is a button that reports the person's `userId`, so the host opens their profile, and only then draws the
// arrow. A group's card is read-only (「群名片 · 仅供查看」) and never opens, whatever the host listens to. `generic` is a
// card of a type the kit does not know: it shows what it carries, with no kind line and no action.
const props = withDefaults(
  defineProps<{ name?: string; avatarUrl?: string; subtitle?: string; userId?: string; kind?: "personal" | "group" | "generic" }>(),
  { name: "contact", userId: "", kind: "personal" },
);
const emit = defineEmits<{ (e: "open", userId: string): void }>();
const { t } = useFlareI18nOptional();
const instance = getCurrentInstance();
const interactive = computed(() => props.kind === "personal" && Boolean(props.userId) && Boolean(instance?.vnode.props?.onOpen));
const AVATAR_SIZE = parseFloat(flareDesignTokens.sizes.component.personalCardAvatarSize);
const kindLabel = computed(() => (props.kind === "personal" ? t("card.personal") : props.kind === "group" ? t("card.groupReadOnly") : ""));
</script>
<template>
  <component
    :is="interactive ? 'button' : 'div'"
    :type="interactive ? 'button' : undefined"
    class="fm-contact"
    :class="[`is-${kind}`, { 'is-interactive': interactive }]"
    @click="interactive && emit('open', userId)"
  >
    <span class="fm-contact__body">
      <FlareAvatar class="av" :display-name="name" :avatar-url="avatarUrl" :size="AVATAR_SIZE" :group="kind === 'group'" />
      <span class="meta"><b>{{ name }}</b><small v-if="subtitle">{{ subtitle }}</small></span>
    </span>
    <span v-if="kindLabel" class="fm-contact__kind">
      <span class="fm-contact__kind-label"><FlareIcon v-if="kind === 'personal'" name="card" size="sm" aria-hidden="true" />{{ kindLabel }}</span>
      <MsgIcon v-if="interactive" name="chevronRight" size="sm" class="chev" />
    </span>
  </component>
</template>
<style scoped>
.fm-contact { display: flex; flex-direction: column; width: var(--flare-size-component-personal-card-width); max-width: 100%; padding: 0; border-radius: var(--flare-size-radius-bubble) var(--flare-size-radius-bubble) var(--flare-size-radius-bubble) var(--flare-size-radius-bubble-tail); background: var(--flare-color-bg-primary); border: 1px solid var(--flare-color-border-secondary); font: inherit; color: inherit; text-align: start; }
.fm-contact.is-generic { width: var(--flare-size-component-rich-card-width); }
.fm-contact.is-interactive { cursor: pointer; }
.fm-contact.is-interactive:hover { border-color: var(--flare-color-border-hover); }
.fm-contact.is-interactive:focus-visible { outline: var(--flare-size-component-focus-ring-width) solid var(--flare-color-border-selected); outline-offset: var(--flare-size-component-focus-ring-offset); }
.fm-contact__body { display: flex; align-items: center; gap: var(--flare-size-spacing-md); padding: var(--flare-size-spacing-md); min-width: 0; }
.meta { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: var(--flare-size-spacing-3xs); }
/* Large text wraps the name and the line under it instead of cutting them off. */
.meta b { font-size: var(--flare-size-font-size-xl); font-weight: var(--flare-size-font-weight-semibold); line-height: var(--flare-size-line-height-snug); color: var(--flare-color-text-primary); overflow-wrap: anywhere; }
.meta small { font-size: var(--flare-size-font-size-sm); line-height: var(--flare-size-line-height-snug); color: var(--flare-color-text-tertiary); overflow-wrap: anywhere; }
.fm-contact__kind { display: flex; align-items: center; justify-content: space-between; gap: var(--flare-size-spacing-sm); margin-inline: var(--flare-size-spacing-md); padding: var(--flare-size-spacing-xs) 0; border-top: 1px solid var(--flare-color-border-secondary); font-size: var(--flare-size-font-size-sm); line-height: var(--flare-size-line-height-snug); color: var(--flare-color-text-tertiary); }
.fm-contact__kind-label { display: inline-flex; align-items: center; gap: var(--flare-size-spacing-xs); }
.chev { flex: none; color: var(--flare-color-text-tertiary); }
</style>
