<script setup lang="ts">
import { computed, inject } from "vue";
import type { FlareMessageCardPresentation } from "../../shared/contracts/message-card-presentation";
import type { FlareIconName } from "../../shared/icons";
import { safeExternalUrl } from "../../shared/contracts/url-safety";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareButton from "../general/FlareButton.vue";
import { messageCardActions } from "./message-card-actions";

const props = defineProps<{ card: FlareMessageCardPresentation; messageId: string }>();
const controls = inject(messageCardActions, null);
const actions = computed(() => props.card.actions?.filter(item => controls?.available(item.action)) ?? []);
const headerAction = computed(() => {
  const action = props.card.headerAction;
  return action && controls?.available(action.action) ? action : undefined;
});
const discussion = computed(() => props.card.actions?.some(item => item.action === "openDiscussion"));
const kindIcons: Record<NonNullable<FlareMessageCardPresentation["kind"]>, FlareIconName> = {
  chain: "multi-select", schedule: "calendar", announcement: "announcement", draft: "rich-text",
  task: "multi-select", miniProgram: "mini-app", topic: "chats", application: "folder",
  payment: "file", groupInvitation: "people",
};
const icon = computed(() => discussion.value ? "chats" : props.card.kind && kindIcons[props.card.kind]);
const preview = computed(() => safeExternalUrl(props.card.previewUrl));
const statusInHeader = computed(() => props.card.kind === "draft");
const inlineFooter = computed(() => Boolean(discussion.value || props.card.kind && props.card.kind !== "announcement" && props.card.kind !== "schedule"));
</script>

<template>
  <div class="im-rich-message-card im-projected-card" :class="`im-projected-card--${card.kind ?? 'default'}`">
    <header class="im-projected-card__heading">
      <span class="im-rich-message-card__kicker" :class="{ 'im-projected-card__label': icon }">
        <FlareIcon v-if="icon" :name="icon" size="sm" aria-hidden="true" />
        {{ card.kind === "miniProgram" ? card.body : card.label }}
      </span>
      <FlareButton v-if="headerAction" :label="headerAction.label" appearance="text" size="sm"
        @click.stop="controls?.invoke(headerAction.action, messageId)" />
      <small v-else-if="statusInHeader && card.status">{{ card.status }}</small>
    </header>
    <img v-if="preview" class="im-projected-card__preview" :src="preview" alt="" />
    <div v-if="card.date" class="im-projected-card__date-title">
      <span class="im-projected-card__date"><small>{{ card.date.month }}</small><strong>{{ card.date.day }}</strong></span>
      <div>
        <strong class="im-rich-message-card__title">{{ card.title }}</strong>
        <span v-if="card.body" class="im-rich-message-card__subtitle">{{ card.body }}</span>
      </div>
    </div>
    <template v-else>
      <strong v-if="card.kind !== 'draft' && card.kind !== 'groupInvitation'" class="im-rich-message-card__title">{{ card.title }}</strong>
      <p v-if="card.body && card.kind !== 'miniProgram' && card.kind !== 'payment' && card.kind !== 'groupInvitation'" class="im-rich-message-card__subtitle">{{ card.body }}</p>
    </template>
    <div v-if="card.kind === 'groupInvitation'" class="im-projected-card__invite">
      <div v-if="card.participants?.length" class="im-projected-card__mosaic">
        <FlareAvatar v-for="name in card.participants.slice(0, 4)" :key="name" :user-id="name" :display-name="name" :size="20" />
      </div>
      <div>
        <strong class="im-rich-message-card__title">{{ card.title }}</strong>
        <p v-if="card.body" class="im-rich-message-card__subtitle">{{ card.body }}</p>
      </div>
    </div>
    <dl v-if="card.details?.length" :class="{ 'im-projected-card__numbered': card.kind === 'chain' }">
      <div v-for="(detail, index) in card.details" :key="index">
        <dt>
          <template v-if="card.kind === 'chain'">
            <span>{{ index + 1 }}</span>
            <FlareAvatar :user-id="detail.label" :display-name="detail.label" :size="24" />
          </template>
          {{ detail.label }}
        </dt>
        <dd :class="{ 'im-projected-card__amount': detail.label === card.amountLabel }">
          <FlareAvatar v-if="detail.value === card.recipientName" :user-id="detail.value" :display-name="detail.value" :size="24" />
          {{ detail.value }}
        </dd>
      </div>
    </dl>
    <p v-if="card.kind === 'payment' && card.body" class="im-projected-card__disclaimer">{{ card.body }}</p>
    <div v-if="card.progress && card.progress.total > 0" class="im-projected-card__progress">
      <progress :aria-label="card.progress.label" :value="card.progress.completed" :max="card.progress.total" />
    </div>
    <div v-if="card.note || card.progress?.label || (card.kind === 'schedule' && card.status)" class="im-projected-card__info">
      <span v-if="card.note">{{ card.note }}</span>
      <span v-if="card.participants?.length" class="im-projected-card__avatars">
        <FlareAvatar v-for="name in card.participants" :key="name" :user-id="name" :display-name="name" :size="22" />
      </span>
      <span v-if="card.progress?.label">{{ card.progress.label }}</span>
      <span v-else-if="card.kind === 'schedule'">{{ card.status }}</span>
    </div>
    <footer v-if="actions.length || (discussion && card.participants?.length) || card.status || card.kind === 'miniProgram'"
      :class="{ 'im-projected-card__inline': inlineFooter, 'im-projected-card__choices': card.kind === 'schedule' }">
      <span v-if="discussion && card.participants?.length" class="im-projected-card__avatars">
        <FlareAvatar v-for="name in card.participants" :key="name" :user-id="name" :display-name="name" :size="22" />
      </span>
      <span v-if="card.kind === 'miniProgram'" class="im-projected-card__status">{{ card.label }}</span>
      <span v-else-if="card.status && !statusInHeader && card.kind !== 'schedule' && !(discussion && actions.length)"
        class="im-projected-card__status" :class="{ 'im-projected-card__done': card.done }">
        <FlareIcon v-if="card.kind === 'task'" :name="card.done ? 'check' : 'clock'" size="sm" aria-hidden="true" />
        {{ card.status }}
      </span>
      <FlareButton v-for="item in actions" :key="item.action" :label="item.label" size="sm"
        :variant="item.appearance === 'secondary' || card.kind === 'schedule' ? 'secondary' : 'primary'"
        :appearance="discussion || item.appearance === 'link' ? 'text' : 'default'"
        :block="!inlineFooter && actions.length === 1" wrap
        @click.stop="controls?.invoke(item.action, messageId)" />
    </footer>
  </div>
