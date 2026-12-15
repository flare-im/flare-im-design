<script setup lang="ts">
/**
 * The app's own account-restore pages (spec/restore-screen-vectors.json, client-navigation.md 冷启动、加载与重返会话).
 * The host resolves `screen` from its real restore outcome with `flareResolveRestoreScreen`; for `none` and `signIn` it
 * draws its destination or sign-in form itself and this draws nothing.
 *
 * Waiting (`restore`): the brand logo (restoreLogoSize), the app name and a small indeterminate ring beside one status
 * line, announced politely when it changes; no action while the attempt runs. The failure and expiry pages are pages of
 * their own (never a banner on the sign-in form): their title takes focus on arrival, the failure page offers retry and
 * signing in with another account, the expiry page signing in again. Both sign-in actions emit `signIn`, the host's
 * normal sign-in.
 */
import { onMounted, ref, watch } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";
import type { FlareRestoreCopy, FlareRestoreScreen } from "../../shared/contracts";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { usePageVisible } from "../../composables/motion";
import FlareBrandLogo from "../general/FlareBrandLogo.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareScreen from "./FlareScreen.vue";

const props = defineProps<{
  screen: FlareRestoreScreen;
  /** The app's name, shown while waiting. */
  product: string;
  copy: FlareRestoreCopy;
  /** Why the session ended, under the expiry title when it says more than the title (kicked by another sign-in). */
  description?: string;
}>();
const emit = defineEmits<{ (e: "action", action: "retry" | "signIn"): void }>();
const { t } = useFlareI18n();
const pageVisible = usePageVisible();
const LOGO_SIZE = parseFloat(flareDesignTokens.sizes.component.restoreLogoSize);
const title = ref<HTMLElement | null>(null);
// An error page says what happened through its title: focus lands there whenever one of them comes up.
function focusTitle(): void {
  if (props.screen.action) title.value?.focus();
}
onMounted(focusTitle);
watch(() => props.screen.screen, focusTitle, { flush: "post" });
</script>

<template>
  <FlareScreen v-if="screen.status" surface="surface" class="flare-restore-screen">
    <div class="flare-restore-screen__panel" :data-restore-screen="screen.screen">
      <span class="flare-restore-screen__logo" aria-hidden="true"><FlareBrandLogo :size="LOGO_SIZE" /></span>
      <template v-if="!screen.action">
        <h1 class="flare-restore-screen__product">{{ product }}</h1>
        <p class="flare-restore-screen__status" role="status" aria-live="polite">
          <span class="flare-restore-screen__ring" :class="{ 'is-still': !pageVisible }" aria-hidden="true" />
          <span>{{ copy[screen.status] }}</span>
        </p>
      </template>
      <template v-else>
        <h1 ref="title" class="flare-restore-screen__title" tabindex="-1">{{ copy[screen.status] }}</h1>
        <p v-if="description" class="flare-restore-screen__description">{{ description }}</p>
        <div class="flare-restore-screen__actions">
          <FlareButton size="lg" wrap :label="screen.action === 'retry' ? t('common.retry') : copy.signIn" @click="emit('action', screen.action)" />
          <FlareButton v-if="screen.action === 'retry'" variant="text" wrap :label="copy.switchAccount" @click="emit('action', 'signIn')" />
        </div>
      </template>
    </div>
  </FlareScreen>
</template>

<style scoped>
.flare-restore-screen__panel {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--flare-size-spacing-md);
  min-height: 100%;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-lg);
  text-align: center;
}
/* The logo sits in a 74 orb: the waiting screen's mark has room around it. */
.flare-restore-screen__logo { display: inline-grid; place-items: center; width: 74px; height: 74px; }
.flare-restore-screen__product { font-size: 21px; letter-spacing: -0.45px; }
.flare-restore-screen__title {
  font-size: var(--flare-size-font-size-4xl);
}
.flare-restore-screen__product,
.flare-restore-screen__title {
  margin: 0;
  font-weight: var(--flare-size-font-weight-semibold);
  line-height: var(--flare-size-line-height-tight);
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}
.flare-restore-screen__title:focus { outline: none; }
.flare-restore-screen__title:focus-visible {
  outline: var(--flare-size-component-focus-ring-width) solid var(--flare-color-border-selected);
  outline-offset: var(--flare-size-component-focus-ring-offset);
}
.flare-restore-screen__status {
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  margin: 0;
  font-size: var(--flare-size-font-size-md);
  line-height: var(--flare-size-line-height-snug);
  color: var(--flare-color-text-secondary);
}
.flare-restore-screen__description {
  margin: 0;
  font-size: var(--flare-size-font-size-lg);
  line-height: var(--flare-size-line-height-snug);
  color: var(--flare-color-text-secondary);
}
/* The small indeterminate ring. Its 2px stroke has no token (the kit's other spinners draw the same stroke). */
.flare-restore-screen__ring {
  flex: none;
  box-sizing: border-box;
  width: var(--flare-size-icon-size-md);
  height: var(--flare-size-icon-size-md);
  border-radius: 50%;
  border: 2px solid var(--flare-color-bg-selected);
  border-top-color: var(--flare-color-primary);
  animation: flare-restore-spin var(--flare-transition-refresh-loop) infinite;
}
@keyframes flare-restore-spin { to { transform: rotate(360deg); } }
.flare-restore-screen__ring.is-still { animation: none; }
@media (prefers-reduced-motion: reduce) {
  .flare-restore-screen__ring { animation: none; }
}
.flare-restore-screen__actions {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  margin-top: var(--flare-size-spacing-sm);
}
</style>
