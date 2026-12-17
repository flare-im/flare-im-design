<script setup lang="ts">
import { computed, inject } from "vue";
import type { FlareMessageCardPresentation } from "../../shared/contracts/message-card-presentation";
import { safeExternalUrl } from "../../shared/contracts/url-safety";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareButton from "../general/FlareButton.vue";
import { messageCardActions } from "./message-card-actions";

const props = defineProps<{
  card: FlareMessageCardPresentation;
  messageId: string;
}>();
const controls = inject(messageCardActions, null);
const actions = computed(() => props.card.actions?.filter(item => controls?.available(item.action)) ?? []);
const discussion = computed(() => props.card.actions?.some(item => item.action === "openDiscussion"));
const preview = computed(() => safeExternalUrl(props.card.previewUrl));
</script>

<template>
  <div class="im-rich-message-card im-projected-card">
    <header class="im-rich-message-card__main">
      <span class="im-rich-message-card__kicker" :class="{ 'im-projected-card__discussion': discussion }">
        <FlareIcon v-if="discussion" name="chats" size="sm" aria-hidden="true" />
        {{ card.label }}
      </span>
      <strong class="im-rich-message-card__title">{{ card.title }}</strong>
    </header>
    <img v-if="preview" class="im-projected-card__preview" :src="preview" alt="" />
    <p v-if="card.body" class="im-rich-message-card__subtitle">{{ card.body }}</p>
    <dl v-if="card.details?.length">
      <div v-for="detail in card.details" :key="detail.label">
        <dt>{{ detail.label }}</dt>
        <dd>{{ detail.value }}</dd>
      </div>
    </dl>
    <span v-if="card.status && !(discussion && actions.length)" class="im-projected-card__status">{{ card.status }}</span>
    <footer v-if="actions.length || card.participants?.length" :class="{ 'im-projected-card__participants': discussion }">
      <span v-if="card.participants?.length" class="im-projected-card__avatars">
        <FlareAvatar v-for="name in card.participants" :key="name" :user-id="name" :display-name="name" :size="22" />
      </span>
      <FlareButton v-for="item in actions" :key="item.action" :label="item.label"
        :appearance="discussion ? 'text' : 'default'" :block="!discussion && actions.length === 1" wrap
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
.im-projected-card .im-rich-message-card__subtitle {
  display: block;
  white-space: pre-wrap;
}
.im-projected-card dl, .im-projected-card dd { margin: 0; }
.im-projected-card dl > div { display: flex; flex-wrap: wrap; justify-content: space-between; gap: var(--flare-size-spacing-xs); }
.im-projected-card dt, .im-projected-card__status { color: var(--flare-color-text-secondary); }
.im-projected-card__preview { width: 100%; max-height: 8rem; object-fit: cover; border-radius: var(--flare-size-radius-md); }
.im-projected-card footer { display: flex; flex-wrap: wrap; gap: var(--flare-size-spacing-sm); }
.im-projected-card__discussion, .im-projected-card__avatars { display: flex; align-items: center; gap: var(--flare-size-spacing-2xs); }
.im-projected-card__discussion { color: var(--flare-color-primary-text); }
.im-projected-card__participants { align-items: center; justify-content: space-between; }
</style>
