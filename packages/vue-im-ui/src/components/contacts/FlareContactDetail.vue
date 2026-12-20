<script setup lang="ts">
/**
 * Contact profile — a centred identity (avatar / name / 账号　<id>), the friend's rows (备注与标签, 朋友的动态,
 * 朋友权限), the page's keys after the rows (发消息 / voice / video), and the footer (host actions, block / remove).
 * Purely presentational: it renders state from props and emits intents; the host owns the edit pages and writes.
 *
 * An intent appears only when the host handles it: a host without calls gets no voice or video button, and each
 * row shows only with its listener (`remarkAndTags`, `moments`, `permissions`), so a stranger's profile gets no
 * friend-only rows. `disabledActions` is for actions that exist but are unavailable now.
 *
 * Someone who is not a contact yet gets the page's main step from the host: `primaryActionLabel` with a
 * `primaryAction` listener leads the keys as the primary key ("添加到通讯录"), and Message, when handled, follows as
 * a secondary key. It is not one of the footer's `extraActions`. While the host runs it, `primaryActionBusy` puts a
 * spinner in place of its icon and locks that key alone; `busy` still locks everything.
 *
 * The `after` slot holds host content under the keys (the relation bar for someone who is not a friend).
 * Hosts pass only the currently authorized `contact.signature`. It follows the 账号 line.
 * `contextLines` are short host lines about how this profile was reached, after any signature: 「这是我」 on the
 * user's own card, 「由 X 推荐」 for a shared card (P6-11). Empty lines are dropped; none by default.
 */
