<script setup lang="ts">
import { computed, getCurrentInstance } from "vue";
import type { ContentElem } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";
import FlareContactMessage from "../../standalone/FlareContactMessage.vue";

// Timeline adapter: contact/group card payload → the contract body. A person's card is a control
// while the host listens to `cardOpen`: it reports the card's user id so the host opens the profile.
const props = defineProps<{ content: ContentElem; isSelf: boolean }>();
const emit = defineEmits<{ (event: "cardOpen", userId: string): void }>();
const { t } = useFlareI18n();
const instance = getCurrentInstance();

const payload = computed(() => {
  const nested = pickNestedPayload(props.content, "card");
  return Object.keys(nested).length ? nested : (props.content as Record<string, unknown>);
});

// A card names a person, never their account id: without a name it says what kind of card it is,
// and without a subtitle it shows none (the id is internal).
const cardId = computed(() => readString(payload.value, "id"));
const name = computed(() => {
  const title = readString(payload.value, "title");
  return title && title !== cardId.value ? title : t("composer.card");
});
const avatar = computed(() => readString(payload.value, "avatar", "avatarUrl"));
const subtitle = computed(() => kind.value === "generic"
  ? readString(payload.value, "subtitle")
  : readString(payload.value, "sourceLabel", "subtitle"));
// Only the wire discriminator can identify a person's card. Opaque attributes never grant a profile action.
const cardType = computed(() => readString(payload.value, "cardType"));
const kind = computed(() => (cardType.value === "user" ? "personal" : cardType.value === "group" ? "group" : "generic"));
const userId = computed(() => (kind.value === "personal" ? cardId.value : ""));
const listeners = computed(() =>
  userId.value && instance?.vnode.props?.onCardOpen ? { open: (id: string) => emit("cardOpen", id) } : {},
);
</script>

<template>
  <div class="im-contact-card" role="group" :aria-label="[name, subtitle].filter(Boolean).join(', ')">
    <FlareContactMessage :name="name" :avatar-url="avatar" :subtitle="subtitle" :user-id="userId" :kind="kind" v-on="listeners" />
  </div>
</template>

<style scoped>
.im-contact-card { display: inline-block; max-width: 100%; }
</style>
