<script setup lang="ts">
/**
 * The wide 我 page's own profile in the right pane: the avatar beside the name, the account and the solid 编辑资料
 * key, a rule, then 个人信息 with the 签名 row. Both the key and the row enter the same host-owned editor (`edit`).
 */
import { computed } from "vue";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { flareMeAppCopy } from "../../utils/meMenu";
import { flareIcons } from "../../shared/icons";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareSettingsList from "./FlareSettingsList.vue";
import type { FlareSettingsSection, FlareUserProfile } from "../../shared/contracts";

const props = defineProps<{ user: FlareUserProfile }>();
const emit = defineEmits<{ (e: "edit"): void }>();
const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();
const flareId = computed(() => props.user.flareId?.trim() ?? "");
const sections = computed<FlareSettingsSection[]>(() => [{
  title: flareMeAppCopy(locale.value, "me.personalInfo"),
  items: [{ key: "bio", label: flareMeAppCopy(locale.value, "me.bio"), icon: "quote", detail: props.user.signature?.trim() || t("contact.notSet") }],
}]);
</script>

<template>
  <div class="flare-profile-overview">
    <div class="flare-profile-overview__identity">
      <FlareAvatar class="flare-profile-overview__avatar" :user-id="user.id" :display-name="user.name" :avatar-url="user.avatarUrl" :local-path="user.avatarLocalPath" :size="112" />
      <h2 class="flare-profile-overview__name">{{ user.name }}</h2>
      <p v-if="flareId" class="flare-profile-overview__id">Flare ID · {{ flareId }}</p>
      <FlareButton class="flare-profile-overview__edit" :icon="flareIcons['pencil-line']" :label="flareMeAppCopy(locale, 'me.editProfile')" @click="emit('edit')" />
    </div>
    <FlareSettingsList :sections="sections" @select="emit('edit')" />
  </div>
</template>

<style scoped>
.flare-profile-overview { background: var(--flare-color-bg-primary); }
.flare-profile-overview__identity {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  align-items: start;
  justify-items: start;
  gap: var(--flare-size-spacing-2sm) var(--flare-size-spacing-2xl);
  margin: 42px var(--flare-size-layout-control-pad-xmd) 22px;
  padding-bottom: 28px;
  border-bottom: 1px solid var(--flare-color-border-primary);
}
.flare-profile-overview__avatar { grid-row: 1 / span 3; }
.flare-profile-overview__name {
  margin: 0;
  max-width: 100%;
  font-size: var(--flare-size-font-size-5xl);
  font-weight: var(--flare-size-font-weight-bold);
  line-height: var(--flare-text-list-row-line-height);
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}
.flare-profile-overview__id {
  margin: 0;
  font-size: var(--flare-size-font-size-lg);
  line-height: 1.65;
  color: var(--flare-color-text-secondary);
}
/* The prototype's page action: 36 high, radius md, 15/500. */
.flare-profile-overview__edit.flare-button {
  height: 36px;
  min-height: 36px;
  padding: 0 var(--flare-size-spacing-lg);
  border-radius: var(--flare-size-radius-md);
  font-size: var(--flare-text-list-row-font-size);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-profile-overview__edit :deep(.flare-button__icon) { font-size: var(--flare-size-icon-size-sm); }
</style>