import { computed, getCurrentInstance } from "vue";
import FlareButton from "../general/FlareButton.vue";
import {
  CallOutline,
  ChatbubbleEllipsesOutline,
  PersonAddOutline,
  VideocamOutline,
} from "../../shared/icon-glyphs";
import FlareTag from "../general/FlareTag.vue";
import { memberIdentity } from "./member-role";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareSettingsList from "../profile/FlareSettingsList.vue";
import { useFlareI18n, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { flareMeAppCopy } from "../../utils/meMenu";
import type {
  FlareContact,
  GroupMemberRole,
  FlareDetailExtraAction,
  FlareSettingsItem,
  FlareSettingsSection,
} from "../../shared/contracts";

const props = defineProps<{
  contact: FlareContact;
  memberRole?: GroupMemberRole;
  /** Label of the page's primary action for someone who is not a contact yet; drawn with a `primaryAction` listener. */
  primaryActionLabel?: string;
  /** The host is carrying out the primary action: that key spins and takes no taps; the rest stay usable. */
  primaryActionBusy?: boolean;
  disabledActions?: ("message" | "call" | "video")[];
  busy?: boolean;
  /** Host actions the kit cannot know about (report, share, an admin tool); drawn under the kit's own. */
  extraActions?: FlareDetailExtraAction[];
  /** Short lines about where this profile was opened from (「这是我」, 「由 X 推荐」), under the 账号 line. */
  contextLines?: string[];
}>();
const emit = defineEmits<{
  /** The primary action (primaryActionLabel) was chosen. */
  (e: "primaryAction"): void;
  (e: "message"): void;
  (e: "call"): void;
  (e: "video"): void;
  /** Open the friend's 备注与标签 page (remark, description, star). */
  (e: "remarkAndTags"): void;
  /** Open the friend's 朋友的动态. */
  (e: "moments"): void;
  /** Open the friend's 朋友权限. */
  (e: "permissions"): void;
  (e: "block"): void;
  (e: "remove"): void;
  /** One of `extraActions` was chosen; the payload is its id. */
  (e: "extraAction", id: string): void;
}>();

const { t } = useFlareI18n();
const locale = useFlareLocaleOptional();
const { isH5 } = useFlareAdaptiveSafe();
const instance = getCurrentInstance();
type Listener = "onPrimaryAction" | "onMessage" | "onCall" | "onVideo" | "onRemarkAndTags" | "onMoments" | "onPermissions" | "onBlock" | "onRemove";
// Read at render time, not cached: a host may bind different handlers once the relationship changes.
function handles(listener: Listener): boolean {
  return Boolean(instance?.vnode.props?.[listener]);
}

const contextLines = computed(() => (props.contextLines ?? []).map((line) => line.trim()).filter(Boolean));
/** 账号　<id>: the public handle after an ideographic space; the account id is internal and never shown. */
const identity = computed(() => memberIdentity(t, props.contact.name, props.memberRole));
const accountLine = computed(() => props.contact.flareId ? `${flareMeAppCopy(locale.value, "auth.account.label")}\u3000${props.contact.flareId}` : "");

function sections(): FlareSettingsSection[] {
  const rows: [Listener, FlareSettingsItem][] = [
    ["onRemarkAndTags", { key: "remarkAndTags", label: flareMeAppCopy(locale.value, "contactDetail.remarkAndTags"), icon: "edit", disabled: props.busy }],
    ["onMoments", { key: "moments", label: flareMeAppCopy(locale.value, "contacts.friendMoments"), icon: "images", disabled: props.busy }],
    ["onPermissions", { key: "permissions", label: flareMeAppCopy(locale.value, "contactDetail.friendPermissions"), icon: "admin", disabled: props.busy }],
  ];
  const items = rows.filter(([listener]) => handles(listener)).map(([, item]) => item);
  return items.length ? [{ items }] : [];
}

type ContactAction = {
  id: "primary" | "message" | "call" | "video";
  listener: "onPrimaryAction" | "onMessage" | "onCall" | "onVideo";
  label: string;
  icon: typeof CallOutline;
  primary?: boolean;
};
function actions(): ContactAction[] {
  // The host's primary action leads the keys; Message is then a secondary key, so the page has one primary.
  const lead = Boolean(props.primaryActionLabel) && handles("onPrimaryAction");
  const all: ContactAction[] = [
    ...(lead ? [{ id: "primary", listener: "onPrimaryAction", label: props.primaryActionLabel!, icon: PersonAddOutline, primary: true } as ContactAction] : []),
    { id: "message", listener: "onMessage", label: t("contact.message"), icon: ChatbubbleEllipsesOutline, primary: !lead },
    { id: "call", listener: "onCall", label: t("contact.voice"), icon: CallOutline },
    { id: "video", listener: "onVideo", label: t("contact.video"), icon: VideocamOutline },
  ];
  return all.filter((action) => handles(action.listener));
}
function pending(action: ContactAction): boolean {
  return action.id === "primary" && Boolean(props.primaryActionBusy);
}
function disabled(action: ContactAction): boolean {
  if (props.busy || pending(action)) return true;
  return action.id !== "primary" && Boolean(props.disabledActions?.includes(action.id));
}

function runAction(id: ContactAction["id"]): void {
  if (id === "primary") emit("primaryAction");
  else if (id === "message") emit("message");
  else if (id === "call") emit("call");
  else emit("video");
}

function onSelect(item: FlareSettingsItem) {
  if (props.busy) return;
  if (item.key === "remarkAndTags") emit("remarkAndTags");
  else if (item.key === "moments") emit("moments");
  else if (item.key === "permissions") emit("permissions");
}
</script>

<template>
  <div class="flare-contact-detail" :class="{ 'is-phone': isH5 }">
    <!-- The centred identity (prototype F3/F4): avatar, name, 账号　<id>. -->
    <div class="flare-contact-detail__identity">
      <FlareAvatar
        :user-id="contact.id"
        :display-name="contact.name"
        :avatar-url="contact.avatarUrl"
        :local-path="contact.avatarLocalPath"
        :size="86"
        :presence="contact.presence"
      />
      <div class="flare-contact-detail__heading">
        <h2 class="flare-contact-detail__name" :class="{ 'has-role': identity.tag }" :aria-label="identity.name">{{ contact.name }}</h2>
        <FlareTag v-if="identity.tag" v-bind="identity.tag" aria-hidden="true" />
      </div>
      <p v-if="accountLine" class="flare-contact-detail__account">{{ accountLine }}</p>
      <p v-if="contact.signature?.trim()" class="flare-contact-detail__context">{{ contact.signature }}</p>
      <p v-for="line in contextLines" :key="line" class="flare-contact-detail__context">{{ line }}</p>
    </div>

    <FlareSettingsList v-if="sections().length" class="flare-contact-detail__card" :sections="sections()" @select="onSelect" />

    <!-- The page's keys follow the rows, full width (prototype F7/F9). -->
    <div v-if="actions().length" class="flare-contact-detail__actions">
      <FlareButton
        v-for="action in actions()"
        :key="action.id"
        :variant="action.primary ? 'primary' : 'secondary'"
        :icon="action.id === 'message' ? undefined : action.icon"
        :label="action.label"
        size="lg"
        block
        :disabled="disabled(action) && !pending(action)"
        :data-contact-action="action.id"
        :loading="pending(action)"
        @click="runAction(action.id)"
      />
    </div>
    <slot name="after" />

    <div v-if="extraActions?.length || handles('onBlock') || handles('onRemove')" class="flare-contact-detail__foot">
      <FlareButton
        v-for="action in extraActions"
        :key="action.id"
        :label="action.label"
        :variant="action.danger ? 'danger' : 'secondary'"
        size="lg"
        block
        :disabled="busy"
        @click="emit('extraAction', action.id)"
      />
      <FlareButton v-if="handles('onBlock')" :label="t('contact.block')" variant="secondary" size="lg" block :disabled="busy" @click="emit('block')" />
      <FlareButton v-if="handles('onRemove')" :label="t('contact.remove')" variant="danger" size="lg" block :disabled="busy" @click="emit('remove')" />
    </div>
  </div>
</template>

<style scoped>
.flare-contact-detail { display: flex; flex-direction: column; width: 100%; padding-bottom: var(--flare-size-spacing-lg); background: var(--flare-color-bg-primary); }
/* Prototype F3: 18 round the block, the name 6 under the avatar, each line under it 8 apart, 8 more before the rows. */
.flare-contact-detail__identity {
  display: flex; flex-direction: column; align-items: center; text-align: center;
  padding: var(--flare-size-layout-control-pad-xmd) var(--flare-size-layout-control-pad-xmd) calc(var(--flare-size-layout-control-pad-xmd) + var(--flare-size-spacing-sm));
}
.flare-contact-detail__heading { display: flex; align-items: center; justify-content: center; gap: var(--flare-size-spacing-xs); max-width: 100%; margin-top: var(--flare-size-spacing-2xs); }
.flare-contact-detail__heading .flare-tag { flex: none; }
.flare-contact-detail__name.has-role { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.flare-contact-detail__name {
  margin: 0; min-width: 0; overflow-wrap: anywhere; color: var(--flare-color-text-primary);
  font-size: var(--flare-text-state-title-font-size); line-height: var(--flare-text-state-title-line-height); font-weight: var(--flare-text-state-title-weight);
}
.flare-contact-detail__account,
.flare-contact-detail__context {
  margin: var(--flare-size-spacing-sm) 0 0; overflow-wrap: anywhere; color: var(--flare-color-text-secondary);
  font-size: var(--flare-size-font-size-lg); line-height: var(--flare-size-line-height-relaxed);
}
/* The keys and the footer: one column inset 18, a 16 gap; the prototype's page key is 36 high (44 on phones), radius md, weight 500. */
.flare-contact-detail__actions,
.flare-contact-detail__foot {
  display: flex; flex-direction: column; gap: var(--flare-size-spacing-2sm);
  padding: var(--flare-size-spacing-lg) var(--flare-size-layout-control-pad-xmd) 0;
}
.flare-contact-detail__actions > .flare-button,
.flare-contact-detail__foot > .flare-button {
  height: 36px; min-height: 36px; border-radius: var(--flare-size-radius-md);
  font-size: var(--flare-text-list-row-font-size); font-weight: var(--flare-size-font-weight-medium);
}
.is-phone .flare-contact-detail__actions > .flare-button,
.is-phone .flare-contact-detail__foot > .flare-button {
  height: var(--flare-size-layout-touch-target-min); min-height: var(--flare-size-layout-touch-target-min);
  font-size: var(--flare-text-list-row-mobile-font-size);
}
</style>
