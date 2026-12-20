<script setup lang="ts">
import { computed, getCurrentInstance, useId } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import { EllipsisHorizontalOutline, QrCodeOutline } from "../../shared/icon-glyphs";
import { useFlareI18nOptional, useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
import { useScreenLayout } from "../../shared/screenLayout";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";
import { flareMeAppCopy, type FlareMeServices } from "../../utils/meMenu";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import FlareSectionTitle from "../layout/FlareSectionTitle.vue";
import FlareSettingsRow from "./FlareSettingsRow.vue";
import FlareQuickTiles from "./FlareQuickTiles.vue";
import type {
  FlareUserProfile,
  FlareSettingsItem,
  FlareSettingsSection,
} from "../../shared/contracts";

/** FlareAvatar takes a number: the 我 identity avatar is read from the generated tokens, not written. */
const IDENTITY_AVATAR = parseFloat(flareDesignTokens.sizes.component.meIdentityAvatarSize);

const props = withDefaults(
  defineProps<{
    user: FlareUserProfile;
    entries?: FlareSettingsItem[];
    /** Grouped rows, each group after a band. Overrides `entries` when provided. */
    sections?: FlareSettingsSection[];
    /** Placeholder shown in the header when the user has no signature yet. */
    signaturePlaceholder?: string;
    /** Accessible destination name when the identity opens an overview rather than editing. */
    identityActionLabel?: string;
    /**
     * `sidebar`: the wide 我 pane — the identity keeps the name, account and QR without the avatar (the overview
     * beside it shows the avatar), and the destinations scroll under it as one navigation.
     */
    layout?: "page" | "sidebar";
    /** Hide the identity when the account overview already renders it beside the navigation. */
    showIdentity?: boolean;
    /**
     * The 我 page's services from `flareMePage`, drawn between the identity and the sections: one is a plain row with
     * its own name. With no pins, keep the directory or recovery row reachable.
     */
    services?: FlareMeServices | null;
  }>(),
  {
    entries: undefined,
    sections: undefined,
    services: null,
    signaturePlaceholder: "",
    layout: "page",
    showIdentity: true,
  },
);
const emit = defineEmits<{
  (e: "edit"): void;
  (e: "qr"): void;
  (e: "action", item: FlareSettingsItem): void;
  (e: "toggle", item: FlareSettingsItem, value: boolean): void;
  (e: "logout"): void;
  /** The 全部服务 › link: the host opens the services page. */
  (e: "allServices"): void;
  (e: "manageServices"): void;
}>();

const { t } = useFlareI18nOptional();
const locale = useFlareLocaleOptional();
const { title } = useScreenLayout();
const { isH5 } = useFlareAdaptiveSafe();
const instance = getCurrentInstance();
// The host owns the identity destination; the QR button remains a separate intent.
const handles = (listener: "onEdit" | "onQr" | "onManageServices"): boolean => Boolean(instance?.vnode.props?.[listener]);
/** Names each titled group after its title (`aria-labelledby`). */
const sectionId = `flare-profile-section-${useId()}`;
const sidebar = computed(() => props.layout === "sidebar");

// Normalize to grouped sections so the template has one render path.
const groups = computed<FlareSettingsSection[]>(() =>
  (props.sections ?? [{
    items: props.entries ?? [
      { key: "favorites", label: t("profilePanel.favorites"), icon: "star" },
      { key: "moments", label: t("common.moments"), icon: "moments" },
      { key: "settings", label: t("common.settings"), icon: "settings" },
    ],
  }]).filter(group => group.items.length > 0),
);
</script>

<template>
  <div class="flare-profile" :class="{ 'flare-profile--sidebar': sidebar, 'is-phone': isH5 }">
    <!-- The identity row and the QR button are siblings: a button inside a clickable header could not be reached or named on its own. -->
    <div v-if="showIdentity" class="flare-profile__hdr">
      <component
        :is="handles('onEdit') ? 'button' : 'div'"
        :type="handles('onEdit') ? 'button' : undefined"
        class="flare-profile__identity"
        :class="{ 'is-interactive': handles('onEdit') }"
        :aria-label="handles('onEdit') ? (identityActionLabel || t('profilePanel.editProfile', { name: user.name })) : undefined"
        :aria-describedby="handles('onEdit') ? `${sectionId}-identity` : undefined"
        :aria-hidden="handles('onEdit') ? undefined : true"
        @click="handles('onEdit') && emit('edit')"
      />
      <span v-if="!sidebar" class="flare-profile__avatar" aria-hidden="true">
        <FlareAvatar :user-id="user.id" :display-name="user.name" :avatar-url="user.avatarUrl" :local-path="user.avatarLocalPath" :size="IDENTITY_AVATAR" />
      </span>
      <span :id="`${sectionId}-identity`" class="flare-profile__meta">
        <span class="flare-profile__name" :title="user.name">{{ user.name }}</span>
        <span v-if="user.flareId" class="flare-profile__id" :title="`Flare ID · ${user.flareId}`">Flare ID · {{ user.flareId }}</span>
        <template v-if="!sidebar">
          <span v-if="user.signature" class="flare-profile__sig" :title="user.signature">{{ user.signature }}</span>
          <span v-else-if="signaturePlaceholder" class="flare-profile__sig is-placeholder">{{ signaturePlaceholder }}</span>
        </template>
      </span>
      <FlareIconButton v-if="handles('onQr')" class="flare-profile__qr" :icon="QrCodeOutline" :custom-size="sidebar ? undefined : 44" shape="square" tint="var(--flare-color-text-primary)" :ariaLabel="t('common.myQrCode')" @click="emit('qr')" />
    </div>
    <!-- Each group follows a band; a titled group is named by its title (FlareSectionTitle), its footer under its rows. -->
    <div
      v-if="groups.length || services"
      class="flare-profile__sections"
      :role="sidebar ? 'navigation' : undefined"
      :aria-labelledby="sidebar && showIdentity ? `${sectionId}-identity` : undefined"
      :aria-label="sidebar && !showIdentity ? title : undefined"
    >
      <section v-if="services?.heading" class="flare-profile__section flare-profile__services" :aria-labelledby="`${sectionId}-services`">
        <FlareSectionTitle :id="`${sectionId}-services`" :title="flareMeAppCopy(locale, 'me.servicesHeading')">
          <button v-if="services.all" type="button" class="flare-profile__services-all" @click="emit('allServices')">
            {{ flareMeAppCopy(locale, "me.allServices") }}<FlareIcon name="chevron-right" size="inherit" />
          </button>
        </FlareSectionTitle>
        <FlareQuickTiles :items="services.items" @select="(item: FlareSettingsItem) => emit('action', item)" />
      </section>
      <section v-else-if="services" class="flare-profile__section">
        <FlareSettingsRow
          v-if="services.all || !services.catalog.length"
          :item="{ key: 'services', icon: 'plugin', label: flareMeAppCopy(locale, services.all ? 'me.allServices' : 'me.manageHiddenServices') }"
          @select="services.all ? emit('allServices') : emit('manageServices')"
        />
        <div v-else class="flare-profile__sole">
          <FlareSettingsRow :item="{ ...services.catalog[0], tile: true }" @select="(item: FlareSettingsItem) => emit('action', item)" />
          <FlareIconButton
            v-if="handles('onManageServices')" :icon="EllipsisHorizontalOutline" :custom-size="44"
            :ariaLabel="flareMeAppCopy(locale, 'me.manageServices')" @click="emit('manageServices')"
          />
        </div>
      </section>
      <section v-for="(group, gi) in groups" :key="gi" class="flare-profile__section">
        <FlareSectionTitle v-if="group.title" :id="`${sectionId}-${gi}`" class="flare-profile__section-title" :title="group.title" />
        <div
          class="flare-profile__list"
          :role="group.title ? 'group' : undefined"
          :aria-labelledby="group.title ? `${sectionId}-${gi}` : undefined"
        >
          <FlareSettingsRow
            v-for="e in group.items"
            :key="e.key"
            :item="e"
            @select="(i: FlareSettingsItem) => emit('action', i)"
            @toggle="(i: FlareSettingsItem, v: boolean) => emit('toggle', i, v)"
          />
        </div>
        <p v-if="group.footer" class="flare-profile__section-footer">{{ group.footer }}</p>
      </section>
    </div>
  </div>
</template>

<style scoped>
.flare-profile {
  width: 100%; min-width: 0; box-sizing: border-box;
  background: var(--flare-color-bg-primary);
}
/* A flat identity row on the page surface, no decorative card: the profile is content, not a banner. */
.flare-profile__hdr {
  position: relative;
  display: grid; grid-template-columns: auto minmax(0, 1fr) auto; align-items: center;
  column-gap: var(--flare-size-spacing-2md);
  padding: var(--flare-size-spacing-2md) var(--flare-size-layout-control-pad-xmd) 26px;
}
.flare-profile__identity {
  position: absolute; inset: var(--flare-size-spacing-2md) var(--flare-size-layout-control-pad-xmd) 26px;
  min-width: 0; box-sizing: border-box;
  padding: 0; border-radius: var(--flare-size-radius-md);
  border: 0; background: transparent; color: inherit; font: inherit; text-align: start;
  pointer-events: none;
}
.flare-profile__identity.is-interactive { cursor: pointer; pointer-events: auto; }
@media (hover: hover) { .flare-profile__identity.is-interactive:hover { background: var(--flare-color-bg-hover); } }
.flare-profile__identity:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-profile__avatar, .flare-profile__meta { position: relative; pointer-events: none; }
.flare-profile__avatar { display: flex; align-items: center; line-height: 1; }
.flare-profile__meta { display: flex; flex-direction: column; min-width: 0; }
.flare-profile__name {
  font-size: var(--flare-size-font-size-5xl); line-height: var(--flare-text-list-row-line-height);
  font-weight: var(--flare-size-font-weight-bold); color: var(--flare-color-text-primary);
  display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2;
  overflow: hidden; overflow-wrap: anywhere;
}
.flare-profile__id {
  margin-top: var(--flare-size-spacing-xs); font-size: var(--flare-size-font-size-lg); line-height: var(--flare-text-list-row-line-height);
  color: var(--flare-color-text-secondary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
}
.flare-profile__sig {
  margin-top: var(--flare-size-spacing-xs); font-size: var(--flare-size-font-size-md); color: var(--flare-color-text-secondary);
  display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2;
  overflow: hidden; overflow-wrap: anywhere; line-height: var(--flare-text-list-row-line-height);
}
.flare-profile__sig.is-placeholder { color: var(--flare-color-text-tertiary); }
.flare-profile__hdr .flare-profile__qr { position: relative; }
/* The wide pane's QR key is the prototype's `.icon`: 38x36 (the phone page keeps 44). */
.flare-profile--sidebar .flare-profile__qr {
  height: var(--flare-size-layout-control-height-md);
  min-height: max(var(--flare-size-layout-control-height-md), var(--flare-icon-button-target-min, 0px));
}
/* The prototype's `.cut`: every group after the identity follows an 8 high band. */
.flare-profile__section {
  min-width: 0;
  border-top: var(--flare-size-spacing-sm) solid var(--flare-color-bg-secondary);
  padding-block: var(--flare-size-spacing-xs);
}
.flare-profile__section-footer {
  margin: 0;
  padding: var(--flare-size-spacing-xs) var(--flare-size-layout-control-pad-xmd) var(--flare-size-spacing-md);
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-secondary);
  overflow-wrap: anywhere;
}
.flare-profile__sole { display: flex; align-items: center; }
.flare-profile__sole .flare-settings__row { flex: 1; min-width: 0; }
.flare-profile__services-all {
  flex: none;
  display: inline-flex; align-items: center; gap: var(--flare-size-spacing-3xs);
  min-height: var(--flare-size-layout-touch-target-min); margin-block: -10px -7px;
  padding: 0 var(--flare-size-spacing-xs); border: 0; border-radius: var(--flare-size-radius-md);
  background: transparent; color: var(--flare-color-primary-text); font: inherit;
  font-size: var(--flare-size-font-size-lg); font-weight: var(--flare-size-font-weight-regular); line-height: var(--flare-text-list-row-line-height); cursor: pointer;
}
.flare-profile__services-all:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: -2px; }
@media (hover: hover) { .flare-profile__services-all:hover { background: var(--flare-color-bg-hover); } }
/* The wide 我 pane: the identity without its avatar, the destinations scrolling under it. */
.flare-profile--sidebar {
  display: flex;
  flex-direction: column;
  flex: 1 1 0%;
  height: 100%;
  min-height: 0;
  overflow: hidden;
}
.flare-profile--sidebar .flare-profile__hdr {
  flex: none;
  grid-template-columns: minmax(0, 1fr) auto;
  padding: var(--flare-size-spacing-2sm) var(--flare-size-spacing-lg) var(--flare-size-layout-control-pad-xmd) var(--flare-size-layout-control-pad-xmd);
}
.flare-profile--sidebar .flare-profile__identity { inset: var(--flare-size-spacing-2sm) var(--flare-size-spacing-lg) var(--flare-size-layout-control-pad-xmd) var(--flare-size-layout-control-pad-xmd); }
.flare-profile--sidebar .flare-profile__name { font-size: var(--flare-text-sub-page-title-mobile-font-size); -webkit-line-clamp: 1; }
.flare-profile--sidebar .flare-profile__id { font-size: var(--flare-size-font-size-md); }
.flare-profile--sidebar .flare-profile__services-all { min-height: 36px; margin-block: -6px -3px; }
.flare-profile--sidebar .flare-profile__sections {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  overscroll-behavior: contain;
}
</style>
