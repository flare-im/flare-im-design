<script setup lang="ts">
import { ref } from "vue";
import FlareButton from "../../general/FlareButton.vue";
import FlareModal from "../../general/FlareModal.vue";
import type { FlareLinkMismatch } from "../../../shared/contracts/url-safety";
import { useFlareLocaleOptional } from "../../../shared/i18n/useFlareI18n";
import { useFlareContentSelection } from "../../../shared/message-renderers";
import { flareMeAppCopy } from "../../../utils/meMenu";

// Never put a mismatched href in the DOM. Both browser navigation and the host's
// delegated openLink listener would otherwise run before the warning.
defineProps<{ mismatch: FlareLinkMismatch }>();
const selecting = useFlareContentSelection();
const open = ref(false);
const locale = useFlareLocaleOptional();
const copy = (key: string) => flareMeAppCopy(locale.value, `chat.${key}`);
</script>

<template>
  <button type="button" class="flare-blocked-link" aria-haspopup="dialog" @click="open = !selecting()">
    <slot />
    <FlareModal v-if="open" open :title="copy('linkSourceWarning')" @close="open = false">
      <div class="flare-blocked-link__warning">
        {{ copy("linkMismatch") }}
        <dl>
          <dt>{{ copy("linkSource") }}</dt>
          <dd dir="ltr">{{ mismatch.source }}</dd>
          <dt>{{ copy("linkDestination") }}</dt>
          <dd dir="ltr">{{ mismatch.destination }}</dd>
        </dl>
      </div>
      <template #footer>
        <FlareButton :label="copy('backToChat')" @click="open = false" />
      </template>
    </FlareModal>
  </button>
</template>

<style scoped>
.flare-blocked-link {
  padding: 0;
  border: 0;
  background: transparent;
  font: inherit;
  color: inherit;
  text-align: inherit;
  white-space: inherit;
  cursor: pointer;
}
.flare-blocked-link:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-blocked-link__warning {
  padding: var(--flare-size-spacing-sm) var(--flare-size-spacing-lg);
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}
.flare-blocked-link__warning dl, .flare-blocked-link__warning dd { margin: 0; }
.flare-blocked-link__warning dt { margin-top: var(--flare-size-spacing-sm); color: var(--flare-color-text-secondary); }
</style>
