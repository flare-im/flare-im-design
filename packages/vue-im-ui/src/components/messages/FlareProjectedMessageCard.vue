<script setup lang="ts">
import { computed, inject } from "vue";
import type { FlareMessageCardPresentation } from "../../shared/contracts/message-card-presentation";
import { safeExternalUrl } from "../../shared/contracts/url-safety";
import FlareButton from "../general/FlareButton.vue";
import { messageCardActions } from "./message-card-actions";

const props = defineProps<{
  card: FlareMessageCardPresentation;
  messageId: string;
}>();
const controls = inject(messageCardActions, null);
const actions = computed(() => props.card.actions?.filter(item => controls?.available(item.action)) ?? []);
const preview = computed(() => safeExternalUrl(props.card.previewUrl));
</script>

<template>
  <div class="im-rich-message-card im-projected-card">
    <header class="im-rich-message-card__main">
      <span class="im-rich-message-card__kicker">{{ card.label }}</span>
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
    <span v-if="card.status" class="im-projected-card__status">{{ card.status }}</span>
    <footer v-if="actions.length">
      <FlareButton v-for="item in actions" :key="item.action" :label="item.label" :block="actions.length === 1" wrap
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
</style>