</template>

<style scoped>
.im-projected-card {
  gap: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-md);
  overflow-wrap: anywhere;
}
.im-projected-card .im-rich-message-card__subtitle { display: block; white-space: pre-wrap; margin: 0; }
.im-projected-card dl, .im-projected-card dd { margin: 0; }
.im-projected-card dl { display: grid; gap: var(--flare-size-spacing-xs); }
.im-projected-card dl > div { display: flex; flex-wrap: wrap; justify-content: space-between; gap: var(--flare-size-spacing-xs); }
.im-projected-card dt, .im-projected-card__status, .im-projected-card__heading small, .im-projected-card__info { color: var(--flare-color-text-secondary); }
.im-projected-card__preview { width: 100%; max-height: 8rem; object-fit: cover; border-radius: var(--flare-size-radius-md); }
.im-projected-card footer, .im-projected-card__heading, .im-projected-card__info { display: flex; align-items: center; flex-wrap: wrap; gap: var(--flare-size-spacing-sm); }
.im-projected-card footer:empty { display: none; }
.im-projected-card__heading { justify-content: space-between; }
.im-projected-card__heading .im-rich-message-card__kicker { margin: 0; }
.im-projected-card__label, .im-projected-card__avatars, .im-projected-card__numbered dt, .im-projected-card__status {
  display: flex; align-items: center; gap: var(--flare-size-spacing-xs);
}
.im-projected-card__label { color: var(--flare-color-primary-text); }
.im-projected-card__inline, .im-projected-card__info { justify-content: space-between; }
.im-projected-card__inline button:only-child { margin-inline-start: auto; }
.im-projected-card__choices > button { flex: 1 1 0; min-width: fit-content; }
.im-projected-card__date-title { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
.im-projected-card__date {
  display: grid; place-items: center; flex: none; padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-sm);
  background: color-mix(in srgb, var(--flare-color-primary) 12%, transparent);
  color: var(--flare-color-primary-text); border-radius: var(--flare-size-radius-md);
}
.im-projected-card__date strong { font-size: var(--flare-size-font-size-xl); }
.im-projected-card__progress progress {
  display: block; width: 100%; height: var(--flare-size-spacing-xs); accent-color: var(--flare-color-primary);
}
.im-projected-card__done { color: var(--flare-color-success-text); }
.im-projected-card--payment .im-projected-card__label { color: var(--flare-color-success-text); font-size: var(--flare-size-font-size-lg); }
.im-projected-card--payment .im-rich-message-card__title { display: none; }
.im-projected-card dd { display: flex; align-items: center; gap: var(--flare-size-spacing-xs); }
.im-projected-card__amount { font-weight: 700; font-size: var(--flare-size-font-size-xl); }
.im-projected-card__disclaimer { margin: 0; padding-block-start: var(--flare-size-spacing-xs); border-top: 1px solid var(--flare-color-border-secondary); color: var(--flare-color-text-secondary); font-size: var(--flare-size-font-size-sm); }
.im-projected-card__invite { display: flex; align-items: center; gap: var(--flare-size-spacing-sm); }
.im-projected-card__mosaic { display: grid; grid-template-columns: repeat(2, 20px); gap: 2px; flex: none; }
</style>
